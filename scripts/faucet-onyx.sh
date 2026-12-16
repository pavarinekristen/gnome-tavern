#!/bin/sh
# Asks the Onyx faucet for test GNOT for the given address and checks the
# balance afterwards.
# Usage: sh /work/scripts/faucet-onyx.sh g1...
set -u
ADDR="${1:?give the g1 address}"
RPC="${RPC:-https://rpc.onyx.testnets.gno.land:443}"
OUT="${OUT:-/work/docs/evidencias}"
mkdir -p "$OUT"
LOG="$OUT/faucet-onyx.log"

# The log accumulates: each request becomes a new block, so that funding one
# address does not erase the receipt of another.
{
  echo
  echo "# Onyx faucet"
  echo "address: $ADDR"
  echo
  echo "## request"
  curl -s -X POST https://faucet-agent.onyx.testnets.gno.land/fund \
    -H 'Content-Type: application/json' \
    -d "{\"address\":\"$ADDR\",\"chain_id\":\"onyx-1\"}" | head -c 600
  echo
  echo
  echo "## balance afterwards"
  gnokey query bank/balances/"$ADDR" --remote "$RPC" 2>&1 | head -6
} 2>&1 | tee -a "$LOG"
echo "evidence: $LOG"
