#!/bin/bash
# Tests for plugins/core/hooks/omp/worktree-status.ts
# Node 22.18 and newer run TypeScript files directly.

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

if ! node -e 'const [a, b] = process.versions.node.split(".").map(Number); process.exit(a > 22 || (a === 22 && b >= 18) ? 0 : 1)' 2>/dev/null; then
  echo "SKIP: Node 22.18 or newer is not installed, so the omp worktree tests did not run"
  exit 0
fi

# The space in the path catches a command or a git call that does not handle it.
MAIN="$TMP/my repo"
git init -q "$MAIN"
git -C "$MAIN" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false commit -q --allow-empty -m init
mkdir "$MAIN/src"
touch "$MAIN/a.ts" "$TMP/outside.txt"
for name in one two; do
  git -C "$MAIN" worktree add -q ".worktrees/$name" -b "feat/$name"
  mkdir "$MAIN/.worktrees/$name/src"
  touch "$MAIN/.worktrees/$name/src/a.ts"
done

cat > "$TMP/run.mjs" <<'JS'
import { execFileSync } from "node:child_process";
import { pathToFileURL } from "node:url";

const [hooks, main, tmp] = process.argv.slice(2);
const { default: register } = await import(pathToFileURL(`${hooks}/worktree-status.ts`).href);

function session(cwd, options = {}) {
  const handlers = {};
  register({ on: (event, handler) => (handlers[event] = handler) });
  const state = { status: undefined };
  const ctx = {
    cwd,
    hasUI: true,
    agent: { kind: "main" },
    ui: { theme: { symbols: { symbol: () => "W" } }, setStatus: (_key, text) => (state.status = text) },
    ...options,
  };
  state.run = (toolName, input, isError = false) => handlers.tool_result({ toolName, input, isError }, ctx);
  state.switch = () => handlers.session_switch({}, ctx);
  return state;
}

const bash = command => ["bash", { command }];
const write = path => ["write", { path }];
const one = write(".worktrees/one/src/a.ts");

const cases = [
  ["shows the worktree of an edited file", [one], "W one"],
  ["shows the worktree of an absolute path", [write(`${main}/.worktrees/two/src/a.ts`)], "W two"],
  ["shows the last worktree that was used", [one, write(".worktrees/two/src/a.ts")], "W two"],
  ["shows nothing for an edit in the main checkout", [write("a.ts")], undefined],
  ["clears after an edit in the main checkout", [one, write("a.ts")], undefined],
  ["ignores a failed edit", [[...one, true]], undefined],
  ["keeps the worktree after an edit outside the repo", [one, write(`${tmp}/outside.txt`)], "W one"],
  ["keeps the worktree after a write to an internal URL", [one, write("local://notes.md")], "W one"],
  ["keeps the worktree after a command that stays in place", [one, bash("ls")], "W one"],
  ["ignores reads", [["read", { path: ".worktrees/one/src/a.ts" }]], undefined],
  ["follows cd", [bash("cd .worktrees/one && make test")], "W one"],
  ["follows cd to a quoted path with a space", [bash(`cd "${main}/.worktrees/one" && ls`)], "W one"],
  ["follows cd in steps", [bash("cd .worktrees/one && cd src && ls")], "W one"],
  ["follows git -C", [bash("git -C .worktrees/two status")], "W two"],
  ["does not read grep -C as a directory", [one, bash("grep -C 3 foo a.ts")], "W one"],
  ["does not guess the value of a variable", [one, bash('cd "$DIR" && cd src')], "W one"],
  ["clears after cd to a main checkout folder", [one, bash("cd src && ls")], undefined],
  ["follows cd in one subshell after another", [bash("(cd .worktrees/one && ls); (cd .worktrees/two && ls)")], "W two"],
  ["leaves the folder of a subshell after it ends", [bash("(cd .worktrees/one && ls) && git -C src log")], undefined],
  ["ignores cd in a commit message", [bash('git commit -m "run \\"x\\", then cd .worktrees/two first"')], undefined],
  ["ignores cd in a search pattern", [bash("grep -rn 'then cd .worktrees/two && ls' src")], undefined],
  ["ignores cd in a comment", [bash("ls src # don't cd .worktrees/two now")], undefined],
  ["ignores cd in a heredoc", [bash("cat > n.md <<'EOF'\nIt's \"x: cd .worktrees/two && ls\nEOF")], undefined],
  ["follows cd on the line that starts a heredoc", [bash("cat > n.md <<EOF && cd .worktrees/one\ntext\nEOF")], "W one"],
  ["follows cd after a heredoc with an odd quote", [bash("cat > n.md <<EOF\nIt's\nEOF\ncd .worktrees/one && echo 'x'")], "W one"],
  ["follows cd after escaped quotes", [bash("echo it\\'s && cd .worktrees/one && echo it\\'s")], "W one"],
];

let failures = 0;
function check(name, actual, expected) {
  const ok = actual === expected;
  console.log(`${ok ? "PASS" : "FAIL"}: the worktree status ${name}${ok ? "" : ` (got ${actual})`}`);
  if (!ok) failures++;
}

for (const [name, calls, expected] of cases) {
  const state = session(main);
  for (const call of calls) await state.run(...call);
  check(name, state.status, expected);
}

const inside = session(`${main}/.worktrees/one`);
await inside.run(...write("src/a.ts"));
check("is empty when the session itself is in the worktree", inside.status, undefined);
await inside.run(...write("../two/src/a.ts"));
check("shows another worktree from inside one", inside.status, "W two");

const subagent = session(main, { agent: { kind: "sub" } });
await subagent.run(...one);
check("ignores subagents", subagent.status, undefined);

const noRepo = session(tmp);
await noRepo.run(...write("outside.txt"));
check("is empty outside a repo", noRepo.status, undefined);

const switched = session(main);
await switched.run(...one);
switched.switch();
check("clears when the session changes", switched.status, undefined);

const removed = session(main);
await removed.run(...one);
execFileSync("git", ["-C", main, "worktree", "remove", "--force", ".worktrees/one"]);
await removed.run(...bash("ls"));
check("clears after the worktree is removed", removed.status, undefined);

if (failures > 0) {
  console.log(`\n${failures} test(s) failed`);
  process.exit(1);
}
console.log("\nAll tests passed");
JS

node "$TMP/run.mjs" "$REPO_ROOT/plugins/core/hooks/omp" "$MAIN" "$TMP"
