# Harness Comparison: omp, Pi, Claude Code

A comparison of three terminal coding-agent harnesses: [omp](https://github.com/can1357/oh-my-pi) (oh-my-pi), [Pi](https://github.com/earendil-works/pi) and [Claude Code](https://code.claude.com/docs/en/overview).

Facts come from each project's own README and documentation as of 2026-12-21. Versions checked locally: omp 19.8.6 and Claude Code 2.1.353. Pi was read from its `main` branch and not installed. All three ship often, so re-check anything a decision depends on.

## Summary

|  | omp | Pi | Claude Code |
|---|---|---|---|
| One line | Batteries-included fork of Pi with IDE-grade tools | Minimal core that you extend yourself | Anthropic's product, across terminal, IDE, desktop and web |
| Maintainer | Stencil Labs (Can Bölük) | Earendil Works (Mario Zechner) | Anthropic |
| License | MIT | MIT | Proprietary |
| Runtime | Bun, plus a Rust native addon (about 80k lines) | Node.js 22.19 or newer | Native binary |
| Models | 60+ providers, any model | About 40 providers, any model | Claude models only |
| Built-in tools | 31 | 4 on by default | About 50, many tied to claude.ai services |
| Default safety | Runs everything without asking (`yolo`) | Runs everything without asking | Auto mode: a classifier reviews actions |
| Built-in sandbox | No | No | Yes, for Bash (macOS, Linux, WSL2) |
| Subagents | Yes | No, by design | Yes |
| Plan mode | Yes | No, by design | Yes |
| MCP | Yes | Yes | Yes |
| Reads this repo's plugin format | Yes | Not documented | Yes (native) |

Lineage: Pi is the original. omp is a fork of Pi that was rewritten as a coding-first tool. Claude Code is unrelated to both.

## Philosophy

**Pi** keeps the core small on purpose. Its README says it "skips features like sub-agents and plan mode" and expects you to ask Pi to build what you need or install a package that does it. The four default tools are `read`, `bash`, `edit` and `write`.

**omp** takes the opposite view: the harness itself decides how well a model performs, so it ships everything tuned. It adds a hash-anchored edit format, language server and debugger tools, persistent Python and JavaScript kernels, subagents, memory, a browser and web search with 25 backends.

**Claude Code** is a product more than a toolkit. One engine runs in the terminal, VS Code, JetBrains, a desktop app, the web and mobile, with cloud sessions, scheduled tasks and organization controls. It supports only Claude models and is the only one of the three with a permission system and a sandbox built in.

## Models and providers

|  | omp | Pi | Claude Code |
|---|---|---|---|
| Providers | 60+, including Anthropic, OpenAI, Google, xAI, Bedrock, Azure, OpenRouter | About 40, including the same major ones | Anthropic API, Amazon Bedrock, Google Cloud, Microsoft Foundry, LLM gateways |
| Subscription sign-in | Anthropic, OpenAI Codex, Copilot, Cursor, Kiro and others | Yes, through `/login` | Claude Pro, Max, Team, Enterprise |
| Local models | Ollama, LM Studio, llama.cpp, vLLM | Yes, through custom endpoints | No |
| Custom endpoints | `~/.omp/agent/models.yml` | Custom provider extension | Gateway or proxy only |
| Model routing | Nine roles (`default`, `smol`, `slow`, `plan`, `commit`, `advisor` and others) | One active model, switched with `/model` | Model per session and per subagent |
| Fallback on rate limits | Fallback chains and key rotation | Not documented | Not documented |

## Tools

|  | omp | Pi | Claude Code |
|---|---|---|---|
| File edit | `edit` with content-hash anchors, `ast_edit` for structural rewrites | `edit` | `Edit` with exact string replacement |
| Search | `grep`, `glob`, `ast_grep`, all in-process | `grep`, `find`, `ls` (opt in), or through `bash` | `Grep`, `Glob`, or through `Bash` |
| Shell | Own bash 5.3 engine, persistent session, 58 utilities in-process | System shell | System shell, new process per command |
| Code execution | `eval`: persistent Python and JavaScript kernels that can call tools | `codemode`: JavaScript in a QuickJS sandbox (opt in) | `REPL` in Code Mode (opt in) |
| Language server | `lsp`, built in | No | `LSP`, through plugins per language |
| Debugger | `debug`, drives DAP adapters (lldb, dlv, debugpy) | No | No |
| Web | `web_search` with 25 backends; `read` fetches URLs | No | `WebSearch`, `WebFetch` |
| Browser | Built in, plus a relay to your own Chrome tabs | No | Chrome integration |
| Subagents | `task`, parallel, optional isolated worktrees, typed results | No | `Agent`, agent teams, `Workflow` scripts |
| Task list | `todo` | No | `TaskCreate` and related tools |
| Ask the user | `ask`, HTML forms | Through extensions | `AskUserQuestion`, multiple choice |
| Memory | `retain`, `recall`, `learn` (opt in) | No | Auto memory |
| Scheduling | No | No | `CronCreate`, cloud scheduled tasks, `/loop` |

omp treats many things as paths. `read pr://1428`, `issue://`, `agent://` and `ssh://host/path` all go through the same file tools, so there is no separate GitHub tool to learn.

## Extensibility

|  | omp | Pi | Claude Code |
|---|---|---|---|
| Context files | `AGENTS.md`, `CLAUDE.md` | `AGENTS.md`, `CLAUDE.md` | `CLAUDE.md`, `AGENTS.md`, `.claude/rules/` |
| Skills | Yes | Yes | Yes |
| Custom commands | Slash commands | Prompt templates | Skills |
| Hooks | Yes | Extension event handlers | Yes: shell, HTTP, MCP tool, prompt or subagent |
| In-process extensions | TypeScript modules with full access to tools, commands, keys and UI | TypeScript modules with the same reach | No. Extension is through hooks, MCP and plugins |
| Packaging | Marketplace plugins, npm | Pi packages through npm or git | Plugins and marketplaces |
| Other tools' config | Reads project `.claude/`, `.codex/`, `opencode.json`, `.agents/` | Reads `.agents/skills` | Own format only |

Pi and omp let an extension replace or add almost anything, because extensions run inside the agent process. Claude Code keeps extensions outside the process, which limits what they can change but makes them safer to install.

## Permissions and safety

|  | omp | Pi | Claude Code |
|---|---|---|---|
| Default | `yolo`: no prompts | No prompts | `auto`: a classifier model reviews actions |
| Other modes | `always-ask`, `always-ask-cached`, `write` | None | `default` (manual), `acceptEdits`, `plan`, `dontAsk`, `bypassPermissions` |
| Per-tool rules | `tools.approval.<tool>`, `bash.patterns`, restricted folders | None | `permissions.allow`, `deny` and `ask` with patterns |
| Sandbox | None. Approval is not containment | None. Docs recommend a container or VM | Built-in Bash sandbox |
| Project trust | Loads project settings, hooks and extensions by design | Asks before loading `.pi/` resources | Workspace trust prompt |
| Organization policy | No | No | Managed settings |

Pi and omp both run with your full user permissions and say so in their docs. For untrusted repositories or unattended runs, put either one in a container. Claude Code is the only one where the default setup has a real safety layer.

## Sessions

|  | omp | Pi | Claude Code |
|---|---|---|---|
| Storage | Local files | JSONL tree, one file per session | Local files |
| Branching | Tree, fork, resume | `/tree`, `/fork`, `/clone` | Resume, fork, rewind to checkpoints |
| Compaction | Yes | `/compact` | Yes, automatic |
| Sharing | `/collab`: live link, read-write or view-only, end-to-end encrypted | `/share`: uploads to a gist or Radius | Remote Control, teleport between surfaces |
| Steering while running | Yes, including into subagents (Agent Hub) | Yes: `Enter` steers, `Alt+Enter` queues | Yes |

## Automation and embedding

|  | omp | Pi | Claude Code |
|---|---|---|---|
| One-shot | `omp -p` | `pi -p`, `--mode json` | `claude -p` |
| RPC over stdio | `--mode rpc` | `--mode rpc` | Stream JSON |
| SDK | TypeScript | TypeScript | Agent SDK for TypeScript and Python |
| Editor protocol | ACP (`omp acp`), works in Zed | Not documented | Own VS Code and JetBrains extensions |
| CI | Through `-p` | Through `-p` | GitHub Actions, GitLab CI/CD, code review on PRs |
| Surfaces | Terminal, browser guest for collab | Terminal | Terminal, IDE, desktop, web, mobile, Slack |

## What this means for this repository

This repository supports Claude Code and omp, and both install the same `core` plugin. Pi is not supported.

- **Claude Code** reads the plugin format natively. See [Claude Code](../guides/claude-code.md).
- **omp** reads `.claude-plugin/marketplace.json` as a fallback catalog. It does not run Claude Code's `hooks.json` and replaces `${CLAUDE_PLUGIN_ROOT}` but not `${CLAUDE_SKILL_DIR}`, so the plugin has its own omp hook and uses only the first variable. See [omp](../guides/omp.md).
- **Pi** reads `CLAUDE.md` and `AGENTS.md`, and loads skills from `.agents/skills`. Its docs do not mention Claude Code plugins or marketplaces, so agents, hooks and the marketplace catalog would need porting to a Pi package.
- **Settings** are separate for each harness. `config/claude/settings.json` is for Claude Code and `config/omp/config.json` is for omp. Pi uses `~/.pi/agent/settings.json`. omp and Pi do not read the other tools' home directories.

## When to pick which

- **Claude Code**: you use Claude models, want permission controls and a sandbox, need IDE, web or mobile surfaces, or work in an organization that manages settings centrally.
- **omp**: you want the most capable terminal agent out of the box, want to mix models from several providers, or need the language server, debugger and subagent tools. Accept that it runs without prompts by default.
- **Pi**: you want a small, readable core to build your own workflow on, or to embed in another application, and are happy to add subagents, plan mode and similar features yourself.

## Sources

- omp: [README](https://github.com/can1357/oh-my-pi), [docs](https://omp.sh/docs), and the bundled docs for approval modes and the marketplace
- Pi: [README](https://github.com/earendil-works/pi/tree/main/packages/coding-agent), and its docs for [how Pi works](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/how-pi-works.md), [security](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/security.md), [CLI](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/cli.md), [providers](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/providers.md) and [MCP](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/mcp.md)
- Claude Code: [overview](https://code.claude.com/docs/en/overview), [extending Claude Code](https://code.claude.com/docs/en/features-overview), [tools reference](https://code.claude.com/docs/en/tools-reference) and [permission modes](https://code.claude.com/docs/en/permission-modes)
