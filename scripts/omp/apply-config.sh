#!/usr/bin/env bash
# Usage: apply-config.sh [--check] <base config.json> <omp agent dir>
# Merges each record in the base into the same omp setting. Base entries win, other entries stay.
# Any other value in the base replaces the setting.
# Env: DRY_RUN=1 prints the change and writes nothing.
set -euo pipefail

check=0
if [ "${1:-}" = "--check" ]; then
  check=1
  shift
fi

if [ "$#" -ne 2 ] || [ -z "$2" ]; then
  echo "Usage: apply-config.sh [--check] <base config.json> <omp agent dir>" >&2
  exit 1
fi

for tool in jq omp; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "$tool is required to update the omp config. Install it and run again." >&2
    exit 1
  fi
done

base="$1"
home="$2"
config="$home/config.yml"

# omp ignores PI_CODING_AGENT_DIR while a named profile is active.
omp_config() {
  (cd "$home" && OMP_PROFILE= PI_CODING_AGENT_DIR="$PWD" omp config "$@")
}

keys=$(jq -r 'keys_unsorted[]' "$base")
changed=0
for key in $keys; do
  current='null'
  # omp creates its database on the first call, so ask only when there is a config to read.
  if [ -f "$config" ]; then
    current=$(omp_config get "$key" --json | jq -c '.value')
  fi
  merged=$(jq -c --arg key "$key" --argjson current "$current" '.[$key] | if type == "object" then ($current // {}) + . else . end' "$base")
  [ "$merged" = "$current" ] && continue
  changed=1
  [ "$check" = "1" ] && continue
  if [ "${DRY_RUN:-0}" = "1" ]; then
    echo "Would update: config.yml $key"
    diff <(jq -S . <<<"$current") <(jq -S . <<<"$merged") || true
  else
    mkdir -p "$home"
    omp_config set "$key" "$(jq -r . <<<"$merged")" >/dev/null
    echo "Updated: config.yml $key"
  fi
done

if [ "$check" = "1" ]; then
  exit "$changed"
fi
if [ "$changed" = "0" ]; then
  echo "Unchanged: config.yml"
fi
