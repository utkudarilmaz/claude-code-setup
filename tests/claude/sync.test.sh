#!/bin/bash
# Tests for the Claude Code targets in the Makefile

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FAILURES=0
TMP_TARGET=$(mktemp -d)
TMP_BACKUPS=$(mktemp -d)
TMP_TARGET_SETTINGS=$(mktemp -d)
TMP_TARGET_CLAUDE_MD=$(mktemp -d)
trap 'rm -rf "$TMP_TARGET" "$TMP_BACKUPS" "$TMP_TARGET_SETTINGS" "$TMP_TARGET_CLAUDE_MD"' EXIT

run_make() {
  make -C "$REPO_ROOT" --no-print-directory CLAUDE_BACKUP_DIR="$TMP_BACKUPS" "$@" >/dev/null 2>&1
}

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

# --- update-claude writes settings.json and CLAUDE.md and nothing else ---
run_make update-claude CLAUDE_DIR="$TMP_TARGET"

check "update-claude copies settings.json" test -f "$TMP_TARGET/settings.json"
check "update-claude copies CLAUDE.md" test -f "$TMP_TARGET/CLAUDE.md"
check "update-claude writes nothing else" \
  test "$(ls -A "$TMP_TARGET" | LC_ALL=C sort | tr '\n' ' ')" = ".settings.managed.json CLAUDE.md settings.json "

jq '. + {localOnlyKey: true} | .effortLevel = "low"' "$TMP_TARGET/settings.json" > "$TMP_TARGET/settings.json.tmp"
mv "$TMP_TARGET/settings.json.tmp" "$TMP_TARGET/settings.json"
run_make update-claude CLAUDE_DIR="$TMP_TARGET"

check "update-claude keeps machine-local keys" \
  test "$(jq -r '.localOnlyKey' "$TMP_TARGET/settings.json")" = "true"
check "update-claude applies repo values over local drift" \
  test "$(jq -r '.effortLevel' "$TMP_TARGET/settings.json")" = "$(jq -r '.effortLevel' "$REPO_ROOT/config/claude/settings.json")"

TMP_HOME=$(mktemp -d)
HOME="$TMP_HOME" run_make update-claude
check "update-claude with the default home writes ~/.claude" test -f "$TMP_HOME/.claude/settings.json"
check "update-claude with the default home leaves ~/.claude.json alone" test ! -e "$TMP_HOME/.claude.json"
rm -rf "$TMP_HOME"

# --- the base settings install the plugin and stay portable across homes ---
check "base settings enable the core plugin" \
  test "$(jq -r '.enabledPlugins["core@harness-setup"]' "$REPO_ROOT/config/claude/settings.json")" = "true"
check "base settings declare the repo marketplace with auto update" \
  test "$(jq -c '.extraKnownMarketplaces["harness-setup"] | [.source.repo, .autoUpdate]' "$REPO_ROOT/config/claude/settings.json")" = '["utkudarilmaz/harness-setup",true]'
check "base settings wire no hooks, the plugin does" \
  test "$(jq 'has("hooks")' "$REPO_ROOT/config/claude/settings.json")" = "false"
check "base settings have no hardcoded ~/.claude path" \
  bash -c '! grep -q "~/\.claude" "$0/config/claude/settings.json"' "$REPO_ROOT"

# --- update-claude merges settings.json ---
run_make update-claude CLAUDE_DIR="$TMP_TARGET_SETTINGS"

check "update-claude copies settings.json" \
  test "$(jq -S . "$REPO_ROOT/config/claude/settings.json")" = "$(jq -S . "$TMP_TARGET_SETTINGS/settings.json")"

jq '. + {localOnlyKey: true}' "$TMP_TARGET_SETTINGS/settings.json" > "$TMP_TARGET_SETTINGS/settings.json.tmp"
mv "$TMP_TARGET_SETTINGS/settings.json.tmp" "$TMP_TARGET_SETTINGS/settings.json"
run_make update-claude CLAUDE_DIR="$TMP_TARGET_SETTINGS"

check "update-claude keeps machine-local keys" \
  test "$(jq -r '.localOnlyKey' "$TMP_TARGET_SETTINGS/settings.json")" = "true"

STATUS_OUTPUT=$(make -C "$REPO_ROOT" --no-print-directory status-claude CLAUDE_DIR="$TMP_TARGET_SETTINGS" 2>&1)
export STATUS_OUTPUT
check "status-claude calls settings.json synced when only local keys differ" \
  bash -c 'echo "$STATUS_OUTPUT" | grep "settings.json" | grep -q "synced"'

