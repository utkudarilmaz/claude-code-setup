#!/bin/bash
# Tests for the Makefile targets and help

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FAILURES=0

check() {
  local description="$1"
  shift
  if "$@"; then
    echo "PASS: $description"
  else
    echo "FAIL: $description"
    FAILURES=$((FAILURES + 1))
  fi
}

MAKE_TARGETS=" $(grep -oE '^[a-z][a-z-]*:' "$REPO_ROOT/Makefile" | tr -d ':' | tr '\n' ' ') "

has_target() {
  case "$MAKE_TARGETS" in *" $1 "*) return 0 ;; *) return 1 ;; esac
}

no_target() {
  ! has_target "$1"
}

# --- both harnesses have the same commands, and the harness must be named ---
for command in update status diff backup; do
  check "make $command-claude exists" has_target "$command-claude"
  check "make $command-omp exists" has_target "$command-omp"
  check "make $command alone does not exist" no_target "$command"
done

# --- help lists every target and only targets that exist ---
ESC=$(printf '\033')
HELP_OUTPUT=$(make -C "$REPO_ROOT" --no-print-directory help 2>&1 | sed -e 's/\\033\[[0-9;]*m//g' -e "s/$ESC\[[0-9;]*m//g")
HELP_COMMANDS=$(echo "$HELP_OUTPUT" | sed -nE 's/^  ([a-z][a-z-]*) +[A-Z].*/\1/p')
HELP_EXAMPLES=$(echo "$HELP_OUTPUT" | sed -nE 's/^  make ([a-z][a-z-]*) .*/\1/p' | sort -u)

check "help lists commands" test -n "$HELP_COMMANDS"
for target in $HELP_COMMANDS $HELP_EXAMPLES; do
  check "help names make $target, which exists" has_target "$target"
done
for target in $MAKE_TARGETS; do
  [ "$target" = "help" ] && continue
  check "help lists make $target" \
    bash -c 'echo "$1" | grep -qx "$0"' "$target" "$HELP_COMMANDS"
done

echo ""
if [ "$FAILURES" -gt 0 ]; then
  echo "$FAILURES test(s) failed"
  exit 1
fi
echo "All tests passed"
