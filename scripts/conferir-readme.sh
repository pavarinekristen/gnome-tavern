#!/bin/sh
# The README's contract is that its numbers are copied from logs. This makes the
# contract executable: it reads the headline figures out of the logs and fails
# when the README does not carry them. It exists because the drift happened
# twice, both times the same way: logs were generated, the code moved, and the
# README kept quoting the smaller program.
#
# Run: docker run --rm -v <project>:/work gno-dev:local sh /work/scripts/conferir-readme.sh
set -u
README="${README:-/work/README.md}"
OUT="${OUT:-/work/docs/evidencias}"
falhas=0

# exigir <figure> <where it came from>
exigir() {
  if grep -qF "$1" "$README"; then
    echo "ok:      $1   ($2)"
  else
    echo "MISSING: $1   ($2)"
    falhas=$((falhas + 1))
  fi
}

testes_selo=$(grep -c '^--- PASS' "$OUT/testes.log")
testes_port=$(grep -c '^--- PASS' "$OUT/testes-porteiro.log")
# Summed as a float and grouped by hand: the total is past 2^31, and %d in this
# awk truncates it to 2,147,483,647, which is exactly the kind of silently
# wrong number this script exists to catch.
agrupar='function fmt(n,  s, out) { s = sprintf("%.0f", n);
  while (length(s) > 3) { out = "," substr(s, length(s)-2) out; s = substr(s, 1, length(s)-3) }
  return s out }'
gas_fmt=$(grep -o '^--- GAS: *[0-9]*' "$OUT/testes.log" | grep -o '[0-9]*' \
  | awk "$agrupar"' { s += $1 } END { print fmt(s) }')
sha_selo=$(sed -n 's/^selo.gno: identical ([0-9]* bytes, sha256 \([0-9a-f]*\)\.\{3\}).*/\1/p' \
  "$OUT/diff-fonte-selo-onyx.log" | head -1)
bytes_selo=$(sed -n 's/^selo.gno: identical (\([0-9]*\) bytes.*/\1/p' \
  "$OUT/diff-fonte-selo-onyx.log" | head -1)
bytes_fmt=$(printf '%s' "$bytes_selo" | awk "$agrupar"' { print fmt($1) }')

exigir "$testes_selo tests" "testes.log PASS count"
exigir "$testes_port more for the directory" "testes-porteiro.log PASS count"
exigir "$gas_fmt" "testes.log GAS sum"
exigir "$sha_selo" "diff-fonte-selo-onyx.log sha256"
exigir "$bytes_fmt bytes" "diff-fonte-selo-onyx.log size"

echo
if [ "$falhas" -eq 0 ]; then
  echo "VERIFIED: the README carries the figures its logs print."
else
  echo "FAILED: $falhas figure(s) in the logs are not in the README."
fi
[ "$falhas" -eq 0 ]