jq '.modelSettings["stale-model"] = {effortLevel: "low"}' "$TMP_TARGET_SETTINGS/settings.json" > "$TMP_TARGET_SETTINGS/settings.json.tmp"
mv "$TMP_TARGET_SETTINGS/settings.json.tmp" "$TMP_TARGET_SETTINGS/settings.json"
run_make update-claude CLAUDE_DIR="$TMP_TARGET_SETTINGS" PRUNE=modelSettings
check "update-claude PRUNE clears a stale leaf" \
  test "$(jq -r '.modelSettings | has("stale-model")' "$TMP_TARGET_SETTINGS/settings.json")" = "false"
check "update-claude PRUNE=env fails" bash -c '! make -C "$0" --no-print-directory update-claude CLAUDE_DIR="$1" PRUNE=env >/dev/null 2>&1' "$REPO_ROOT" "$TMP_TARGET_SETTINGS"

# --- diff, status and DRY_RUN show a drifted settings.json without writing, from any directory ---
TMP_TARGET_DIFF=$(mktemp -d)
printf '{"effortLevel":"local-drift","env":{"MY_TOKEN":"diff-secret"}}\n' > "$TMP_TARGET_DIFF/settings.json"
cp "$TMP_TARGET_DIFF/settings.json" "$TMP_TARGET_DIFF.before"
REPO_EFFORT=$(jq -r '.effortLevel' "$REPO_ROOT/config/claude/settings.json")

DIFF_OUTPUT=$(cd "$TMP_TARGET_DIFF" && make -C "$REPO_ROOT" --no-print-directory diff-claude CLAUDE_DIR="$TMP_TARGET_DIFF" 2>&1)
export DIFF_OUTPUT REPO_EFFORT
check "diff-claude run from another directory says settings.json would update" \
  bash -c 'echo "$DIFF_OUTPUT" | grep -q "^Would update: settings.json"'
check "diff-claude shows the repo value that would win" \
  bash -c 'echo "$DIFF_OUTPUT" | grep -q "^+ *\"effortLevel\": \"$REPO_EFFORT\""'
check "diff-claude does not print env values" bash -c '! echo "$DIFF_OUTPUT" | grep -q "diff-secret"'
check "diff-claude leaves settings.json alone" cmp -s "$TMP_TARGET_DIFF.before" "$TMP_TARGET_DIFF/settings.json"
check "diff-claude writes no snapshot" test ! -e "$TMP_TARGET_DIFF/.settings.managed.json"

STATUS_OUTPUT=$(make -C "$REPO_ROOT" --no-print-directory status-claude CLAUDE_DIR="$TMP_TARGET_DIFF" 2>&1)
check "status-claude calls a drifted settings.json differs" \
  bash -c 'echo "$STATUS_OUTPUT" | grep "settings.json" | grep -q "differs"'

run_make update-claude CLAUDE_DIR="$TMP_TARGET_DIFF" DRY_RUN=1
check "update-claude DRY_RUN=1 writes nothing" cmp -s "$TMP_TARGET_DIFF.before" "$TMP_TARGET_DIFF/settings.json"

(cd "$TMP_TARGET_DIFF" && run_make update-claude CLAUDE_DIR="$TMP_TARGET_DIFF")
check "update-claude run from another directory applies the repo value" \
  test "$(jq -r '.effortLevel' "$TMP_TARGET_DIFF/settings.json")" = "$REPO_EFFORT"
rm -rf "$TMP_TARGET_DIFF" "$TMP_TARGET_DIFF.before"

# --- update-claude keeps CLAUDE.md equal to the shared conventions ---
run_make update-claude CLAUDE_DIR="$TMP_TARGET_CLAUDE_MD"
check "update-claude copies the shared conventions" \
  cmp -s "$REPO_ROOT/config/shared/conventions.md" "$TMP_TARGET_CLAUDE_MD/CLAUDE.md"

echo "local edit" > "$TMP_TARGET_CLAUDE_MD/CLAUDE.md"
run_make update-claude CLAUDE_DIR="$TMP_TARGET_CLAUDE_MD" DRY_RUN=1
check "update-claude DRY_RUN=1 leaves CLAUDE.md alone" \
  test "$(cat "$TMP_TARGET_CLAUDE_MD/CLAUDE.md")" = "local edit"

run_make update-claude CLAUDE_DIR="$TMP_TARGET_CLAUDE_MD"
check "update-claude refreshes a locally changed CLAUDE.md" \
  cmp -s "$REPO_ROOT/config/shared/conventions.md" "$TMP_TARGET_CLAUDE_MD/CLAUDE.md"

