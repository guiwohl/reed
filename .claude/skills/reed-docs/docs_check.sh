#!/usr/bin/env bash
# Deterministic docs-pattern linter for reed.
#
# FAIL (exit 1) on any of:
#   1. .claude/CLAUDE.md over the hard line ceiling — deep documentation creeping
#      back into the master file (depth belongs in docs/)
#   2. a file under docs/ that is not listed in the docs/CLAUDE.md index
#   3. a broken relative link in .claude/CLAUDE.md or any docs/ markdown file
#
# WARN (never fails the run) on:
#   - .claude/CLAUDE.md over the soft line ceiling
#   - .claude/CLAUDE.md heavy on code blocks (depth-creep signal)
#
# Usage:
#   bash docs_check.sh [repo_root]   # default: git toplevel, else CWD
#   exit 0 = clean, exit 1 = hard failure(s)
set -u

ROOT="${1:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
MASTER="$ROOT/.claude/CLAUDE.md"
INDEX="$ROOT/docs/CLAUDE.md"
HARD_MAX_LINES=120
WARN_MAX_LINES=90
WARN_MAX_CODEBLOCKS=4

fails=0
warns=0
fail() { echo "FAIL: $1"; fails=$((fails + 1)); }
warn() { echo "WARN: $1"; warns=$((warns + 1)); }

[ -f "$MASTER" ] || fail ".claude/CLAUDE.md (the master file) is missing"
[ -f "$INDEX" ] || fail "docs/CLAUDE.md (the index) is missing"

# --- 1. master file stays lean -------------------------------------------------
if [ -f "$MASTER" ]; then
  lines=$(wc -l < "$MASTER")
  if [ "$lines" -gt "$HARD_MAX_LINES" ]; then
    fail ".claude/CLAUDE.md is $lines lines (> $HARD_MAX_LINES) — it has grown deep documentation; relocate depth into docs/ and leave pointers"
  elif [ "$lines" -gt "$WARN_MAX_LINES" ]; then
    warn ".claude/CLAUDE.md is $lines lines (> $WARN_MAX_LINES) — trim toward critical rules + pointers"
  fi
  blocks=$(($(grep -c '^```' "$MASTER") / 2))
  if [ "$blocks" -gt "$WARN_MAX_CODEBLOCKS" ]; then
    warn ".claude/CLAUDE.md has $blocks code blocks (> $WARN_MAX_CODEBLOCKS) — depth-creep signal, move detail to docs/"
  fi
fi

# --- 2. every docs/ file is listed in the index --------------------------------
if [ -f "$INDEX" ] && [ -d "$ROOT/docs" ]; then
  while IFS= read -r f; do
    rel="${f#"$ROOT"/docs/}"
    [ "$rel" = "CLAUDE.md" ] && continue
    if ! grep -qF "$rel" "$INDEX"; then
      fail "docs/$rel is not listed in docs/CLAUDE.md — one line per doc, keep the index current"
    fi
  done < <(find "$ROOT/docs" -type f | sort)
fi

# --- 3. no broken relative links ------------------------------------------------
check_links() {
  local file="$1" dir link target path
  dir=$(dirname "$file")
  grep -oE '\]\([^)]+\)' "$file" 2>/dev/null | sed -E 's/^\]\(//; s/\)$//' |
    while IFS= read -r link; do
      link="${link%% *}" # drop optional "title" part
      case "$link" in
        http://* | https://* | mailto:* | tel:* | \#*) continue ;;
      esac
      target="${link%%#*}"
      [ -z "$target" ] && continue
      if [ "${target#/}" != "$target" ]; then
        path="$ROOT$target"
      else
        path="$dir/$target"
      fi
      [ -e "$path" ] || echo "${file#"$ROOT"/} -> [$link]"
    done
}

broken=$(
  {
    [ -f "$MASTER" ] && echo "$MASTER"
    [ -d "$ROOT/docs" ] && find "$ROOT/docs" -type f -name '*.md' | sort
  } | while IFS= read -r f; do check_links "$f"; done
)
if [ -n "$broken" ]; then
  while IFS= read -r line; do
    [ -n "$line" ] && fail "broken link: $line"
  done <<< "$broken"
fi

# --- report ---------------------------------------------------------------------
echo
echo "docs-check @ $ROOT"
if [ "$fails" -gt 0 ]; then
  echo "RESULT: FAIL ($fails failure(s), $warns warning(s))"
  exit 1
fi
echo "RESULT: PASS — docs follow the pattern ($warns warning(s))"
exit 0
