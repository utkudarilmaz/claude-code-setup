# omp

How to install, configure and update this setup in omp. For Claude Code, see
[Claude Code](claude-code.md).

## Requirements

- **omp**
- **Bash** - for the hook scripts
- **jq** - to merge the settings on sync

## New Machine

```bash
omp plugin marketplace add utkudarilmaz/harness-setup
omp plugin install core@harness-setup

git clone https://github.com/utkudarilmaz/harness-setup
cd harness-setup
make update-omp
```

Restart omp to load the plugin and the settings. Add MCP servers by hand from
[MCP Servers](../reference/mcp-servers.md#omp). For shared memory between
sessions, set up the [bellek plugin](external-tools.md#bellek).

For another agent directory, such as a named profile, pass `TARGET_DIR`:

```bash
make update-omp TARGET_DIR=$HOME/.omp/profiles/work/agent
```

## What `make update-omp` Writes

| File in `~/.omp/agent` | Built from |
|------------------------|------------|
| `RULES.md` | `config/shared/conventions.md`, then `config/omp/conventions.append.md` |
| `config.yml` | Its own values, with the entries from `config/omp/config.json` on top |
| `themes/dark-cyberpunk-prompts.json` | The same file in `config/omp/themes/` |

`RULES.md` is replaced whole. Put your own rules in `AGENTS.md`, which the repo
never touches. The conventions are in `RULES.md` because omp gives subagents that
file, but not `AGENTS.md`.

In `config.yml`, only the entries that the repo names change, which includes your
dark theme and status bar items. Your default model, models for other agents, and
all other settings stay. An entry that the repo later drops stays too, so remove it
by hand. There is no overrides file: if you change an entry that the repo sets, the
next sync puts the repo value back.

Run `make diff-omp` first to see the changes, or `make backup-omp` to copy the
files first.

### Agent Models

omp ignores the `model` line of agents in Claude Code plugins. The repo sets the
same models in `config/omp/config.json` instead: the `opus` and `fable` roles
name the models, and each agent points at one of the roles.

## Chat View

The plugin and the synced settings make a long chat easier to scan:

| Part | How it looks | Comes from |
|------|--------------|------------|
| Your prompts | White text on a teal box | The `dark-cyberpunk-prompts` theme |
| Your last prompt | One line above the input, in the prompt colors | `chat-view.ts` in the plugin |
| The reply that ends a turn | A `◆ Final answer` heading | `chat-view.ts`, when `extensionRenderers.assistantText` is on |

The theme is a copy of the built-in `dark-cyberpunk` with other prompt colors and
one other [status bar](#status-bar) icon. With another theme, the last two parts
still work and use the colors of that theme. The heading is only drawn on screen.
It is not saved in the session or sent to the model.

`Alt+PageUp` and `Alt+PageDown` move between your prompts. They are part of omp.

## Status Bar

The `statusLine` entries in `config/omp/config.json` choose the items and their
order. omp uses them only when `statusLine.preset` is `custom`:

- **Left:** omp icon, hostname, model, mode, path, git, extension statuses, pull
  request, session ID, subagents, clock
- **Right:** session name, tokens per second, plan usage, cost, context used,
  active time

omp hides an item that has nothing to show. The badge for saved limit resets is
off, so run `/usage reset` to list them. On a subscription, the cost is an
estimate at API prices. The theme gives it a `$` in place of the omp
subscription icon.

### Worktree Name

The path and git items show the folder the session is in. When the agent works in
another worktree of the same repo, `worktree-status.ts` in the plugin adds the name
of that worktree after them. It follows files the agent edits, and `cd`, `git -C`
and `make -C` in its commands.

The name goes away when the agent works in the session folder again, or when the
worktree is removed. It does not follow subagents, `eval` code or paths in shell
variables, and a resumed session shows it only after the next edit or command.

The name is an extension status, so statuses of other extensions show in the same
place. `statusLine.showHookStatus` is off because omp would show them a second time
below the bar.

## Using the Skills

Type `/skill:<name>`, for example `/skill:docs all`. The modes are the same as
in [Skills Reference](../reference/skills.md).

## Updating

omp keeps a copy of the marketplace and a separate copy of the installed
plugin, so an update takes two commands:

```bash
omp plugin marketplace update
omp plugin upgrade core@harness-setup
```

Always name `core`. A plain `omp plugin upgrade` compares version numbers, and
`core` has none, so it is skipped. Restart omp afterwards.

For the settings and conventions, run `git pull` and `make update-omp`.

## Working on the Plugin

To try changes before they are on `main`, load the plugin from your checkout
for one session:

```bash
omp -e ./plugins/core
```

Use `-e`, not `--plugin-dir`, which does not load the hook, the chat view or the
worktree name. Run `make update-omp` first, for the reason in
[Differences From Claude Code](#differences-from-claude-code).

## Hooks

omp runs the same file and merge rules as Claude Code.
[Extension Model](../architecture/extension-model.md#current-hooks) lists what
each rule blocks and which tools it covers.

The merge rule does not cover shell commands started from `eval` code. The file
rule does not cover the optional `magic` edit mode.

The Claude Code notification sound is not used. omp has its own notifications,
set with `completion.notify`, `ask.notify` and `error.notify`.

## Differences From Claude Code

| | Claude Code | omp |
|---|---|---|
| Skill command | `/docs` | `/skill:docs` |
| Agent name | `core:docs` | `docs` |
| Plugin updates | By itself | Two commands |
| Hooks of other Claude Code plugins | Run | Do not run, because omp does not read `hooks.json` |

The plugin uses the Claude Code names and paths. The notes that
`make update-omp` adds to `RULES.md` tell omp how to read them, so run it on every
machine that uses the plugin.
