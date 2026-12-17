#!/bin/sh
# Proves the tests have teeth: breaks one rule at a time and shows the right
# test failing. Always restores the file at the end, including on interrupt.
#
# A test that passes against broken code is not evidence.
#
# Run: docker run --rm -v <project>:/work -v <project>/realm/selo:/gno/examples/gno.land/r/selo \
#        gno-dev:local sh /work/scripts/sabotagem.sh
set -u
OUT="${OUT:-/work/docs/evidencias}"
SRC=/gno/examples/gno.land/r/selo/selo.gno
mkdir -p "$OUT"
LOG="$OUT/sabotagem.log"

cp "$SRC" /tmp/selo.gno.bak
restore() { cp /tmp/selo.gno.bak "$SRC"; }
trap restore EXIT INT TERM

cd /gno/examples/gno.land/r/selo
failures=0

sabotage() {
  name="$1"; from="$2"; to="$3"; expected="$4"
  echo
  echo "## Sabotage: $name"
  restore
  # The delimiter is @ because the patterns contain | and / but never @.
  sed -i "s@$from@$to@" "$SRC"
  if ! grep -q 'SABOTAGED' "$SRC"; then
    echo "ERROR: the sabotage was not applied, the pattern did not match"
    failures=$((failures + 1))
    return
  fi
  if gno test . >/tmp/sab.out 2>&1; then
    echo "PROBLEM: the tests passed with the rule broken, so they have no teeth"
    failures=$((failures + 1))
  else
    echo "expected: failed"
    grep -E '^--- FAIL' /tmp/sab.out | head -4
    if grep -q "$expected" /tmp/sab.out; then
      echo "and it failed in the right test: $expected"
    else
      echo "WARNING: it failed, but not in the expected test ($expected)"
      failures=$((failures + 1))
    fi
  fi
}

{
  echo "# Sabotaging the rules of the Seal of Powers"
  echo
  echo "## 1. With the code intact, the tests pass"
  gno test . 2>&1 | tail -2

  sabotage "a duplicate seal stops being refused" \
    'if seals.Has(target) {' \
    'if false { // SABOTAGED' \
    'TestRegisterRejectsDuplicate'

  sabotage "the rebuttal window stops being enforced, the seal breaks at once" \
    'if time.Now().Unix() <= deadline {' \
    'if false \&\& time.Now().Unix() <= deadline { // SABOTAGED' \
    'TestSettleRejectedBeforeDeadline'

  sabotage "anyone may rebut on the declarer's behalf" \
    'if cur.Previous().Address() != s.Declarer {' \
    'if false { // SABOTAGED' \
    'TestRebutRejectsStranger'

  # The two rules below were added after a review found that the registry could
  # be turned into a weapon. Sabotaging them proves the tests that guard the
  # fixes would actually catch a regression.
  sabotage "a stranger may seal a path they do not control" \
    'if !strings.HasPrefix(target, mine) || len(target) == len(mine) {' \
    'if false { // SABOTAGED' \
    'TestRegisterRejectsForeignNamespace'

  sabotage "a rebuttal answers only the newest accusation instead of all of them" \
    'if s.unanswered(i) {' \
    'if i == len(s.Contests)-1 { // SABOTAGED' \
    'TestOneRebuttalAnswersEveryStandingContest'

  sabotage "an accusation filed in the same block as a rebuttal gets stuck" \
    'c.OpenedAt >= s.AnsweredThrough' \
    'c.OpenedAt > s.AnsweredThrough // SABOTAGED' \
    'TestContestInSameBlock'

  # The one a reader should try to break by hand. Taking the escape out changes
  # nothing anyone would notice: every page still renders and every honest seal
  # still looks right. What comes back is the ability for a stranger to print a
  # row claiming somebody else's realm is broken, on the page whose own footer
  # promises that cannot happen.
  sabotage "text a caller chose reaches the page unescaped" \
    "case r == '|', r == '\[', r == '\]', r == '(', r == ')', r == '\`':" \
    'case false: // SABOTAGED' \
    'TestRenderEscapesHostileFields'

  echo
  echo "## Restoring"
  restore
  if gno test . >/dev/null 2>&1; then
    echo "file restored and the tests are green again"
  else
    echo "ERROR: the file did not go back to green after restoring"
    failures=$((failures + 1))
  fi

  echo
  if [ "$failures" -eq 0 ]; then
    echo "VERIFIED: all 7 broken rules brought down the right test. The tests have teeth."
  else
    echo "FAILED: $failures problem(s). See the marked lines above."
  fi
} 2>&1 | tee "$LOG"

restore
echo "evidence: $LOG"
# The block above runs in a subshell because of the tee, so the failures
# counted in there never reach this line. The verdict comes from the log
# instead, the same way the readonly proof scores itself.
grep -q '^VERIFIED' "$LOG"
