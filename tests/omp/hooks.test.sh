#!/bin/bash
# Tests for plugins/core/hooks/omp/core-hooks.ts
# Node 22.18 and newer run TypeScript files directly.

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

if ! node -e 'const [a, b] = process.versions.node.split(".").map(Number); process.exit(a > 22 || (a === 22 && b >= 18) ? 0 : 1)' 2>/dev/null; then
  echo "SKIP: Node 22.18 or newer is not installed, so the omp hook tests did not run"
  exit 0
fi

git init -q "$TMP/clean"
git init -q "$TMP/dirty"
touch "$TMP/dirty/new.txt"

# The space in the path catches a hook that does not handle it.
mkdir "$TMP/plugin root"
cp -R "$REPO_ROOT/plugins/core/." "$TMP/plugin root/"

cat > "$TMP/run.mjs" <<'JS'
import { pathToFileURL } from "node:url";

const [plugin, clean, dirty] = process.argv.slice(2);
const { default: register } = await import(pathToFileURL(`${plugin}/hooks/omp/core-hooks.ts`).href);
const handlers = {};
register({ on: (event, handler) => (handlers[event] = handler) });

const cases = [
  ["blocks a write to .env", "write", { path: ".env" }, clean, "Protected file: .env"],
  ["allows a write to .env.example", "write", { path: ".env.example" }, clean],
  ["allows an edit to README.md", "edit", { path: "README.md" }, clean],
  ["blocks an edit when any path is protected", "edit", { paths: ["a.ts", "package-lock.json"] }, clean, "Protected file: package-lock.json"],
  ["blocks git merge in a dirty repo", "bash", { command: "git merge dev" }, dirty, "Uncommitted changes"],
  ["allows git merge in a clean repo", "bash", { command: "git merge dev" }, clean],
  ["allows other commands in a dirty repo", "bash", { command: "git status" }, dirty],
  ["ignores other tools", "read", { path: ".env" }, clean],
];

let failures = 0;
for (const [name, toolName, input, cwd, reason] of cases) {
  const result = await handlers.tool_call({ toolName, input }, { cwd });
  const ok = reason ? result?.block === true && result.reason.includes(reason) : result === undefined;
  console.log(`${ok ? "PASS" : "FAIL"}: the omp hook ${name}`);
  if (!ok) failures++;
}
if (failures > 0) {
  console.log(`\n${failures} test(s) failed`);
  process.exit(1);
}
console.log("\nAll tests passed");
JS

node "$TMP/run.mjs" "$TMP/plugin root" "$TMP/clean" "$TMP/dirty"
