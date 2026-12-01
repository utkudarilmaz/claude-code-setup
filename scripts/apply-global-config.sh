#!/usr/bin/env bash
# Usage: apply-global-config.sh [--check] <base claude.json> <claude home> <default home>
# Env: DRY_RUN=1 prints the change and writes nothing.
set -euo pipefail

if ! command -v jq >/dev/null 2>&1; then
  echo "jq is required to merge .claude.json. Install it and run again." >&2
  exit 1
fi

check=0
if [ "${1:-}" = "--check" ]; then
  check=1
  shift
fi

if [ "$#" -ne 3 ]; then
  echo "Usage: apply-global-config.sh [--check] <base claude.json> <claude home> <default home>" >&2
  exit 1
fi

base="$1"
home="${2%/}"
default_home="${3%/}"

if [ "$home" = "$default_home" ]; then
  target="$(dirname "$home")/.claude.json"
else
  target="$home/.claude.json"
fi

if [ ! -f "$target" ]; then
  [ "$check" = "1" ] && exit 1
  echo "Skipped: $target not found. Start Claude Code once, then run again."
  exit 0
fi

if ! jq -e 'type == "object"' "$target" >/dev/null 2>&1; then
  echo "Not changed: $target must hold one JSON object." >&2
  exit 1
fi

changes=$(jq -r --slurpfile base "$base" \
  '. as $t | $base[0] | to_entries[] | select($t[.key] != .value) | .key' "$target")

if [ -z "$changes" ]; then
  [ "$check" = "1" ] && exit 0
  echo "Unchanged: $target"
  exit 0
fi

[ "$check" = "1" ] && exit 1

if [ "${DRY_RUN:-0}" = "1" ]; then
  echo "Would set in $target: $(echo "$changes" | tr '\n' ' ')"
  exit 0
fi

tmp="$target.tmp.$$"
trap 'rm -f "$tmp"' EXIT
jq --slurpfile base "$base" '. * $base[0]' "$target" > "$tmp"
chmod "$(stat -c %a "$target" 2>/dev/null || stat -f %Lp "$target")" "$tmp"
mv "$tmp" "$target"
echo "Updated: $target ($(echo "$changes" | tr '\n' ' ' | sed 's/ $//'))"
