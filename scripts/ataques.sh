#!/bin/sh
# Four attacks against the Seal of Powers, on a real network, really signed.
#
# Each attack becomes a transaction broadcast with -simulate skip, on purpose:
# without the dry run the transaction enters a block and it is the chain that
# refuses it. The result is a public failed transaction carrying the message of
# the rule that stopped it. Local tests convince someone who reads the code; a
# red transaction in the explorer convinces someone who does not.
#
# One log per attack, in docs/evidencias/attack-<n>-<name>.log.
#
# Run it after scripts/provas.sh, which leaves the teaching target with an open
# contest:
#   docker run --rm -v <project>:/work -e CHAVE=selo-dev2 -e CHAVE2=selo-dev \
#     gno-dev:local sh /work/scripts/ataques.sh
set -u
. /work/scripts/lib-rede.sh

CHAVE2="${CHAVE2:-selo-dev}"
open_key "$CHAVE"  || exit 1
open_key "$CHAVE2" || exit 1
PKG="$(realm_path)" || exit 1

TARGETFILE="$OUT/demo-target-$REDE.txt"
if [ -f "$TARGETFILE" ]; then
  DEMO="$(cat "$TARGETFILE")"
else
  DEMO="${DEMO:-gno.land/r/demo/exemplo-didatico-selo}"
fi

GHOST="gno.land/r/demo/selo-nao-existe"
failures=0

# attack <n> <name> <key> <expected message> <func> <args...>
attack() {
  n="$1"; name="$2"; k="$3"; expected="$4"; f="$5"; shift 5
  log="$OUT/attack-$n-$name.log"
  {
    echo "# Attack $n: $name"
    echo "network:  $REDE ($CHAINID)"
    echo "realm:    $PKG"
    echo "signer:   $k ($(address "$k"))"
    echo "call:     $f"
    echo "expected: the chain refuses with \"$expected\""
    echo
    out="$(tx "$k" call -pkgpath "$PKG" -func "$f" "$@" \
      -gas-fee "$GAS_FEE" -gas-wanted "$GAS_WANTED" -max-deposit "$MAX_DEPOSIT" \
      -broadcast -simulate skip -chainid "$CHAINID" -remote "$RPC")"
    echo "## what the CLI returned on broadcast"
    echo "$out" | grep -Ev '^Enter password\.$|^$'
    h="$(tx_hash "$out")"
    echo
    if [ -z "$h" ]; then
      echo "## PROBLEM: the transaction was never broadcast"
    else
      wait_block
      echo "## what the chain decided"
      res="$(tx_result "$h")"
      echo "$res"
      echo
      echo "## verdict"
      if printf '%s' "$res" | grep -q "$expected"; then
        echo "OK: the transaction failed, and failed by the right rule."
      elif printf '%s' "$res" | grep -q 'result:  accepted'; then
        echo "PROBLEM: the transaction went through. The rule is not in force on the network."
      else
        echo "WARNING: it failed, but not with the expected message."
      fi
      echo "link: $(explorer "$h")"
    fi
  } 2>&1 | tee "$log"
  # The block above runs in a subshell because of tee, so the score comes from the log.
  grep -q '^OK: the transaction failed' "$log" || failures=$((failures + 1))
  echo "evidence: $log"
  echo
}

attack 1 unknown-target "$CHAVE" \
  "no seal for this realm" \
  OpenContest \
  -args "$GHOST" \
  -args "there is no seal here, this contest should never be recorded"

attack 2 repeat-contest "$CHAVE" \
  "you already have an open contest" \
  OpenContest \
  -args "$DEMO" \
  -args "the same address piling a second accusation on top of its own open one"

attack 3 stranger-rebuttal "$CHAVE" \
  "only the declarer can rebut" \
  Rebut \
  -args "$DEMO" \
  -args "I am not the declarer, but let me answer for them"

attack 4 early-settlement "$CHAVE" \
  "rebuttal window is still open" \
  Settle \
  -args "$DEMO"

# The one that matters most. Without this rule anybody could seal a path they do
# not control, contest their own declaration, stay silent, and leave somebody
# else's project marked broken forever, with the real owner locked out because a
# seal is never overwritten.
attack 5 foreign-namespace "$CHAVE" \
  "you can only seal a path in your own namespace" \
  Register \
  -args "gno.land/r/$(address "$CHAVE2")/stolen" \
  -args "I do not control this path and I am declaring about it anyway" \
  -args "whoever I feel like naming" \
  -args "true"

echo "## Attack summary"
if [ "$failures" -eq 0 ]; then
  echo "VERIFIED: all 5 attacks were refused by the chain, each by the right rule."
else
  echo "FAILED: $failures attack(s) did not end as expected. See the logs."
fi
[ "$failures" -eq 0 ]
