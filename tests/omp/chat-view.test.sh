#!/bin/bash
# Tests for plugins/core/hooks/omp/chat-view.ts
# Node 22.18 and newer run TypeScript files directly.

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

if ! node -e 'const [a, b] = process.versions.node.split(".").map(Number); process.exit(a > 22 || (a === 22 && b >= 18) ? 0 : 1)' 2>/dev/null; then
  echo "SKIP: Node 22.18 or newer is not installed, so the omp chat view tests did not run"
  exit 0
fi

cp "$REPO_ROOT/plugins/core/hooks/omp/chat-view.ts" "$TMP/"
STUB="$TMP/node_modules/@oh-my-pi/pi-tui"
mkdir -p "$STUB"
echo '{"name":"@oh-my-pi/pi-tui","type":"module","exports":{"./text/width":"./width.js"}}' > "$STUB/package.json"
cat > "$STUB/width.js" <<'JS'
export const visibleWidth = text => text.length;
export const truncate = (text, width) => (text.length > width ? `${text.slice(0, width - 1)}…` : text);
JS

cat > "$TMP/run.mjs" <<'JS'
import register from "./chat-view.ts";

let failures = 0;
function check(name, ok) {
  console.log(`${ok ? "PASS" : "FAIL"}: ${name}`);
  if (!ok) failures++;
}

const handlers = {};
let render;
register({ on: (event, handler) => (handlers[event] = handler), registerAssistantTextRenderer: fn => (render = fn) });

let widget;
const redrawn = [];
let branch = [];
const ctx = {
  hasUI: true,
  sessionManager: { getBranch: () => branch },
  ui: { setWidget: (_key, content) => (widget = content), rerenderMessage: id => redrawn.push(id) },
};
const theme = { fg: (_key, text) => text, bg: (_key, text) => text };
const row = (width = 60) => widget?.(undefined, theme).render(width)[0];
const start = message => handlers.message_start({ message }, ctx);
const user = (content, extra) => ({ role: "user", content, ...extra });
const reply = (timestamp, stopReason, content) => ({ role: "assistant", timestamp, stopReason, content });
const text = value => ({ type: "text", text: value });
const draw = (message, contentIndex = 0, streaming = false) =>
  render({ message, contentIndex, text: message.content[contentIndex].text, streaming });

start(user("first prompt"));
check("shows the prompt", row().trim() === "❯ first prompt");
check("fills the row", row().length === 60);
const colors = [];
widget(undefined, { fg: (key, text) => (colors.push(key), text), bg: (key, text) => (colors.push(key), text) }).render(60);
check("uses the prompt colors of the theme", colors.sort().join() === "userMessageBg,userMessageText");
start(user([text("two\nlines\x1b[31m"), { type: "image" }]));
check("puts the prompt on one line without control characters", row().trim() === "❯ two lines [31m");
start(user("x".repeat(200)));
check("cuts a long prompt", row().length === 60 && row().includes("…"));
start(user("kept"));
start(user("from omp", { synthetic: true }));
start(user("from an agent", { attribution: "agent" }));
start(reply(1, "stop", [text("a reply")]));
check("ignores messages the user did not write", row().trim() === "❯ kept");
start({ role: "custom", customType: "skill-prompt", details: { name: "auto" } });
check("ignores a skill that omp loads by itself", row().trim() === "❯ kept");
start({ role: "custom", customType: "skill-prompt", attribution: "user", details: { name: "docs", args: "all" } });
check("shows a skill command", row().trim() === "❯ /skill:docs all");

const answer = reply(10, "stop", [text("done"), text("more")]);
check("does not label a reply that has not ended", draw(answer) === undefined);
handlers.message_end({ message: answer }, ctx);
check("labels the final reply", draw(answer) === "# ◆ Final answer\n\ndone");
check("redraws the final reply", redrawn.join() === "10");
check("labels only the first text of a reply", draw(answer, 1) === undefined);
const thoughtful = reply(10, "stop", [{ type: "thinking", thinking: "hm" }, text("\n"), text("done")]);
check("labels the first text after thinking and blank text", draw(thoughtful, 2) === "# ◆ Final answer\n\ndone");
check("does not label while streaming", draw(answer, 0, true) === undefined);

handlers.message_end({ message: reply(20, "toolUse", [text("looking")]) }, ctx);
check("does not label text before a tool call", draw(reply(20, "stop", [text("looking")])) === undefined);

branch = [
  { type: "message", message: user("old prompt") },
  { type: "message", message: reply(30, "toolUse", [text("looking")]) },
  { type: "message", message: reply(40, "stop", [text("old answer")]) },
];
handlers.session_start({}, ctx);
check("shows the last prompt of a resumed session", row().trim() === "❯ old prompt");
check("labels the final reply of a resumed session", draw(reply(40, "stop", [text("old answer")])) !== undefined);
check("does not label other replies of a resumed session", draw(reply(30, "stop", [text("looking")])) === undefined);

const skill = { type: "custom_message", customType: "skill-prompt", attribution: "user", details: { name: "docs", args: "all" } };
branch = [{ type: "message", message: user("older prompt") }, skill];
handlers.session_start({}, ctx);
check("shows the last skill command of a resumed session", row().trim() === "❯ /skill:docs all");

for (const event of ["session_switch", "session_branch", "session_tree"]) {
  branch = [{ type: "message", message: user(event) }, { type: "message", message: reply(50, "stop", [text("answer")]) }];
  handlers[event]?.({}, ctx);
  check(`shows the last prompt after ${event}`, row()?.trim() === `❯ ${event}`);
  check(`labels the final reply after ${event}`, draw(reply(50, "stop", [text("answer")])) !== undefined);
  branch = [];
  handlers[event]?.({}, ctx);
  check(`removes the prompt when ${event} opens an empty session`, widget === undefined);
  check(`forgets the old final replies after ${event}`, draw(reply(50, "stop", [text("answer")])) === undefined);
}

ctx.hasUI = false;
start(user("no screen"));
check("draws nothing without a UI", widget === undefined);

if (failures > 0) {
  console.log(`\n${failures} test(s) failed`);
  process.exit(1);
}
console.log("\nAll tests passed");
JS

node "$TMP/run.mjs"
