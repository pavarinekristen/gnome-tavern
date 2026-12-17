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
# The status of the line above is tee's, which is always 0, so a red test run
# would still leave this script green. The verdict comes from the log instead,
# the same way the sabotage and readonly scripts score themselves: gno test
# closes the run with an "ok" line when it passes and with "FAIL" when it does
# not.
grep -q '^ok' "$OUT/testes.log"
