#!/bin/sh
# Proves the directory's tests have teeth, the same way the registry's do:
# break one rule at a time and check that the right test falls over.
#
# The directory imports the registry, so both realms are staged at the paths
# they are deployed to before anything runs. Only the directory is sabotaged.
#
# Run: docker run --rm -v <project>:/work gno-dev:local sh /work/scripts/sabotagem-porteiro.sh
set -u
OUT="${OUT:-/work/docs/evidencias}"
SELO_PATH="${SELO_PATH:-gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo/v4}"
PORTEIRO_PATH="${PORTEIRO_PATH:-gno.land/r/g14962eyugfnuq0sv0vvrvc0tvsl82k5d6xpj0z5/porteiro/v4}"
mkdir -p "$OUT"
LOG="$OUT/sabotagem-porteiro.log"

montar() {
  destino="/gno/examples/$2"
  rm -rf "$destino" && mkdir -p "$destino"
  cp /work/realm/"$1"/*.gno "$destino/"
  sed "s|^module = .*|module = \"$2\"|" "/work/realm/$1/gnomod.toml" > "$destino/gnomod.toml"
}
montar selo "$SELO_PATH"
montar porteiro "$PORTEIRO_PATH"

SRC="/gno/examples/$PORTEIRO_PATH/porteiro.gno"
cp "$SRC" /tmp/porteiro.gno.bak
restore() { cp /tmp/porteiro.gno.bak "$SRC"; }
trap restore EXIT INT TERM

cd "/gno/examples/$PORTEIRO_PATH"
failures=0

# sabotage <name> <sed program> <test that must catch it>
#
# The program is a whole sed expression rather than a from and a to, because
# the same line appears in more than one function here and each one has to be
# broken on its own. A sed address range picks the function.
sabotage() {
  name="$1"; programa="$2"; expected="$3"
  echo
  echo "## Sabotage: $name"
  restore
  sed -i "$programa" "$SRC"
  if ! grep -q 'SABOTAGED' "$SRC"; then
    echo "ERROR: the sabotage was not applied, the pattern did not match"
    failures=$((failures + 1))
    return
  fi
  if gno test . >/tmp/sab-p.out 2>&1; then
    echo "PROBLEM: the tests passed with the rule broken, so they have no teeth"
    failures=$((failures + 1))
  else
    echo "expected: failed"
    grep -E '^--- FAIL' /tmp/sab-p.out | head -4
    if grep -q "$expected" /tmp/sab-p.out; then
      echo "and it failed in the right test: $expected"
    else
      echo "WARNING: it failed, but not in the expected test ($expected)"
      failures=$((failures + 1))
    fi
  fi
}

{
  echo "# Sabotaging the rules of the directory"
  echo "registry staged at: $SELO_PATH"
  echo
  echo "## 1. With the code intact, the tests pass"
  gno test . 2>&1 | tail -2

  sabotage "a project with a broken seal can get itself listed" \
    '/^func Apply/,/^}/ s@if s.Status == selo.StatusBroken {@if false \&\& s.Status == selo.StatusBroken { // SABOTAGED@' \
    'TestApplyRejectsBrokenSeal'

  sabotage "a stranger can list a path they do not control" \
    '/^func Apply/,/^}/ s@if !strings.HasPrefix(target, mine) || len(target) == len(mine) {@if false \&\& len(mine) > 0 { // SABOTAGED@' \
    'TestApplyRejectsForeignNamespace'

  sabotage "anyone can withdraw somebody else's listing" \
    '/^func Withdraw/,/^}/ s@if cur.Previous().Address() != e.Owner {@if false { // SABOTAGED@' \
    'TestWithdrawOnlyByOwner'

  # The one that matters most. The same line appears in Apply and in statusOf,
  # and only the second one is broken here: if the directory ever answered from
  # its own memory instead of asking the registry, a broken seal would keep its
  # listing and the whole realm would be decoration.
  sabotage "the directory answers from memory instead of reading the registry" \
    '/^func statusOf/,/^}/ s@if ok \&\& s.Status == selo.StatusBroken {@if false \&\& ok \&\& s.Status == selo.StatusBroken { // SABOTAGED@' \
    'TestListingGoesDarkOnItsOwn'

  # A broken seal outranks a withdrawal. Putting the withdrawal first reads as
  # harmless ordering and is how an owner whose seal had already collapsed could
  # send a Withdraw and have the page relabel the collapse as leaving by choice.
  sabotage "a withdrawal is allowed to relabel a collapse" \
    '/^func statusOf/,/^}/ s@if ok \&\& s.Status == selo.StatusBroken {@if e.Withdrawn { return StatusWithdrawn }; if ok \&\& s.Status == selo.StatusBroken { // SABOTAGED@' \
    'TestWithdrawCannotLaunderABrokenSeal'

  # Text a caller chose, reaching the shared table unescaped.
  sabotage "a listing name reaches the page unescaped" \
    "s@case r == '|', r == '\[', r == '\]', r == '(', r == ')', r == '\`':@case false: // SABOTAGED@" \
    'TestRenderEscapesHostileNames'

  # The page size is the only thing standing between this page and a list long
  # enough to stop rendering. Leaving the pager's own "size" parameter switched
  # on hands that number to the visitor, which is the same as not having one.
  sabotage "the visitor gets to choose how many rows to render" \
    '/^func pagerFixo/,/^}/ s@p.SizeQueryParam = ""@// SABOTAGED: p.SizeQueryParam = ""@' \
    'TestRenderIsPaginated'

  echo
  echo "## Restoring"
  restore
  if gno test . >/dev/null 2>&1; then
    echo "file restored and the tests are green again"
  else
    echo "ERROR: the file did not go back to green after restoring"
    failures=$((failures + 1))
  fi

  echo
  if [ "$failures" -eq 0 ]; then
    echo "VERIFIED: all 7 broken rules brought down the right test. The tests have teeth."
  else
    echo "FAILED: $failures problem(s). See the marked lines above."
  fi
} 2>&1 | tee "$LOG"

restore
echo "evidence: $LOG"
grep -q '^VERIFIED' "$LOG"
