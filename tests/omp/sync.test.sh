#!/bin/bash
# Tests for the omp targets in the Makefile
# A stub stands in for omp. It keeps config.yml as JSON, which is valid YAML.

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CONFIG="$REPO_ROOT/config/omp/config.json"
SETTINGS=$(jq length "$CONFIG")
FAILURES=0
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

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

mkdir "$TMP/stubs"
cat > "$TMP/stubs/omp" <<'STUB'
#!/bin/bash
[ -z "$OMP_PROFILE" ] || exit 1
file="$PI_CODING_AGENT_DIR/config.yml"
touch "$PI_CODING_AGENT_DIR/agent.db"
case "$1 $2" in
  "config get") jq --arg k "$3" '{key: $k, value: getpath($k / ".")}' "$file" ;;
  "config set")
    [ -f "$file" ] || echo '{}' > "$file"
    jq --arg k "$3" --arg v "$4" 'setpath($k / "."; try ($v | fromjson) catch $v)' "$file" > "$file.tmp" && mv "$file.tmp" "$file"
    ;;
  *) exit 1 ;;
esac
STUB
chmod +x "$TMP/stubs/omp"

run_make() {
  PATH="$TMP/stubs:$PATH" make -C "$REPO_ROOT" --no-print-directory BACKUP_DIR="$TMP/backups" "$@" 2>&1
}

value() {
  jq -r "$1" "$HOME_DIR/config.yml"
}

# --- the repo config matches the plugin ---
check "every agent has a model, and every model names an agent" \
  test "$(jq -r '.["task.agentModelOverrides"] | keys[]' "$CONFIG" | LC_ALL=C sort)" = \
  "$(for f in "$REPO_ROOT"/plugins/core/agents/*.md; do basename "$f" .md; done | LC_ALL=C sort)"
check "every role an agent uses is defined" \
  test "$(jq '(.modelRoles | keys) as $roles | [.["task.agentModelOverrides"][] | ltrimstr("@")] - $roles == []' "$CONFIG")" = "true"
check "the repo does not set the default model" test "$(jq '.modelRoles | has("default")' "$CONFIG")" = "false"
check "every theme color is a hex value, a number, empty or a defined variable" \
  test "$(jq -c '(.vars | keys) as $vars | [.colors, .export, .terminal | .. | strings | select(. != "" and (test("^#[0-9a-fA-F]{6}$") | not))] - $vars' "$REPO_ROOT/config/omp/themes/dark-cyberpunk-prompts.json")" = "[]"

# --- a missing home, in a path with a space ---
HOME_DIR="$TMP/new home/agent"
OUTPUT=$(run_make status-omp TARGET_DIR="$HOME_DIR")
check "status-omp on a missing home exits 0" test $? -eq 0
check "status-omp calls every file missing" test "$(echo "$OUTPUT" | grep -c '(missing)')" = "3"
run_make diff-omp TARGET_DIR="$HOME_DIR" >/dev/null
run_make update-omp TARGET_DIR="$HOME_DIR" DRY_RUN=1 >/dev/null
run_make backup-omp TARGET_DIR="$HOME_DIR" >/dev/null
check "status, diff, backup and DRY_RUN=1 do not create a missing home" test ! -e "$TMP/new home"

run_make update-omp TARGET_DIR="$HOME_DIR" >/dev/null
check "update-omp sets the model roles" test "$(value .modelRoles.opus)" = "$(jq -r .modelRoles.opus "$CONFIG")"
check "update-omp sets the theme" test "$(value .theme.dark)" = "$(jq -r '.["theme.dark"]' "$CONFIG")"
check "update-omp turns on reply renderers" test "$(value .extensionRenderers.assistantText)" = "true"
check "update-omp sets the preset that omp needs to use the status bar items" test "$(value .statusLine.preset)" = "custom"
check "update-omp sets the status bar items in order" \
  test "$(value '.statusLine.rightSegments | join(" ")')" = "$(jq -r '.["statusLine.rightSegments"] | join(" ")' "$CONFIG")"
check "update-omp installs the theme it selects" \
  test "$(jq -r .name "$HOME_DIR/themes/$(value .theme.dark).json")" = "$(value .theme.dark)"
check "update-omp writes the conventions and the omp notes" \
  bash -c 'cat "$0/shared/conventions.md" "$0/omp/conventions.append.md" | cmp -s - "$1/RULES.md"' "$REPO_ROOT/config" "$HOME_DIR"

