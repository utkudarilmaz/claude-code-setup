#!/usr/bin/env bash
# Usage: sync-conventions.sh [--check] <target file> <source file>...
# Writes the sources, joined in order, to the target.
# Env: DRY_RUN=1 prints the change and writes nothing.
set -euo pipefail

check=0
if [ "${1:-}" = "--check" ]; then
  check=1
  shift
fi

if [ "$#" -lt 2 ] || [ -z "$1" ]; then
  echo "Usage: sync-conventions.sh [--check] <target file> <source file>..." >&2
  exit 1
fi

target="$1"
shift
name=$(basename "$target")

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
cat "$@" > "$tmp"

if cmp -s "$tmp" "$target"; then
  [ "$check" = "1" ] || echo "Unchanged: $name"
  exit 0
fi
[ "$check" = "1" ] && exit 1

if [ "${DRY_RUN:-0}" = "1" ]; then
  if [ -f "$target" ]; then
    echo "Would update: $name"
    diff "$target" "$tmp" || true
  else
    echo "Would add: $name"
  fi
  exit 0
fi

mkdir -p "$(dirname "$target")"
cat "$tmp" > "$target"
echo "Updated: $name"
