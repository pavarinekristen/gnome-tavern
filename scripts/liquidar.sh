#!/bin/sh
# Settles the open contest and breaks the seal, forever.
#
# It only works once the rebuttal window has closed. Before that the chain
# refuses, and that refusal is on record in
# docs/evidencias/attack-4-early-settlement.log. No key can bring it
# forward and no key can undo it: whoever signs here holds no power over the
# seal, they are only pressing a button the clock already unlocked.
#
# Run:
#   docker run --rm -v <project>:/work -e CHAVE=selo-dev2 gno-dev:local sh /work/scripts/liquidar.sh
set -u
. /work/scripts/lib-rede.sh

LOG="$OUT/liquidacao-$REDE.log"
TARGETFILE="$OUT/demo-target-$REDE.txt"
open_key "$CHAVE" || exit 1
PKG="$(realm_path)" || exit 1

if [ -f "$TARGETFILE" ]; then
  DEMO="$(cat "$TARGETFILE")"
else
  DEMO="${DEMO:?could not find the demonstration target, pass DEMO=<path>}"
fi

{
  echo "# Settlement: the seal breaks"
  echo "network: $REDE ($CHAINID)"
  echo "realm:   $PKG"
  echo "target:  $DEMO"
  echo "signer:  $CHAVE ($(address "$CHAVE")), who is not the declarer and does not need to be"
  echo

  echo "## 1. how the seal looked before"
  gnokey query vm/qrender --data "$PKG:$DEMO" --remote "$RPC" 2>&1 | data_only
  echo

  echo "## 2. Settle"
  out="$(tx "$CHAVE" call -pkgpath "$PKG" -func Settle \
    -args "$DEMO" \
    -gas-fee "$GAS_FEE" -gas-wanted "$GAS_WANTED" -max-deposit "$MAX_DEPOSIT" \
    -broadcast -chainid "$CHAINID" -remote "$RPC")"
  echo "$out" | grep -Ev '^Enter password\.$|^$'
  h="$(tx_hash "$out")"
  [ -n "$h" ] && echo "link: $(explorer "$h")"
  wait_block
  echo

  echo "## 3. how the seal looks now"
  after="$(gnokey query vm/qrender --data "$PKG:$DEMO" --remote "$RPC" 2>&1 | data_only)"
  echo "$after"
  echo

  echo "## 4. and it stays broken, for anyone who tries to clear it"
  for pair in "OpenContest:trying to reopen the case" "Rebut:answering after the fact"; do
    f="${pair%%:*}"; a="${pair#*:}"
    echo
    echo "trying $f:"
    t="$(tx "$CHAVE" call -pkgpath "$PKG" -func "$f" -args "$DEMO" -args "$a" \
      -gas-fee "$GAS_FEE" -gas-wanted "$GAS_WANTED" -max-deposit "$MAX_DEPOSIT" \
      -broadcast -simulate skip -chainid "$CHAINID" -remote "$RPC")"
    th="$(tx_hash "$t")"
    if [ -n "$th" ]; then
      wait_block
      tx_result "$th"
      echo "link: $(explorer "$th")"
    else
      echo "it was not broadcast"
    fi
  done
  echo

  echo "## 5. verdict"
  if printf '%s' "$after" | grep -q 'Status: \*\*broken\*\*'; then
    echo "VERIFIED: the seal is broken, by the deadline passing, with nobody deciding."
  else
    echo "FAILED: the seal did not end up broken. See section 3."
  fi
  echo "page: $(page "$PKG")"
} 2>&1 | tee "$LOG"

echo "evidence: $LOG"
grep -q '^VERIFIED' "$LOG"
