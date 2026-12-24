# core

Agents, skills and hooks for everyday work in Claude Code and omp: docs, tests,
security audits, code cleanups, review checks, changelogs, release tags and
pull requests.

## Install

Claude Code:

```
/plugin install core --marketplace utkudarilmaz/harness-setup
```

omp:

```bash
omp plugin marketplace add utkudarilmaz/harness-setup
omp plugin install core@harness-setup
```

In omp, type `/skill:<name>` instead of `/<name>`. The [omp guide](../../docs/guides/omp.md)
covers the settings that go with it.

## What It Adds

- **Skills:** `/changelog`, `/code-slop-cleaner`, `/create-pr`, `/docs`,
  `/pr-comment-cleaner`, `/release-tag`, `/review-analyzer`, `/security-audit`,
  `/seo`, `/simplifier`, `/task-brief`, `/tester`, `/text-slop-cleaner`. Each also
  works as `/core:<name>`, which you need when another command has the same
  name.
- **Agents:** the eleven skills other than `/changelog` and `/release-tag` each
  dispatch an agent of the same name. `/changelog` uses `changelog-generator`
  and `release-notes`. They are named `core:<agent>` in Claude Code and
  `<agent>` in omp.
- **Hooks:** block edits to lock files and secret files such as `.env`, block
  `git merge` and `gh pr merge` while the tree has uncommitted changes, and, in
  Claude Code, play a sound on notifications.
- **Chat view:** in omp, show your last prompt above the input and put a heading
  on the final answer. The heading needs a setting that `make update-omp` turns on.
  See [Chat View](../../docs/guides/omp.md#chat-view).
- **Worktree name:** in omp, show the worktree the agent works in when it is not the
  session folder. See [Worktree Name](../../docs/guides/omp.md#worktree-name).

The hooks need Bash. The notification sound uses `afplay` on macOS and
`paplay` or `aplay` on Linux, and stays silent when none is found.

See the [repository README](../../README.md) for the shared settings that go
with this plugin, and [Skills Reference](../../docs/reference/skills.md) for
every command.