# --- backup copies the real files behind a symlinked home ---
REAL_HOME=$(mktemp -d)
LINK_PARENT=$(mktemp -d)
touch "$REAL_HOME/settings.json"
ln -s "$REAL_HOME" "$LINK_PARENT/home"
LINK_BACKUPS=$(mktemp -d)
make -C "$REPO_ROOT" --no-print-directory backup-claude CLAUDE_DIR="$LINK_PARENT/home" CLAUDE_BACKUP_DIR="$LINK_BACKUPS" >/dev/null 2>&1
LINK_BACKUP=$(ls -d "$LINK_BACKUPS"/claude_* 2>/dev/null | head -1)
check "backup-claude of a symlinked home is a real copy" \
  bash -c '[ -n "$0" ] && [ ! -L "$0" ] && [ -f "$0/settings.json" ]' "$LINK_BACKUP"
rm -rf "$REAL_HOME" "$LINK_PARENT" "$LINK_BACKUPS"

# --- the claudish server URL and API key stay machine-local ---
TMP_CLAUDISH="$TMP_TARGET_SETTINGS/claudish-test"
mkdir -p "$TMP_CLAUDISH"
printf '{"env":{"CLAUDISH_OPENAI_URL":"http://other-host:11435/v1","CLAUDISH_OPENAI_KEY":"local-key"}}\n' > "$TMP_CLAUDISH/settings.json"
run_make update-claude CLAUDE_DIR="$TMP_CLAUDISH"
check "repo settings.json holds no claudish server URL or API key" \
  test "$(jq -r '.env | has("CLAUDISH_OPENAI_URL") or has("CLAUDISH_OPENAI_KEY")' "$REPO_ROOT/config/claude/settings.json")" = "false"
check "update-claude keeps a local claudish server URL" \
  test "$(jq -r '.env.CLAUDISH_OPENAI_URL' "$TMP_CLAUDISH/settings.json")" = "http://other-host:11435/v1"
check "update-claude keeps a local claudish API key" \
  test "$(jq -r '.env.CLAUDISH_OPENAI_KEY' "$TMP_CLAUDISH/settings.json")" = "local-key"

# --- a CLAUDE_DIR with a space that does not exist yet ---
TMP_SPACE_PARENT=$(mktemp -d)
SPACE_HOME="$TMP_SPACE_PARENT/new home"
run_make update-claude CLAUDE_DIR="$SPACE_HOME"
check "update-claude creates a home whose path has a space" test -f "$SPACE_HOME/settings.json"
check "update-claude copies CLAUDE.md into a home whose path has a space" test -f "$SPACE_HOME/CLAUDE.md"
check "update-claude leaves no stray directory in the repo" test ! -e "$REPO_ROOT/home"
SPACE_STATUS=$(make -C "$REPO_ROOT" --no-print-directory status-claude CLAUDE_DIR="$SPACE_HOME" 2>&1)
check "status-claude works for a home whose path has a space" \
  bash -c '! echo "$0" | grep -q "too many arguments" && echo "$0" | grep "CLAUDE.md" | grep -q synced' "$SPACE_STATUS"
rm -rf "$TMP_SPACE_PARENT"

# --- status and diff on an empty or missing home only report ---
EMPTY_HOME=$(mktemp -d)
MISSING_HOME="$EMPTY_HOME/missing"
for home in "$EMPTY_HOME" "$MISSING_HOME"; do
  label=$([ "$home" = "$EMPTY_HOME" ] && echo "an empty home" || echo "a missing home")

  HOME_STATUS=$(make -C "$REPO_ROOT" --no-print-directory status-claude CLAUDE_DIR="$home" 2>&1)
  check "status-claude on $label exits 0" test $? -eq 0
  check "status-claude on $label calls settings.json missing" \
    bash -c 'echo "$0" | grep "settings.json" | grep -q "missing"' "$HOME_STATUS"
  check "status-claude on $label calls CLAUDE.md missing" \
    bash -c 'echo "$0" | grep "CLAUDE.md" | grep -q "missing"' "$HOME_STATUS"

  HOME_DIFF=$(make -C "$REPO_ROOT" --no-print-directory diff-claude CLAUDE_DIR="$home" 2>&1)
  check "diff-claude on $label exits 0" test $? -eq 0
  check "diff-claude on $label shows the base settings it would add" \
    bash -c 'echo "$0" | grep -q "^+ *\"enabledPlugins\""' "$HOME_DIFF"
  check "diff-claude on $label says CLAUDE.md would be added" \
    bash -c 'echo "$0" | grep "CLAUDE.md" | grep -q "Would add"' "$HOME_DIFF"
done
check "status-claude and diff write nothing and do not create a missing home" test -z "$(ls -A "$EMPTY_HOME")"
rm -rf "$EMPTY_HOME"

echo ""
if [ "$FAILURES" -gt 0 ]; then
  echo "$FAILURES test(s) failed"
  exit 1
fi
echo "All tests passed"
