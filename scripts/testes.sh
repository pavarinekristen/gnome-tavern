#!/bin/sh
# Runs the realm's tests and saves the output as versioned evidence.
#
# Run it through the project shortcut:
#   docker run --rm -v <project>:/work -v <project>/realm/selo:/gno/examples/gno.land/r/selo \
#     gno-dev:local sh /work/scripts/testes.sh
set -eu
OUT="${OUT:-/work/docs/evidencias}"
mkdir -p "$OUT"

cd /gno/examples/gno.land/r/selo
gno test -v . 2>&1 | tee "$OUT/testes.log"
echo "evidence: $OUT/testes.log"
