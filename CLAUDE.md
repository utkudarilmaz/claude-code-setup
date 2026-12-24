# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) and omp when working with code in this repository.

## Repository Purpose

This repository sets up two harnesses, Claude Code and omp, and treats them as equals. Agents, skills and hooks ship as the `core` plugin, which both install from the same marketplace. Conventions and settings that a plugin cannot ship live in `config/` and are synced with the Makefile, one command per harness.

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
├── CLAUDE.md                        # Guidance for contributors, read by both harnesses
└── README.md
```

Files for both harnesses go in `shared/`, and files for one go in `claude/` or `omp/`. The `.claude-plugin/` folders keep that name because Claude Code requires it, and omp reads them too.

## Conventions Files

|File|Purpose|Scope|
|---|---|---|
|`CLAUDE.md` (root)|Repository documentation for contributors|This repo only|
|`config/shared/conventions.md`|Global conventions|All projects, once synced to `~/.claude/CLAUDE.md` or `~/.omp/agent/RULES.md`|
|`config/omp/conventions.append.md`|How omp reads the plugin's `core:` names and file paths|Added to the end of the omp file|

## Architecture

**Two-tier extension model**: Skills (`plugins/core/skills/*/SKILL.md`) are the user-facing invocation layer (slash commands) and dispatch to agents (`plugins/core/agents/*.md`), which hold the specialized knowledge, workflows, and rules. Detailed mode content lives in `references/` subdirectories within each skill so SKILL.md stays a lean dispatch layer (progressive disclosure).

**Names**: plugin agents load as `core:<agent>`, so every `subagent_type` in a skill must use that form. Skills work as bare `/<name>` unless another command has the name, and always as `/core:<name>`. Never give a skill the name of a built-in command; `tests/shared/plugin-manifest.test.sh` keeps a list. In omp the agent is `<agent>` and the skill is `/skill:<name>`; keep the Claude Code names in the plugin.

**Paths**: point at plugin files with `${CLAUDE_PLUGIN_ROOT}/skills/<skill>/references/...`, in skills and agents alike. Claude Code always replaces it. omp does too, except when the model opens a skill by itself, which `config/omp/conventions.append.md` covers. Never use `${CLAUDE_SKILL_DIR}`, which omp does not replace.

**Hooks**: the rules are scripts in `plugins/core/hooks/shared/`. Claude Code runs them through `hooks/claude/hooks.json`, and omp through `hooks/omp/core-hooks.ts`, so wire a new shared script in both. The scripts receive the tool call as JSON on stdin and must exit with code 0 to allow it or 2 to block it. In omp, any other result blocks too. They must be executable and cross-platform (macOS and Linux). Keep hooks out of `hooks/hooks.json`, `hooks/pre/` and `hooks/post/`, which a harness loads by default.

The full extension inventory and command list live in [README.md](README.md), [docs/reference/agents.md](docs/reference/agents.md), and [docs/reference/skills.md](docs/reference/skills.md). The architecture details live in [docs/architecture/extension-model.md](docs/architecture/extension-model.md).

## Conventions

See `config/shared/conventions.md` for global conventions that apply when this config is used.

Key conventions for this repository:
- **Conventional commits**: `feat:`, `fix:`, `docs:`, `refactor:`, `perf:`, `test:`, `chore:`
- **No AI attribution**: Never add Co-Authored-By Claude or AI references
- **JSON fields**: Always use camelCase
- **Agent/Skill files**: YAML frontmatter with `name`, `description`, optional `model`, `color`. The `name` matches the file or folder name
- **Never split agent/skill files**: Keep `plugins/core/agents/*.md` and `plugins/core/skills/*/SKILL.md` as single files - they are loaded as complete context for AI, not user documentation. Detailed reference content belongs in `plugins/core/skills/*/references/` files, not in the main SKILL.md
- **No plugin version**: leave `version` out of `plugin.json` and `package.json`, so every push to `main` reaches users

Skills support four invocation modes: default (`/command` for recent changes), scoped (`/command <scope>`), comprehensive (`/command all`), and skill-specific special modes. Agent descriptions use concise third-person trigger phrases rather than verbose conversation examples.

To add a new agent, skill, or hook, follow [docs/guides/contributing.md](docs/guides/contributing.md).

## Testing

Run `make test` to execute every `tests/*/*.test.sh` suite. They cover the hook scripts, the settings merges, the Makefile targets, and the plugin layout (`claude plugin validate` runs when the CLI is installed). The omp hook and chat view tests need Node 22.18 or newer and are skipped without it. Add tests when changing any of them. CI runs the same suite on Linux and macOS.

To try plugin changes in a session before they are on `main`, run `claude --plugin-dir ./plugins/core` or `omp -e ./plugins/core`.

## Makefile Sync Management

Every command names its harness, and no command changes both:

- `make update-claude` / `make update-omp` - Sync the home
- `make status-claude` / `make status-omp` - Show whether it matches the repo
- `make diff-claude` / `make diff-omp` - Show what a sync would change
- `make backup-claude` / `make backup-omp` - Timestamped backup

`TARGET_DIR` picks another home for the harness in the command. Local keys survive a sync. The Makefile installs no programs or plugins and never touches `.claude.json` or omp's `mcp.json`. Set up external tools and MCP servers by hand from [docs/guides/external-tools.md](docs/guides/external-tools.md) and [docs/reference/mcp-servers.md](docs/reference/mcp-servers.md).

See [docs/reference/makefile.md](docs/reference/makefile.md) for the complete command reference.