# --- an existing home keeps its own values ---
HOME_DIR="$TMP/home"
mkdir "$HOME_DIR"
echo '{"symbolPreset":"nerd","theme":{"dark":"mine","light":"light"},"extensionRenderers":{"assistantText":false},"modelRoles":{"default":"x/y","opus":"old/model"},"task":{"agentModelOverrides":{"mine":"@smol","docs":"@smol"}}}' > "$HOME_DIR/config.yml"
echo "local edit" > "$HOME_DIR/RULES.md"
mkdir "$HOME_DIR/themes"
echo '{}' > "$HOME_DIR/themes/dark-cyberpunk-prompts.json"
cp -R "$HOME_DIR" "$TMP/before"

OUTPUT=$(run_make update-omp TARGET_DIR="$HOME_DIR" DRY_RUN=1)
check "DRY_RUN=1 names every setting" test "$(echo "$OUTPUT" | grep -c '^Would update: config.yml')" = "$SETTINGS"
check "DRY_RUN=1 leaves config.yml alone" cmp -s "$TMP/before/config.yml" "$HOME_DIR/config.yml"
check "DRY_RUN=1 leaves RULES.md alone" cmp -s "$TMP/before/RULES.md" "$HOME_DIR/RULES.md"
OUTPUT=$(run_make diff-omp TARGET_DIR="$HOME_DIR")
check "diff-omp names every setting and file" test "$(echo "$OUTPUT" | grep -c '^Would update: ')" = "$((SETTINGS + 2))"
check "diff-omp changes nothing" diff -r -x agent.db "$TMP/before" "$HOME_DIR"
check "status-omp calls every file different" \
  test "$(run_make status-omp TARGET_DIR="$HOME_DIR" | grep -c '(differs)')" = "3"

run_make backup-omp TARGET_DIR="$HOME_DIR" >/dev/null
check "backup-omp copies the synced files" \
  test "$(cd "$TMP"/backups/omp_* && find . -type f | LC_ALL=C sort | tr '\n' ' ')" = "./RULES.md ./config.yml ./themes/dark-cyberpunk-prompts.json "

mkdir -p "$TMP/theme only/themes"
echo '{}' > "$TMP/theme only/themes/dark-cyberpunk-prompts.json"
run_make backup-omp TARGET_DIR="$TMP/theme only" BACKUP_DIR="$TMP/theme backups" >/dev/null
check "backup-omp copies a home that has only the theme" \
  test "$(cd "$TMP/theme backups"/omp_* && find . -type f)" = "./themes/dark-cyberpunk-prompts.json"

OMP_PROFILE=work run_make update-omp TARGET_DIR="$HOME_DIR" >/dev/null
check "update-omp writes to TARGET_DIR while a profile is active" \
  test "$(value .modelRoles.opus)" = "$(jq -r .modelRoles.opus "$CONFIG")"
check "update-omp keeps the default model" test "$(value .modelRoles.default)" = "x/y"
check "update-omp keeps a model for a local agent" test "$(value .task.agentModelOverrides.mine)" = "@smol"
check "update-omp keeps other settings" test "$(value .symbolPreset)" = "nerd"
check "update-omp keeps the light theme" test "$(value .theme.light)" = "light"
check "update-omp replaces false with true" test "$(value .extensionRenderers.assistantText)" = "true"
check "update-omp applies the repo model over local drift" test "$(value .task.agentModelOverrides.docs)" = "@opus"
check "status-omp calls every file synced afterwards" \
  test "$(run_make status-omp TARGET_DIR="$HOME_DIR" | grep -c '(synced)')" = "3"
check "a second update-omp changes nothing" \
  test "$(run_make update-omp TARGET_DIR="$HOME_DIR" | grep -c '^Unchanged')" = "3"

HOME="$TMP/user" run_make update-omp >/dev/null
check "update-omp with the default home writes ~/.omp/agent" test -f "$TMP/user/.omp/agent/RULES.md"

# --- a broken repo config is an error, not "nothing to change" ---
echo '{' > "$TMP/broken.json"
for base in "$TMP/broken.json" "$TMP/missing.json"; do
  check "a $(basename "$base" .json) base config fails" \
    bash -c '! PATH="$0:$PATH" bash "$1" --check "$2" "$3" 2>/dev/null' "$TMP/stubs" "$REPO_ROOT/scripts/omp/apply-config.sh" "$base" "$HOME_DIR"
done

# --- omp is required ---
mkdir "$TMP/bin"
ln -s "$(command -v jq)" "$TMP/bin/jq"
OUTPUT=$(PATH="$TMP/bin:/usr/bin:/bin" bash "$REPO_ROOT/scripts/omp/apply-config.sh" "$CONFIG" "$TMP/none" 2>&1)
check "without omp the script fails and says why" \
  bash -c '[ "$0" -ne 0 ] && echo "$1" | grep -q "omp is required"' "$?" "$OUTPUT"

echo ""
if [ "$FAILURES" -gt 0 ]; then
  echo "$FAILURES test(s) failed"
  exit 1
fi
echo "All tests passed"
