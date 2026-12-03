#!/usr/bin/env bash
# check-changelog.sh — structural guard for CHANGELOG.md.
#
# WHY THIS EXISTS
#   Between d3dddc2 and 2728b38 the V0.122 entry was re-prepended on each of
#   eight consecutive commits, leaving 16 byte-identical placeholder blocks
#   above the '`# KBS Changelog`' title. Nothing caught it: check-doc-versions.sh
#   deliberately skips CHANGELOG.md, and CI only asserted the file existed.
#   Result: 86 lines of junk at the head of the document for ~13 hours.
#
#   The failure mode is "a tool or agent writes the top entry without checking
#   for an existing one". Any writer that repeats that pattern is caught here,
#   regardless of which tool did it.
#
# Usage:  scripts/check-changelog.sh [INSTANCE_DIR]
#         (default: repo root containing this script; CI may pass an instance)
# CI:     wire into .github/workflows/validate.yml

set -euo pipefail

if [ $# -ge 1 ] && [ -n "${1:-}" ]; then
  ROOT="$1"
else
  ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fi
cd "$ROOT" || { echo "❌ cannot cd to $ROOT"; exit 2; }

CL="CHANGELOG.md"
[ -f "$CL" ] || { echo "❌ $CL not found in $ROOT"; exit 2; }

bad=0
warn=0

# 1. Exactly one H1, and it must precede every H2. The bug buried
#    '# KBS Changelog' at line 87 with 16 H2 sections above it, producing an
#    invalid document outline (H2 before H1).
h1_count=$(grep -c '^# ' "$CL" || true)
if [ "$h1_count" -ne 1 ]; then
  echo "❌ $CL must contain exactly one H1 ('# ...'), found $h1_count"
  bad=1
else
  h1_line=$(grep -n '^# ' "$CL" | head -1 | cut -d: -f1)
  first_h2=$(grep -n '^## ' "$CL" | head -1 | cut -d: -f1 || true)
  if [ -n "${first_h2:-}" ] && [ "$first_h2" -lt "$h1_line" ]; then
    echo "❌ H2 at line $first_h2 appears above the H1 at line $h1_line"
    bad=1
  fi
  if ! head -5 "$CL" | grep -q '^# KBS Changelog'; then
    echo "❌ H1 is not '# KBS Changelog' within the first 5 lines"
    bad=1
  fi
fi

# 2. No two entries may share the same heading line. This is the direct
#    detector for re-prepending: 16 copies of one heading.
dupes=$(grep '^## ' "$CL" | sort | uniq -d || true)
if [ -n "$dupes" ]; then
  echo "❌ duplicate changelog headings in $CL:"
  printf '%s\n' "$dupes" | sed 's/^/     /'
  bad=1
fi

# 3. No unresolved merge-conflict markers in the changelog or VERSION.
#    A real incident: a 'pull --rebase' left VERSION holding both 0.122 and
#    0.130 between <<<<<<< / >>>>>>> markers.
for f in "$CL" VERSION; do
  [ -f "$f" ] || continue
  if grep -nE '^(<<<<<<<|=======|>>>>>>>)' "$f" >/dev/null 2>&1; then
    echo "❌ unresolved conflict markers in $f:"
    grep -nE '^(<<<<<<<|=======|>>>>>>>)' "$f" | sed 's/^/     /'
    bad=1
  fi
done

# 4. No placeholder entries with an empty file reference (the 'process in .'
#    artifact). An entry that names no file records nothing.
placeholder=$(grep -nE '[[:space:]]in \.[[:space:]]*$|process in \.' "$CL" || true)
if [ -n "$placeholder" ]; then
  n=$(printf '%s\n' "$placeholder" | wc -l | tr -d ' ')
  echo "❌ $n placeholder entr(y/ies) with empty filename in $CL"
  printf '%s\n' "$placeholder" | head -3 | cut -d: -f1 | sed 's/^/     line /'
  [ "$n" -gt 3 ] && echo "     … and $((n - 3)) more"
  bad=1
fi

# 5. Non-fatal: two entries sharing a version NUMBER is legal history here
#    (V0.114 was reused for two distinct releases) but worth surfacing.
if [ "$bad" -eq 0 ]; then
  dupvers=$(grep '^## ' "$CL" \
    | grep -oE 'V[0-9]+(\.[0-9]+)*' | sort | uniq -d || true)
  if [ -n "$dupvers" ]; then
    echo "⚠️  repeated version numbers (check these are distinct releases):"
    printf '%s\n' "$dupvers" | sed 's/^/     /'
    warn=1
  fi
fi

if [ "$bad" -eq 0 ]; then
  entries=$(grep -c '^## ' "$CL" || true)
  echo "✅ $CL structurally valid — $entries entries, 1 H1, no duplicates"
  [ "$warn" -gt 0 ] && exit 0
fi
exit $bad
