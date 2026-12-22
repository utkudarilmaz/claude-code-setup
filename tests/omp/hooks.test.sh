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
import { rmSync } from "node:fs";
import { pathToFileURL } from "node:url";

const [plugin, clean, dirty] = process.argv.slice(2);
const { default: register } = await import(pathToFileURL(`${plugin}/hooks/omp/core-hooks.ts`).href);
const handlers = {};
register({ on: (event, handler) => (handlers[event] = handler) });

const cases = [
  ["blocks a write to .env", "write", { path: ".env" }, clean, "Protected file: .env"],
  ["allows a write to .env.example", "write", { path: ".env.example" }, clean],
  ["allows an edit to README.md", "edit", { path: "README.md" }, clean],
  ["allows a default mode edit of a normal file", "edit", { input: "@@:open a.ts\n@@:find\n.env\n@@:rep\nb" }, clean],
  ["blocks a default mode edit of .env", "edit", { input: "@@:open .env\n@@:find\na\n@@:rep\nb" }, clean, "Protected file: .env"],
  ["blocks an edit when a later file is protected", "edit", { input: "@@:open a.ts\n@@:find\na\n@@:rep\nb\n@@:open package-lock.json\n@@:find\na\n@@:rep\nb" }, clean, "Protected file: package-lock.json"],
  ["blocks a hashline move to .env", "edit", { path: "a.ts", input: "[a.ts#1A2B]\nMV .env" }, clean, "Protected file: .env"],
  ["blocks a patch that adds .env", "apply_patch", { input: "*** Begin Patch\n*** Add File: .env\n+a\n*** End Patch" }, clean, "Protected file: .env"],
  ["blocks a patch rename to .env", "edit", { path: "a.ts", edits: [{ rename: ".env" }] }, clean, "Protected file: .env"],
  ["blocks an ast_edit when any path is protected", "ast_edit", { ops: [], paths: ["a.ts", "secrets.ts"] }, clean, "Protected file: secrets.ts"],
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
rmSync(`${plugin}/hooks/shared`, { recursive: true });
for (const [toolName, input] of [["write", { path: "README.md" }], ["bash", { command: "ls" }]]) {
  const result = await handlers.tool_call({ toolName, input }, { cwd: clean });
  const ok = result?.block === true && result.reason.includes("could not run");
  console.log(`${ok ? "PASS" : "FAIL"}: the omp hook blocks ${toolName} when its rule script is missing`);
  if (!ok) failures++;
}

if (failures > 0) {
  console.log(`\n${failures} test(s) failed`);
  process.exit(1);
}
console.log("\nAll tests passed");
JS

node "$TMP/run.mjs" "$TMP/plugin root" "$TMP/clean" "$TMP/dirty"
