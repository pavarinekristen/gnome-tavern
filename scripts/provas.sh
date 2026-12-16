#!/bin/sh
# Proof transactions for the Seal of Powers, on a real network.
#
# Produces the whole lifecycle as signed transactions:
#   1. the registry seals itself, declaring it has no owner;
#   2. a second address contests that declaration;
#   3. the declarer rebuts, and the seal goes back to valid with the accusation
#      kept beside it;
#   4. a teaching target is sealed and contested, and left in silence.
#
# Step 4 starts the clock: 24 hours later anyone can settle with
# scripts/liquidar.sh and the seal breaks forever. That is the proof the rule
# depends on nobody holding an admin key, because no admin key exists.
#
# Both addresses are ours. The broken-seal demonstration is staged: the
# mechanism is real, the dispute is not. That is written here and it is written
# in the README.
#
# Run:
#   docker run --rm -v <project>:/work -e CHAVE=selo-dev2 -e CHAVE2=selo-dev \
#     gno-dev:local sh /work/scripts/provas.sh
set -u
. /work/scripts/lib-rede.sh

CHAVE2="${CHAVE2:-selo-dev}"   # the challenger, a different address from the declarer
LOG="$OUT/provas-$REDE.log"
TARGETFILE="$OUT/demo-target-$REDE.txt"

open_key "$CHAVE"  || exit 1
open_key "$CHAVE2" || exit 1
PKG="$(realm_path)" || exit 1
A1="$(address "$CHAVE")"
A2="$(address "$CHAVE2")"

# The demonstration target is a realm the challenger's own address controls,
# because the registry only accepts a path inside the declarer's namespace, and
# because hanging a false declaration on somebody else's project name would be
# exactly the abuse this registry exists to make expensive.
#
# It defaults to the previous version of this very registry, which that address
# really did publish. The declaration made about it will be deliberately false
# in one field, so that the accusation against it can be true.
DEMO="${DEMO:-gno.land/r/$(address "$CHAVE2")/selo}"

# call <title> <key> <func> <args...> -> runs it and shows the outcome
call() {
  title="$1"; k="$2"; f="$3"; shift 3
  echo
  echo "### $title"
  echo "signer:   $k ($(address "$k"))"
  echo "function: $f"
  out="$(tx "$k" call -pkgpath "$PKG" -func "$f" "$@" \
    -gas-fee "$GAS_FEE" -gas-wanted "$GAS_WANTED" -max-deposit "$MAX_DEPOSIT" \
    -broadcast -chainid "$CHAINID" -remote "$RPC")"
  echo "$out" | grep -Ev '^Enter password\.$|^$'
  h="$(tx_hash "$out")"
  [ -n "$h" ] && echo "link: $(explorer "$h")"
  wait_block
}

{
  echo "# Proof transactions for the Seal of Powers"
  echo "network:    $REDE ($CHAINID)"
  echo "realm:      $PKG"
  echo "declarer:   $CHAVE  $A1"
  echo "challenger: $CHAVE2  $A2"
  echo "teaching target: $DEMO"
  echo
  echo "Both addresses are ours, so the dispute is staged. What is not staged:"
  echo "the false declaration really is false, the evidence against it really is"
  echo "true and checkable, the clock really runs, and the settlement really is"
  echo "irreversible."

  echo
  echo "## 1. the registry seals itself"
  call "Register of the realm itself" "$CHAVE" Register \
    -args "$PKG" \
    -args "nobody: this realm has no admin key and no owner field" \
    -args "nobody: this realm holds no funds and has no function that moves any" \
    -args "false"

  echo
  echo "## 2. another address contests the declaration"
  call "OpenContest against the realm itself" "$CHAVE2" OpenContest \
    -args "$PKG" \
    -args "The declaration says nobody can move funds out. There is no withdraw function, true, but there is also nothing refusing coins sent to this realm's address, and no banker anywhere in the source. Value can enter and can never leave. 'Nobody can withdraw' is true in a way the declaration does not admit."

  echo
  echo "## 3. the declarer rebuts, in time"
  call "Rebut" "$CHAVE" Rebut \
    -args "$PKG" \
    -args "Correct, and the declaration stands as written: nobody can withdraw, this realm included. Coins sent here are stuck forever, so do not send any. The accusation is right that the wording undersells the consequence, and it stays on this page beside this answer for exactly that reason."

  echo
  echo "## 4. a declaration that is false on purpose, and will stay silent"
  echo "The declarer below really does control this path. The 'upgradable: true'"
  echo "field is the lie: a published Gno.land package path is immutable, so that"
  echo "realm cannot be upgraded by anyone, including its author."
  call "Register of the demonstration target" "$CHAVE2" Register \
    -args "$DEMO" \
    -args "nobody" \
    -args "nobody" \
    -args "true"

  call "OpenContest against the demonstration target" "$CHAVE" OpenContest \
    -args "$DEMO" \
    -args "The declaration claims the code can still change. A published package path on Gno.land is immutable: addpkg to an existing path is refused, so no version of this realm can ever replace it. The claim is false and the declarer knows it."

  printf '%s\n' "$DEMO" > "$TARGETFILE"

  echo
  echo "## 5. public state after the proofs"
  echo "count (total, contested, broken):"
  gnokey query vm/qeval --data "$PKG.Count()" --remote "$RPC" 2>&1 | data_only
  echo
  echo "the realm's page:"
  gnokey query vm/qrender --data "$PKG:" --remote "$RPC" 2>&1 | data_only
  echo
  echo "the teaching target's page, with the open contest and the deadline:"
  gnokey query vm/qrender --data "$PKG:$DEMO" --remote "$RPC" 2>&1 | data_only

  echo
  echo "## 6. what is left"
  echo "The contest from step 4 stays open for 24 hours of block time."
  echo "After that, run scripts/liquidar.sh and the seal breaks forever."
  echo "page: $(page "$PKG")"
} 2>&1 | tee "$LOG"

echo "evidence: $LOG"
