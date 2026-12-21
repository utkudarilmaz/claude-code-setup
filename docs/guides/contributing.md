# Contributing

## Adding New Extensions

### New Agent

1. Create `plugins/core/agents/<name>.md`:
   ```yaml
   ---
   name: agent-name
   description: "When to invoke..."
   model: sonnet  # optional
   color: blue    # optional
   ---

   [Agent persona, responsibilities, workflow]
   ```

2. The agent loads as `core:<name>`. Dispatch it from a skill with `subagent_type="core:<name>"`
3. Add its omp model to `config/omp/config.json`

### New Skill

1. Create `plugins/core/skills/<name>/SKILL.md`. The `name` must match the folder and must not be a built-in command such as `review` or `security-review`:
   ```yaml
   ---
   name: skill-name
   description: When to use this skill
   ---

   [Invocation modes, dispatch logic, examples]
   ```

2. The skill works as `/core:<name>`, and as `/<name>` unless another command
   has the same name
3. In a prompt passed to an agent, point at reference files with
   `${CLAUDE_PLUGIN_ROOT}/skills/<skill>/references/<file>.md`. Claude Code and
   omp replace it when they load the skill. Do not use `${CLAUDE_SKILL_DIR}`,
   which omp does not replace

### New Hook

1. Create the script in `plugins/core/hooks/shared/<script>.sh`, or in
   `plugins/core/hooks/claude/` when only Claude Code needs it
2. Make it executable with `chmod +x`
3. Wire it for Claude Code in `plugins/core/hooks/claude/hooks.json`:
   ```json
   {
     "hooks": {
       "PreToolUse": [{
         "matcher": "ToolPattern",
         "hooks": [{"type": "command", "command": "\"${CLAUDE_PLUGIN_ROOT}/hooks/shared/<script>.sh\""}]
       }]
     }
   }
   ```
4. For a shared script, also call it from `plugins/core/hooks/omp/core-hooks.ts`.
   `make test` fails when a shared script is missing from either harness

**Cross-platform considerations:**
- Use bash scripts with `#!/bin/bash` shebang
- Avoid hardcoded paths (use `$(command -v <tool>)` for executables)
- For platform-specific features, use fallback chains:
  ```bash
  command_mac || command_linux || true
  ```
- Test on both macOS and Linux when possible

### New External Tool or MCP Server

The Makefile does not install programs or MCP servers. When a plugin or skill
needs a program, add its setup steps to [External Tools](external-tools.md).
Add MCP server steps to [MCP Servers](../reference/mcp-servers.md).

## Code Guidelines

1. Follow existing patterns for agents/skills
2. Use conventional commits
3. Update the docs when adding new extensions
4. Try skills before committing with `claude --plugin-dir ./plugins/core` and `omp -e ./plugins/core`
5. Ensure cross-platform compatibility (macOS and Linux)
6. Avoid hardcoded paths in hooks and statusLine configurations
7. Run `make test` before committing; add tests when changing hook scripts, the scripts in `scripts/`, the Makefile, or the plugin layout

## Conventional Commits

Format: `<type>: <description>`

| Type | Purpose |
|------|---------|
| `feat:` | New feature |
| `fix:` | Bug fix |
| `docs:` | Documentation only |
| `refactor:` | Code restructure |
| `perf:` | Performance improvement |
| `test:` | Adding tests |
| `chore:` | Maintenance tasks |

## File Structure Conventions

- Agent files: `plugins/core/agents/<name>.md`
- Skill files: `plugins/core/skills/<name>/SKILL.md`
- When a skill dispatches to exactly one agent, the skill directory and the agent file share the same name (e.g. `skills/seo/` and `agents/seo.md`)
- Hook scripts: `plugins/core/hooks/shared/<script>.sh`, wired in `hooks/claude/hooks.json` and `hooks/omp/core-hooks.ts`
- Files for one harness go in a `claude/` or `omp/` folder, and files for both in `shared/`
- Leave `version` out of `plugins/core/.claude-plugin/plugin.json` and `plugins/core/package.json`, so every commit on `main` reaches users
- JSON fields: always camelCase
