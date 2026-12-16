#!/bin/sh
# Audits the realm's public state, reading only what anybody can read.
#
# Uses no key, signs nothing and trusts nobody's log: it asks Count() through
# vm/qeval, asks the page through vm/qrender, and checks one against the other.
# If the page ever showed one number while the state held another, it would
# surface here.
#
# For every seal listed it also opens the individual page and checks that its
# status matches the table row, and that a contested seal really does have an
# open contest with a deadline.
#
# Ends on a single verdict line.
#
# Run:
#   docker run --rm -v <project>:/work -e PKGPATH=<realm path> \
#     gno-dev:local sh /work/scripts/auditoria.sh
set -u
. /work/scripts/lib-rede.sh

LOG="$OUT/auditoria-$REDE.log"
if [ -z "${PKGPATH:-}" ]; then
  open_key "$CHAVE" >/dev/null 2>&1
fi
PKG="$(realm_path)" || exit 1
problems=0

{
  echo "# Audit of the public state"
  echo "network: $REDE ($CHAINID)"
  echo "realm:   $PKG"
  echo "read by: public queries only, no key and no signature"
  echo

  echo "## 1. what Count() answers"
  COUNT="$(gnokey query vm/qeval --data "$PKG.Count()" --remote "$RPC" 2>&1 | data_only)"
  echo "$COUNT"
  total="$(echo "$COUNT"     | sed -n '1s/(\([0-9]*\) int)/\1/p')"
  contested="$(echo "$COUNT" | sed -n '2s/(\([0-9]*\) int)/\1/p')"
  broken="$(echo "$COUNT"    | sed -n '3s/(\([0-9]*\) int)/\1/p')"
  echo "read: total=$total contested=$contested broken=$broken"
  echo

  echo "## 2. what the page shows"
  PAGE="$(gnokey query vm/qrender --data "$PKG:" --remote "$RPC" 2>&1 | data_only)"
  if [ -z "$PAGE" ]; then
    echo "STOPPED: the page came back empty."
    exit 1
  fi
  rows="$(echo "$PAGE" | grep -c '^| \[')"
  page_contested="$(echo "$PAGE" | grep '^| \[' | grep -c '_contested_')"
  page_broken="$(echo "$PAGE"    | grep '^| \[' | grep -c '\*\*broken\*\*')"
  echo "seal rows in the table:  $rows"
  echo "marked as contested:     $page_contested"
  echo "marked as broken:        $page_broken"
  echo "page header: $(echo "$PAGE" | grep -m1 'seals,')"
  echo

  echo "## 3. state against page"
  compare() {
    name="$1"; a="$2"; b="$3"
    if [ "$a" = "$b" ]; then
      echo "ok    $name: $a on both sides"
    else
      echo "ERROR $name: Count() says $a, the page shows $b"
      problems=$((problems + 1))
    fi
  }
  compare "total seals" "$total"     "$rows"
  compare "contested"   "$contested" "$page_contested"
  compare "broken"      "$broken"    "$page_broken"
  echo

  echo "## 4. every seal, on its own page"
  echo "$PAGE" | grep '^| \[' | sed -n 's/^| \[\([^]]*\)\].*/\1/p' | while read -r target; do
    detail="$(gnokey query vm/qrender --data "$PKG:$target" --remote "$RPC" 2>&1 | data_only)"
    status="$(printf '%s' "$detail" | sed -n 's/^- Status: //p' | head -1)"
    open_contests="$(printf '%s' "$detail" | grep -c '^### .* open$')"
    deadline="$(printf '%s' "$detail" | sed -n 's/^- Rebuttal window closes //p' | tail -1)"
    case "$status" in
      '_contested_')
        if [ "$open_contests" -ge 1 ] && [ -n "$deadline" ]; then
          echo "ok    $target: contested, with an open contest and deadline $deadline"
        else
          echo "ERROR $target: marked contested, but has no open contest with a deadline"
        fi ;;
      '**broken**')
        if printf '%s' "$detail" | grep -q '^### .* sustained$'; then
          echo "ok    $target: broken, with the sustained contest on record"
        else
          echo "ERROR $target: broken without a sustained contest"
        fi ;;
      'declared')
        if [ "$open_contests" -eq 0 ]; then
          echo "ok    $target: declared, no open contest"
        else
          echo "ERROR $target: declared, but has an open contest"
        fi ;;
      *)
        echo "ERROR $target: unknown status: $status" ;;
    esac
  done > /tmp/audit-seals.txt
  cat /tmp/audit-seals.txt
  seal_errors="$(grep -c '^ERROR' /tmp/audit-seals.txt)"
  problems=$((problems + seal_errors))
  echo

  if [ "$problems" -eq 0 ]; then
    echo "VERIFIED: $total seal(s), $contested contested, $broken broken. State and page agree."
  else
    echo "FAILED: $problems mismatch(es) between the state and the page."
  fi
} 2>&1 | tee "$LOG"

echo "evidence: $LOG"
grep -q '^VERIFIED' "$LOG"
