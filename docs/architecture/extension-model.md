# Extension Architecture

Agents, skills and hooks ship as the `core` plugin in `plugins/core/`. The
marketplace in `.claude-plugin/marketplace.json` lists it. Claude Code and omp
both install the plugin from there.

## Two-Tier Extension Model

```
┌─────────────────────────────────────────────────────┐
│                    User Input                       │
│              /docs all  or  /core:docs all          │
└─────────────────────┬───────────────────────────────┘
                      │
┌─────────────────────▼───────────────────────────────┐
│          Skills Layer (skills/*/SKILL.md)           │
│  • Parses command arguments                         │
│  • Determines invocation mode                       │
│  • Dispatches core:<agent> via the Task tool        │
└─────────────────────┬───────────────────────────────┘
                      │
┌─────────────────────▼───────────────────────────────┐
│             Agents Layer (agents/*.md)              │
│  • Contains domain expertise                        │
│  • Defines workflows and rules                      │
│  • Executes actual work                             │
└─────────────────────────────────────────────────────┘
```

**Skills** provide the `/command` interface and dispatch logic. SKILL.md stays
a lean dispatch layer. Detailed mode content (checklists, patterns, execution
flows) lives in the skill's `references/` folder.
**Agents** contain the specialized knowledge and execution workflows.

## Names

| Kind | Loads as | Example |
|------|----------|---------|
| Agent | `core:<name>` | `subagent_type="core:docs"` |
| Skill | `/<name>`, or `/core:<name>` | `/docs`, `/core:docs` |

In omp an agent is `<name>` and a skill is `/skill:<name>`. The plugin always uses
the Claude Code names, and `config/omp/conventions.append.md` tells omp how to
read them.

The bare skill name works unless another command has the same name.
`/core:<name>` always works. A skill must never take the name of a built-in
command. That is why the security skill is `/security-audit`, not
`/security-review`. `tests/shared/plugin-manifest.test.sh` keeps the list of built-in
names.

One skill calls another with the Skill tool and the `core:` name, as
`/release-tag` does with `core:changelog`.

## Path Resolution

Plugin files are installed into a cache folder, so no path may point at
`~/.claude` or `~/.omp`. Start every path with `${CLAUDE_PLUGIN_ROOT}`, which is
`plugins/core/` as installed. For example:

```
Consult ${CLAUDE_PLUGIN_ROOT}/skills/docs/references/comprehensive-mode.md
```

Claude Code replaces it when it loads a skill or an agent, so the prompt a skill
passes to an agent already holds the full path. omp does the same for agents and
for `/skill:<name>`, but not when the model opens a skill by itself. For that
case, `config/omp/conventions.append.md` tells omp what the path means.

Do not use `${CLAUDE_SKILL_DIR}`. omp never replaces it.

## Hook System

Each harness has its own hook folder, and its manifest points only at that
folder:

| Folder | Holds | Loaded through |
|--------|-------|----------------|
| `hooks/shared/` | Scripts with the rules both harnesses enforce | The two folders below |
| `hooks/claude/` | `hooks.json` and scripts only Claude Code needs | `hooks` in `.claude-plugin/plugin.json` |
| `hooks/omp/` | `core-hooks.ts` with the rules, `chat-view.ts` with the [chat view](../guides/omp.md#chat-view), and `worktree-status.ts` with the [worktree name](../guides/omp.md#worktree-name) | `omp.extensions` in `package.json` |

An install copies all three folders, but a harness never loads the other one's
files. Keep hooks out of `hooks/hooks.json`, `hooks/pre/` and `hooks/post/`,
because a harness loads those by default.

Claude Code hooks are wired in `plugins/core/hooks/claude/hooks.json`:

```json
{
  "hooks": {
    "PreToolUse": [{
      "matcher": "Edit|Write",
      "hooks": [{"type": "command", "command": "\"${CLAUDE_PLUGIN_ROOT}/hooks/shared/sensitive-file-protection.sh\""}]
    }]
  }
}
```

Quote the command, because the plugin path can hold spaces. PreToolUse hooks
get the tool call as JSON on stdin and exit with code 2 to block it. Scripts
must be executable and run on macOS and Linux.

The omp hook sends the shared scripts the same JSON fields. It blocks the call on
exit code 2, and also when a script cannot run, exits with any other error code,
or takes longer than 10 seconds. In Claude Code only exit code 2 blocks.

### Current Hooks

| Hook | Claude Code event and matcher | omp tools | Purpose |
|------|-------------------------------|-----------|---------|
| `sensitive-file-protection` | PreToolUse, `Edit\|Write` | `edit`, `write`, `ast_edit`, `apply_patch` | Blocks writes to protected files (.env, credentials, secrets, lock files; .env.example is allowed) |
| `dirty-merge-protection` | PreToolUse, `Bash` | `bash` | Blocks `git merge` and `gh pr merge` while the repo has uncommitted changes (merge `--abort`, `--continue`, and `--quit` are allowed) |
| `notification` | Notification, any | None, omp has its own notifications | Plays a sound when Claude Code sends a notification |

The notification hook tries each player in turn and stays silent when none
works:

- macOS: `afplay /System/Library/Sounds/Glass.aiff`
- Linux (PulseAudio): `paplay /usr/share/sounds/freedesktop/stereo/complete.oga`
- Linux (ALSA): `aplay /usr/share/sounds/alsa/Front_Center.wav`

[Claude Code](../guides/claude-code.md#current-hooks) has the details of
each hook.

## Directory Structure

```
.claude-plugin/
└── marketplace.json            # Marketplace "harness-setup", lists core
plugins/core/
├── .claude-plugin/plugin.json  # Plugin manifest, no version
├── package.json                # Points omp at its extensions, no version
├── agents/<name>.md            # 13 agents
├── skills/<name>/              # 13 skills
│   ├── SKILL.md
│   └── references/             # Mode checklists and patterns (not in changelog or release-tag)
├── hooks/
│   ├── shared/                 # Protection scripts for both harnesses
│   ├── claude/                 # hooks.json and notification.sh
│   └── omp/                    # core-hooks.ts, chat-view.ts and worktree-status.ts
└── README.md
config/
├── shared/conventions.md       # Global conventions for both harnesses
├── claude/settings.json        # Base settings, synced by make update-claude
└── omp/                        # Settings, theme and omp notes, synced by make update-omp
```

A plugin cannot ship settings or global conventions, so those live in
`config/`. The status line in `config/claude/settings.json` is described in
[Claude Code](../guides/claude-code.md#statusline-configuration).

## Flow Example

1. User invokes `/docs all`
2. The skill (`skills/docs/SKILL.md`) parses the arguments and picks comprehensive mode
3. The skill dispatches `core:docs` via the Task tool. The prompt points at
   `${CLAUDE_PLUGIN_ROOT}/skills/docs/references/comprehensive-mode.md`,
   already resolved to the full path
4. The agent (`agents/docs.md`) reads that checklist, creates a TodoWrite plan, and runs the documentation tasks
5. The agent completes the work and returns a summary
