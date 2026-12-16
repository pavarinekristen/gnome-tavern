#!/bin/sh
# Maps which libraries mainnet actually serves, and what a realm already
# published there is able to compile against.
#
# This is how the friction-log item about stale documentation was settled: the
# docs still teach std and p/demo/*, and neither exists on mainnet.
#
# Run: docker run --rm -v <project>:/work gno-dev:local sh /work/scripts/probe-mainnet.sh
set -u
REMOTE="${REMOTE:-https://rpc.gno.land:443}"
OUT="${OUT:-/work/docs/evidencias}"
mkdir -p "$OUT"

echo "=== 1. every path published on mainnet ==="
gnokey query vm/qpaths --data "gno.land" --remote "$REMOTE" > "$OUT/mainnet-qpaths.txt" 2>&1
tr ' ' '\n' < "$OUT/mainnet-qpaths.txt" | grep '^gno.land/' | sort -u > "$OUT/mainnet-pacotes.txt"
echo "total packages: $(wc -l < "$OUT/mainnet-pacotes.txt")"
echo "p/ packages:    $(grep -c '^gno.land/p/' "$OUT/mainnet-pacotes.txt")"
echo "r/ realms:      $(grep -c '^gno.land/r/' "$OUT/mainnet-pacotes.txt")"

echo
echo "=== 2. is there an avl, ufmt, uassert, seqid or equivalent? ==="
grep -Ei 'avl|ufmt|uassert|seqid|testutils|/md$|markdown' "$OUT/mainnet-pacotes.txt" | head -25 || echo "none"

echo
echo "=== 3. what the official blog imports (it is published there, so it compiles) ==="
gnokey query vm/qfile --data "gno.land/r/gnoland/blog/gnoblog.gno" --remote "$REMOTE" 2>&1 \
  | grep -E '^\s*"|import|^\)' | head -20

echo
echo "=== 4. most reused packages, by organisation prefix ==="
sed 's|^gno.land/p/||' "$OUT/mainnet-pacotes.txt" | grep -v '^gno.land' | cut -d/ -f1 | sort | uniq -c | sort -rn | head -12
