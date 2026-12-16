#!/bin/sh
# Publishes the realm on a Gno.land network and measures what the deploy really
# cost.
#
# The cost has two parts and only one of them looks like a fee: the gas fee,
# which is charged at the full -gas-fee value and not by gas consumed, and the
# storage deposit, which leaves the balance and only shows up in vm/qstorage.
# That second number is what decides how much GNOT to buy for mainnet.
#
# If the path already holds the realm, the script does not republish: it
# measures and checks what is on the network, and says which transaction
# published it.
#
# Run:
#   docker run --rm -v <project>:/work gno-dev:local sh /work/scripts/deploy.sh
#   docker run --rm -v <project>:/work -e REDE=main -e CHAVE=selo gno-dev:local sh /work/scripts/deploy.sh
set -u
. /work/scripts/lib-rede.sh

# addpkg burns more gas than an ordinary call, so the ceiling goes up here.
# Measured: 21,670,555 gas for a 419 line realm. The ceiling has room for the
# realm to grow, and the fee only has to cover the ceiling at 1ugnot/1000gas.
GAS_WANTED="${GAS_WANTED_DEPLOY:-35000000}"
GAS_FEE="${GAS_FEE_DEPLOY:-40000ugnot}"

LOG="$OUT/deploy-$REDE.log"
HASHFILE="$OUT/deploy-$REDE.hash"
FEEFILE="$OUT/deploy-$REDE.taxa"
# The storage deposit at deploy time has to be written down when it happens.
# vm/qstorage answers with the realm's storage *now*, which grows with every
# seal written, so querying it later measures the state and not the deploy.
DEPFILE="$OUT/deploy-$REDE.deposito"

open_key "$CHAVE" || exit 1
ADDR="$(address "$CHAVE")"
PKG="$(realm_path)" || exit 1

{
  echo "# Deploy of the Seal of Powers"
  echo "network:  $REDE ($CHAINID)"
  echo "rpc:      $RPC"
  echo "key:      $CHAVE"
  echo "address:  $ADDR"
  echo "pkgpath:  $PKG"
  echo "balance:  $(balance "$ADDR")"
  echo

  if is_published "$PKG"; then
    echo "## 1. already published"
    echo "The path already holds the realm. Nothing was resent: on Gno.land the"
    echo "published source is immutable at that path, and republishing would"
    echo "only produce a failure."
    [ -f "$HASHFILE" ] && echo "transaction that published it: $(cat "$HASHFILE")"
  else
    DIR="$(stage_source "$PKG")"

    echo "## 1. dry run, nothing published (-simulate only)"
    DRY="$(tx "$CHAVE" addpkg \
      -pkgpath "$PKG" -pkgdir "$DIR" \
      -gas-fee "$GAS_FEE" -gas-wanted "$GAS_WANTED" -max-deposit "$MAX_DEPOSIT" \
      -broadcast -simulate only -chainid "$CHAINID" -remote "$RPC")"
    echo "$DRY"
    echo

    case "$DRY" in
      *OK!*) : ;;
      *) echo "## STOPPED: the dry run failed, nothing was published."; exit 1 ;;
    esac

    echo "## 2. publishing for real"
    REAL="$(tx "$CHAVE" addpkg \
      -pkgpath "$PKG" -pkgdir "$DIR" \
      -gas-fee "$GAS_FEE" -gas-wanted "$GAS_WANTED" -max-deposit "$MAX_DEPOSIT" \
      -broadcast -simulate skip -chainid "$CHAINID" -remote "$RPC")"
    echo "$REAL"
    HASH="$(tx_hash "$REAL")"
    [ -n "$HASH" ] && printf '%s\n' "$HASH" > "$HASHFILE"
    printf '%s\n' "$GAS_FEE" > "$FEEFILE"
    wait_block
    # Read the deposit now, while the realm holds only its source and no state.
    storage_deposit "$PKG" > "$DEPFILE"
  fi

  echo
  echo "## 3. what the network says is there"
  echo "published files:"
  gnokey query vm/qfile --data "$PKG" --remote "$RPC" 2>&1 | data_only | head -6
  echo
  echo "storage charged right now: $(storage_deposit "$PKG")"
  echo "  (bytes and deposit in ugnot, at 100 ugnot per byte. This is the realm"
  echo "   today: source plus every seal written since. It is not the cost of"
  echo "   the deploy, which is in section 4.)"
  echo
  echo "the realm's page, first lines:"
  gnokey query vm/qrender --data "$PKG:" --remote "$RPC" 2>&1 | data_only | head -6
  echo

  echo "## 4. deploy cost, added up"
  # The deposit that counts is the one measured at deploy time, before any
  # state existed. Falling back to the live query would report the realm's
  # storage today and call it the deploy cost.
  if [ -f "$DEPFILE" ]; then
    DEP="$(cat "$DEPFILE")"
    echo "(storage measured right after the deploy, before any seal was written)"
  else
    DEP="$(storage_deposit "$PKG")"
    echo "WARNING: no deploy-time measurement on file, so this is the storage"
    echo "now, which includes state written after the deploy and overstates it."
  fi
  DEP_N="$(printf '%s' "$DEP" | sed -n 's/.*deposit: \([0-9]*\).*/\1/p')"
  # What counts is the fee the publishing transaction actually paid, not today's
  # default: the script may run again after the default changes.
  if [ -f "$FEEFILE" ]; then
    FEE_N="$(tr -cd '0-9' < "$FEEFILE")"
  else
    FEE_N="$(printf '%s' "$GAS_FEE" | tr -cd '0-9')"
  fi
  if [ -n "$DEP_N" ] && [ -n "$FEE_N" ]; then
    TOT=$((DEP_N + FEE_N))
    echo "gas fee (full -gas-fee value): $FEE_N ugnot"
    echo "storage deposit:               $DEP_N ugnot"
    echo "total:                         $TOT ugnot = $((TOT / 1000000)).$(printf '%06d' $((TOT % 1000000))) GNOT"
  else
    echo "could not read the deposit from the network"
  fi
  echo

  echo "## 5. links"
  [ -f "$HASHFILE" ] && echo "transaction: $(explorer "$(cat "$HASHFILE")")"
  echo "page:        $(page "$PKG")"
} 2>&1 | tee "$LOG"

echo "evidence: $LOG"
