# Harness Setup

One setup for Claude Code and omp on every machine you use. Agents, skills and
hooks ship as the `core` plugin from a marketplace in this repo, and both
harnesses install the same plugin. Shared conventions and the settings for each
harness are synced with `make`, and each machine keeps its own keys and secrets.

## What You Get

- **Skills** - commands such as `docs`, `tester`, `simplifier` and `create-pr`,
  each with several modes. See [Skills Reference](docs/reference/skills.md).
- **Agents** - the specialists the skills dispatch to. See
  [Agents Reference](docs/reference/agents.md).
- **Hooks** - block edits to secret files and lock files, and block merges with
  uncommitted changes. In Claude Code they also play a sound on notifications.
- **Conventions** - one file of global rules, used by both harnesses.
- **Settings** - plugins, status line and skill toggles for Claude Code, and
  agent models, a dark theme and status bar items for omp.
- **Chat view** - in omp, your prompts and the final answer stand out. See
  [Chat View](docs/guides/omp.md#chat-view).

MCP servers and the programs some plugins need are not installed by the repo.
See [External Tools](docs/guides/external-tools.md) and
[MCP Servers](docs/reference/mcp-servers.md).

## Quick Start

```bash
git clone https://github.com/utkudarilmaz/harness-setup
cd harness-setup
```

**Claude Code**

```bash
make update-claude
```

Start Claude Code. The base settings enable `core`, so it installs in the
background. Run `/reload-plugins` or start a new session if the skills are not
there yet. For the plugin without the shared settings, run this instead:

```
/plugin install core --marketplace utkudarilmaz/harness-setup
```

**omp**

```bash
omp plugin marketplace add utkudarilmaz/harness-setup
omp plugin install core@harness-setup
make update-omp
```

Restart omp to load everything.

## Commands

| Task | Claude Code | omp |
|------|-------------|-----|
| Sync the home | `make update-claude` | `make update-omp` |
| Show whether it matches the repo | `make status-claude` | `make status-omp` |
| Show what a sync would change | `make diff-claude` | `make diff-omp` |
| Back up | `make backup-claude` | `make backup-omp` |

## Keeping Machines in Sync

| You changed | Claude Code | omp |
|-------------|-------------|-----|
| An agent, skill or hook | Updates at the next session start, after the change is on `main` | `omp plugin marketplace update`, then `omp plugin upgrade core@harness-setup` |
| A file in `config/` | `git pull` and `make update-claude` | `git pull` and `make update-omp` |
| A setting for one machine only | Put it in that home's `settings.overrides.json` | Put it in that home's `config.yml`. The next sync overwrites an entry the repo also sets |

## Repository Structure

```
harness-setup/
├── .claude-plugin/marketplace.json  # Marketplace "harness-setup", read by both harnesses
├── plugins/core/                    # The core plugin
│   ├── .claude-plugin/plugin.json   # Plugin manifest, points Claude Code at its hooks
│   ├── package.json                 # Points omp at its extensions
│   ├── agents/                      # Agent definitions
│   ├── skills/                      # Skills, each with SKILL.md and most with references/
│   └── hooks/                       # shared/, claude/ and omp/
├── config/
│   ├── shared/conventions.md        # Global conventions for both harnesses
│   ├── claude/settings.json         # Base settings merged into each Claude home
│   └── omp/                         # Settings, theme and the notes added to RULES.md
├── scripts/                         # shared/, claude/ and omp/ scripts used by the Makefile
├── tests/                           # shared/, claude/ and omp/ test suites
├── docs/                            # Guides and references
├── .claude/settings.local.json      # Project settings for working on this repo only
├── .github/workflows/test.yml       # Runs make test on Linux and macOS
├── Makefile                         # Syncs config/ into a home, one command per harness
├── AGENTS.md                        # Guidance for contributors, read by both harnesses
└── README.md
```

## Documentation

| Guide | Description |
|-------|-------------|
| [Claude Code](docs/guides/claude-code.md) | Install, settings, plugins, hooks and updates |
| [omp](docs/guides/omp.md) | Install, agent models, chat view, hooks and updates |
| [External Tools](docs/guides/external-tools.md) | Programs the plugins and skills need, set up by hand |
| [Contributing](docs/guides/contributing.md) | Adding agents, skills, hooks |
| [Extension Model](docs/architecture/extension-model.md) | How skills, agents and hooks fit together |
| [Agents Reference](docs/reference/agents.md) | Every agent and what it does |
| [Skills Reference](docs/reference/skills.md) | Every skill and its modes |
| [MCP Servers](docs/reference/mcp-servers.md) | Servers to add by hand and the environment each needs |
| [Harness Comparison](docs/reference/harness-comparison.md) | How omp, Pi and Claude Code differ |
| [Makefile Commands](docs/reference/makefile.md) | How each sync works |

## License

MIT
