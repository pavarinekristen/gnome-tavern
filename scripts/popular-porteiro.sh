#!/bin/sh
# Puts the project's own two seals into the directory.
#
# This is the only way a directory with no admin key gets its first entries. The
# realm has no seeding function and nobody can list a path on somebody else's
# behalf, so each application is signed by the key that controls the path being
# listed. That is the rule, and this script is subject to it like anyone else.
#
# Run: docker run --rm -v <project>:/work \
#        -e PORTEIRO_PATH=<directory realm> gno-dev:local sh /work/scripts/popular-porteiro.sh
set -u
. /work/scripts/lib-rede.sh

PORTEIRO_PATH="${PORTEIRO_PATH:?set PORTEIRO_PATH to the directory realm being filled}"
LOG="$OUT/popular-porteiro-$REDE.log"

# The two paths this project controls, each with the key that controls it. The
# second one is the demonstration seal: it is listed here while it still stands,
# and the point of the whole directory is that it stops being listed when that
# seal collapses, with no transaction sent to the directory at all.
REGISTRO="${REGISTRO:-gno.land/r/g1vc66p9ku036wj89lldh30khe8aas46rc5k95zv/selo/v5}"
CHAVE_REGISTRO="${CHAVE_REGISTRO:-selo-dev5}"
DEMO="${DEMO:-gno.land/r/g1kudmsg4muwtdnl4fssy23ptf3u8fscuykc3ckq/selo}"
CHAVE_DEMO="${CHAVE_DEMO:-selo-dev4}"

falhas=0

# aplicar <key> <target> <name> <blurb>
aplicar() {
  k="$1"; alvo="$2"; nome="$3"; resumo="$4"
  echo
  echo "### $nome"
  # The key is imported before its address is read, because the address comes
  # out of the container's keybase and not out of a file.
  open_key "$k" || { falhas=$((falhas + 1)); return; }
  echo "signer:   $k ($(address "$k"))"
  echo "target:   $alvo"
  out="$(tx "$k" call -pkgpath "$PORTEIRO_PATH" -func Apply \
    -args "$alvo" -args "$nome" -args "$resumo" \
    -gas-fee "$GAS_FEE" -gas-wanted "$GAS_WANTED" -max-deposit "$MAX_DEPOSIT" \
    -broadcast -chainid "$CHAINID" -remote "$RPC")"
  echo "$out" | grep -Ev '^Enter password\.$|^$'
  case "$out" in
    *OK!*) h="$(tx_hash "$out")"; [ -n "$h" ] && echo "link: $(explorer "$h")" ;;
    *"already in the directory"*) echo "already listed, nothing to do" ;;
    *) echo "PROBLEM: the application did not go through"; falhas=$((falhas + 1)) ;;
  esac
  wait_block
}

{
  echo "# Filling the directory"
  echo "network:   $REDE ($CHAINID)"
  echo "directory: $PORTEIRO_PATH"
  echo

  aplicar "$CHAVE_REGISTRO" "$REGISTRO" \
    "Seal of Powers" \
    "The registry itself, declaring that it has no admin key and holds no funds."

  aplicar "$CHAVE_DEMO" "$DEMO" \
    "Seal of Powers, previous deployment" \
    "A declaration left undefended on purpose. It is listed while its seal stands."

  echo
  echo "## the page"
  gnokey query vm/qrender --data "$PORTEIRO_PATH:" --remote "$RPC" 2>&1 | data_only | head -16

  echo
  if [ "$falhas" -eq 0 ]; then
    echo "VERIFIED: the directory lists both seals, each applied by the key that controls it."
  else
    echo "FAILED: $falhas application(s) did not go through."
  fi
  echo "page: $(page "$PORTEIRO_PATH")"
} 2>&1 | tee "$LOG"

echo "evidence: $LOG"
grep -q '^VERIFIED' "$LOG"
