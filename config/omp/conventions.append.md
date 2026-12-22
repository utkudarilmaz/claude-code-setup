
## Claude Code plugin names in omp
- `subagent_type="core:<name>"` means the task agent `<name>`
- "Skill tool to invoke `core:<name>`" means read `skill://<name>` and follow it
- `${CLAUDE_PLUGIN_ROOT}/skills/<name>/` in a skill means `skill://<name>/`. Replace it before passing a prompt to an agent
