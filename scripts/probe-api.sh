#!/bin/sh
# Scratch probe: finds the current shape of the interrealm API in the toolchain
# that is actually installed, because the public docs are behind. Rewritten
# whenever a different question comes up; kept in the repository only so the
# answers in the friction log can be reproduced.
set -u
echo "=== methods on the realm type (interrealm v2) ==="
grep -rhnE 'func \(r realm\)|func \(rlm realm\)|\.Previous\(\)|\.Sub\(' /gno/gnovm/stdlibs/ --include='*.gno' | head -12
echo
echo "=== cur.Previous() in the examples ==="
grep -rhn 'cur.Previous()' /gno/examples --include='*.gno' | head -8
echo
echo "=== cur.Sub( in the examples ==="
grep -rhn 'cur.Sub(' /gno/examples --include='*.gno' | head -5
