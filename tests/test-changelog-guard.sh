#!/usr/bin/env bash
# ──────────────────────────────────────────────────────────────────────────────
# Behavioural regression tests for scripts/check-changelog.sh
#
#   tests/test-changelog-guard.sh [SYSTEM_REPO]
#
# Runs against fixtures in a temp dir — does NOT need an installed instance.
#
# Each case asserts in BOTH directions, per the V0.121 convention:
#   - shapes that MUST fail (the real incident, reproduced from git history)
#   - shapes that MUST pass (so the guard cannot over-block valid history)
# ──────────────────────────────────────────────────────────────────────────────
set -uo pipefail

REPO="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
GUARD="$REPO/scripts/check-changelog.sh"
if [ ! -f "$GUARD" ]; then
  echo "ERROR: not found: $GUARD" >&2
  exit 2
fi

PASS=0
FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ✅ $1"; }
bad() { FAIL=$((FAIL+1)); echo "  ❌ $1"; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# run_guard <changelog-body> [<version-file>] -> echoes guard output, sets $RC
run_guard() {
  local dir="$WORK/g-$RANDOM"
  mkdir -p "$dir"
  printf '%b\n' "$1" > "$dir/CHANGELOG.md"
  if [ $# -ge 2 ]; then
    printf '%b\n' "$2" > "$dir/VERSION"
  else
    printf '0.130\n' > "$dir/VERSION"
  fi
  OUT=$(bash "$GUARD" "$dir" 2>&1)
  RC=$?
}

expect_fail() { # <label>
  [ "$RC" -ne 0 ] && ok "$1" || bad "$1 — guard PASSED but should have FAILED"
}
expect_pass() { # <label>
  [ "$RC" -eq 0 ] && ok "$1" || bad "$1 — guard FAILED but should have PASSED"
}

VALID='# KBS Changelog

## V0.130 — Something real
- **scripts/x.sh — new file.** Does a thing.
- **VERSION → 0.130.**

## V0.129 — Something else
- **VERSION → 0.129.**'

echo "── check-changelog.sh — must FAIL ──"

# The real incident: 16 byte-identical placeholder blocks above the H1.
BLOCK='## V0.122 - New Model Onboarding Process

  - Formalized new model integration checklist and process in .
  - Added documentation for the model onboarding workflow.'
DUPES=""
for _ in $(seq 1 16); do DUPES="${DUPES}${BLOCK}

"; done
DUPES="${DUPES}# KBS Changelog

${VALID#\# KBS Changelog

}"
run_guard "$DUPES"; expect_fail "16 re-prepended duplicate headings are rejected"

# Even two copies must be caught.
run_guard "## V0.122 - New Model Onboarding Process
- a

## V0.122 - New Model Onboarding Process
- a

# KBS Changelog

## V0.130 — ok"
expect_fail "two identical headings are rejected"

# H2 above H1 breaks the document outline.
run_guard "## V0.130 — first
- a

# KBS Changelog"
expect_fail "an H2 appearing above the H1 is rejected"

# No H1 at all.
run_guard "## V0.130 — only entries
- a"
expect_fail "a changelog with no H1 is rejected"

# Placeholder entry naming no file.
run_guard "# KBS Changelog

## V0.130 — x
- Formalized things in ."
expect_fail "an entry with an empty filename is rejected"

# Unresolved conflict markers (the real VERSION rebase incident).
run_guard "$VALID" '<<<<<<< Updated upstream
0.122
=======
0.130
>>>>>>> Stashed changes'
expect_fail "conflict markers in VERSION are rejected"

echo "── check-changelog.sh — must PASS ──"

run_guard "$VALID";                     expect_pass "a valid changelog passes"

# Two releases legitimately sharing a number must only WARN, never fail.
run_guard "# KBS Changelog

## V0.114 — Semantic Retrieval (RAG alongside)
- a

## V0.114 — Journal Operations & Hourly Automation (former V11.4)
- b"
expect_pass "two distinct releases sharing a version number only warn"

# Headings containing a word repeated elsewhere must not trip exact-dupe logic.
run_guard "# KBS Changelog

## V0.130 — backup outcome
- a

## V0.129 — backup intent
- b"
expect_pass "distinct headings mentioning the same word pass"

echo "── real repository state ──"
if [ -f "$REPO/CHANGELOG.md" ]; then
  OUT=$(bash "$GUARD" "$REPO" 2>&1); RC=$?
  expect_pass "the committed CHANGELOG.md is structurally valid"
fi

# ── Summary ──────────────────────────────────────────────────────────────────
echo ""
if [ "$FAIL" -eq 0 ]; then
  echo "changelog guard tests: $PASS passed, 0 failed"
  exit 0
fi
echo "changelog guard tests: $PASS passed, $FAIL FAILED"
exit 1
