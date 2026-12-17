#!/bin/sh
# Proves that a realm which imports the seal registry can read it and cannot
# write to it.
#
# This matters more than it looks. The directory realm calls selo.Get, which
# hands back a pointer into the registry's own state. If a foreign realm could
# follow that pointer and assign through it, then any realm on the chain could
# clear a broken seal, and the registry's one permanent guarantee would be
# worth nothing.
#
# The check is run the way the sabotage script runs: write code that should be
# refused, then fail loudly if it is allowed. The refusal here does not come
# from a rule the registry wrote, it comes from the GnoVM, which is why this is
# a separate script and not a test: the violation is a machine level fault that
# takes down the whole test run rather than a panic a test can catch.
#
# Run: docker run --rm -v <project>:/work gno-dev:local sh /work/scripts/prova-readonly.sh
set -u
OUT="${OUT:-/work/docs/evidencias}"
SELO_PATH="${SELO_PATH:-gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo}"
SONDA_PATH="${SONDA_PATH:-gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/sonda}"
mkdir -p "$OUT"
LOG="$OUT/prova-readonly.log"

SELO_DIR="/gno/examples/$SELO_PATH"
SONDA_DIR="/gno/examples/$SONDA_PATH"

rm -rf "$SELO_DIR" "$SONDA_DIR"
mkdir -p "$SELO_DIR" "$SONDA_DIR"
cp /work/realm/selo/*.gno "$SELO_DIR/"
sed "s|^module = .*|module = \"$SELO_PATH\"|" /work/realm/selo/gnomod.toml > "$SELO_DIR/gnomod.toml"

printf 'module = "%s"\ngno = "0.9"\n' "$SONDA_PATH" > "$SONDA_DIR/gnomod.toml"

cat > "$SONDA_DIR/sonda.gno" <<EOF
// Package sonda exists to be refused. It reads a seal from the registry and
// then tries to assign through the pointer it got back.
package sonda

import (
	"$SELO_PATH"
)

func Read(target string) string {
	s, ok := selo.Get(target)
	if !ok {
		return "no seal"
	}
	return s.Status
}

func Tamper(target string) {
	s, ok := selo.Get(target)
	if !ok {
		return
	}
	s.Status = selo.StatusDeclared
}
EOF

cat > "$SONDA_DIR/sonda_test.gno" <<EOF
package sonda

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"$SELO_PATH"
)

var dona = testutils.TestAddress("dona")

func caminho(name string) string {
	return "gno.land/r/" + dona.String() + "/" + name
}

func TestReadingIsAllowed(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(dona))
	p := caminho("lida")
	selo.Register(cross(cur), p, "nobody", "nobody", false)
	uassert.Equal(t, selo.StatusDeclared, Read(p), "a foreign realm can read a seal")
}

func TestWritingIsRefusedByTheVM(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(dona))
	p := caminho("quebrada")
	selo.Register(cross(cur), p, "nobody", "nobody", false)
	selo.OpenContest(cross(cur), p, "an accusation nobody will answer")
	testing.SkipHeights(17281)
	selo.Settle(cross(cur), p)

	s, _ := selo.Get(p)
	uassert.Equal(t, selo.StatusBroken, s.Status, "broken before the attempt")

	// The next line is expected to bring the whole run down. The script that
	// calls this is what checks that it did.
	Tamper(p)

	uassert.True(t, false, "REACHED: the write went through and nothing stopped it")
}
EOF

{
  echo "# Can a realm that imports the registry write to it?"
  echo "registry: $SELO_PATH"
  echo "probe:    $SONDA_PATH"
  echo
  echo "## 1. reading is allowed"
  cd "$SONDA_DIR" && gno test -v -run TestReadingIsAllowed . 2>&1 | tail -4
  echo
  echo "## 2. writing is refused"
  saida="$(gno test -v -run TestWritingIsRefusedByTheVM . 2>&1)"
  echo "$saida" | grep -E "readonly|REACHED|^ok|^FAIL" | head -5
  echo
  echo "## veredito"
  if echo "$saida" | grep -q "REACHED"; then
    echo "FAILED: the write went through. The registry's guarantee does not survive being imported."
  elif echo "$saida" | grep -q "readonly tainted object"; then
    echo "VERIFIED: the GnoVM refused the write."
    echo "A realm that imports the registry can read a seal and cannot change one."
    echo "That is enforced by the machine, not by a check the registry wrote."
  else
    echo "FAILED: the run neither reached the assertion nor was refused for being readonly."
  fi
} 2>&1 | tee "$LOG"

rm -rf "$SONDA_DIR"
echo "evidence: $LOG"
# The block above runs in a subshell because of the tee, so a variable set in
# there never reaches this line. The verdict comes from the log instead, the
# same way the attack script scores itself.
grep -q '^VERIFIED' "$LOG"
