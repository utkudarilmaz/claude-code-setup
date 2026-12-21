# omp

How to install, configure and update this setup in omp. For Claude Code, see
[Claude Code](claude-code.md).

## Requirements

- **omp**
- **Bash** - for the hook scripts
- **jq** - to merge the agent models on sync

## New Machine

```bash
omp plugin marketplace add utkudarilmaz/harness-setup
omp plugin install core@harness-setup

git clone https://github.com/utkudarilmaz/harness-setup
cd harness-setup
make update-omp
```

Restart omp to load the plugin and the settings. Add MCP servers by hand from
[MCP Servers](../reference/mcp-servers.md#omp).

For another agent directory, such as a named profile, pass `OMP_DIR`:

```bash
make update-omp OMP_DIR=$HOME/.omp/profiles/work/agent
```

## What `make update-omp` Writes

| File in `~/.omp/agent` | Built from |
|------------------------|------------|
| `AGENTS.md` | `config/shared/conventions.md`, then `config/omp/conventions.append.md` |
| `config.yml` | Its own values, with the entries from `config/omp/config.json` on top |

`AGENTS.md` is replaced whole, so keep your own rules out of it. In
`config.yml`, only the entries that the repo names change. Your default model,
models for other agents, and all other settings stay. An entry that the repo
later drops stays too, so remove it by hand.

Run `make diff-omp` first to see the changes, or `make backup-omp` to copy both
files.

### Agent Models

omp ignores the `model` line of agents in Claude Code plugins. The repo sets the
same models in `config/omp/config.json` instead: the `opus` and `fable` roles
name the models, and each agent points at one of the roles.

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

Use `-e`, not `--plugin-dir`, which does not load the hook. With `-e`, omp does
not replace `${CLAUDE_PLUGIN_ROOT}` in skills. To test the paths too, add your
checkout as the marketplace with `omp plugin marketplace add <path>` and install
`core` from it.

## Hooks

omp loads `plugins/core/hooks/omp/core-hooks.ts`, which `package.json` in the
plugin points at. It runs the same scripts in `plugins/core/hooks/shared/` as
Claude Code:

- `sensitive-file-protection` blocks edits to secret files and lock files
- `dirty-merge-protection` blocks merges with uncommitted changes

The Claude Code notification sound is not used. omp has its own notifications,
set with `completion.notify`, `ask.notify` and `error.notify`.

## Differences From Claude Code

| | Claude Code | omp |
|---|---|---|
| Skill command | `/docs` | `/skill:docs` |
| Agent name | `core:docs` | `docs` |
| Plugin updates | By itself | Two commands |
| Hooks of other Claude Code plugins | Run | Do not run, because omp does not read `hooks.json` |

The skills name agents the Claude Code way, as `core:<name>`. The notes in
`config/omp/conventions.append.md` tell omp how to read those names, so run
`make update-omp` on every machine that uses the plugin.
