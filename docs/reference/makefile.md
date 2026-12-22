# Makefile Commands

Agents, skills and hooks reach each machine through the `core` plugin, so the
Makefile only syncs what a plugin cannot ship: settings and conventions.

Every command names its harness. There is no command that changes both.

| Task | Claude Code | omp |
|------|-------------|-----|
| Sync the home | `make update-claude` | `make update-omp` |
| Show whether it matches the repo | `make status-claude` | `make status-omp` |
| Show what a sync would change | `make diff-claude` | `make diff-omp` |
| Make a timestamped backup | `make backup-claude` | `make backup-omp` |

`make test` runs every `tests/*/*.test.sh` suite, and `make help` lists the
commands.

## Claude Code

`make update-claude` merges `config/claude/settings.json` into the home's
`settings.json` and copies `config/shared/conventions.md` to its `CLAUDE.md`.

### settings.json Merge

`update-claude` builds the target `settings.json` from three layers with
`scripts/claude/apply-settings.sh`. Later layers win:

1. The current target `settings.json`, with its machine-local keys
2. The repo base, `config/claude/settings.json`
3. The home's own `settings.overrides.json`, if it exists

The rules:

- Keys that only the target has are kept, such as secrets in `env` and keys
  Claude Code writes itself.
- Repo keys win over the target, and overrides win over the repo.
- A key set to `null` in the overrides file is removed from the result, even
  when only the target has it.
- A key that the repo or the overrides file stops setting is deleted from the
  target on the next run. An object left empty by that is deleted too.
- Arrays are replaced whole, never merged item by item.

To know what it set last time, the script saves the key paths of the merged
repo and override layers to `.settings.managed.json` in the target. It saves
no values. Leave that file alone. On the first run it does not exist yet, so
no dropped keys are deleted. [Clearing Old Keys](#clearing-old-keys) covers
those.

`jq` is required. The script prints `Updated: settings.json` or
`Unchanged: settings.json`, and `Removed: <key path>` for each deleted key.
`DRY_RUN=1` writes nothing. It prints `Would update: settings.json` with a diff,
and `Would remove: <key path>` for each key. In the diff, values under `env`
show as `<hidden>`, or `<hidden, changed>` when the update adds or changes them.

The script stops without writing when the repo base is missing, when the base,
`settings.json`, the overrides file or `.settings.managed.json` is not one JSON
object, or when the repo or the overrides set `env` to anything but an object.

It writes `settings.json` in place, so a symlink stays a symlink and the file
keeps its mode. New files are readable only by you. If the write fails, the
script puts the old file back, or prints where it saved a copy.

### Per-Machine Overrides

Put values that differ on one machine in `<target>/settings.overrides.json`.
It is never in the repo. For example, a machine that wants a higher effort
level and no status line:

```json
{
  "effortLevel": "high",
  "statusLine": null
}
```

Settings that Claude Code saves for you, such as `/effort` or a plugin you
turn on in `/plugin`, are written to `settings.json`. If the repo also sets
that key, the next `make update-claude` puts the repo value back. Move the
value into the overrides file to keep it.

### Clearing Old Keys

A home synced before `.settings.managed.json` existed can still hold keys the
repo dropped long ago. `PRUNE` deletes every leaf under the named top-level
keys that neither the repo nor the overrides file sets. Split the keys with
spaces or commas:

```bash
make update-claude DRY_RUN=1 PRUNE="modelSettings enabledPlugins"  # Preview
make update-claude PRUNE="modelSettings enabledPlugins"
```

Move anything you want to keep into the overrides file first. `PRUNE` refuses
`env`, because that is where local secrets live.

`make status-claude` calls `settings.json` synced when an update would change
nothing, so local keys and overrides do not count as a difference.
`make diff-claude` prints the same diff as `make update-claude DRY_RUN=1`.

## omp

`make update-omp` writes `config.yml` and `RULES.md`. The
[omp guide](../guides/omp.md#what-make-update-omp-writes) says what goes into each
file and what is kept. `omp` and `jq` are required.

`scripts/omp/apply-config.sh` does the `config.yml` merge. Each top-level key in
`config/omp/config.json` is an omp setting that holds a map. The script reads the
current map with `omp config get`, puts the repo entries on top, and saves it
with `omp config set`.

`make backup-omp` copies only the two files that `make update-omp` writes.

## What the Makefile Does Not Do

The Makefile writes only inside `CLAUDE_DIR` or `OMP_DIR`, plus the backup
folders. It does not install programs, plugins, third-party skills, or MCP
servers, and it never touches `.claude.json` or omp's `mcp.json`. Set those up
by hand:

- [Claude Code](../guides/claude-code.md) and [omp](../guides/omp.md) - the
  `core` plugin
- [External Tools](../guides/external-tools.md) - Node.js, language servers,
  the claudish model server, and third-party skills
- [MCP Servers](mcp-servers.md) - steps for each server

## Options

| Option | Description |
|--------|-------------|
| `CLAUDE_DIR=<path>` | Use a Claude Code home other than `~/.claude` |
| `OMP_DIR=<path>` | Use an omp agent directory other than `~/.omp/agent` |
| `DRY_RUN=1` | Preview changes without writing |
| `PRUNE="<keys>"` | With `update-claude`, clear stale leaves under these top-level keys once |
| `CLAUDE_BACKUP_DIR=<path>` | Where `backup-claude` puts backups (default `~/.claude-backups`) |
| `OMP_BACKUP_DIR=<path>` | Where `backup-omp` puts backups (default `~/.omp-backups`) |

To keep more than one Claude home, such as a work and a personal profile, sync
each one with its own `CLAUDE_DIR`:

```bash
make update-claude CLAUDE_DIR=$HOME/.claude-personal
```

## Status Legend

- **Green (●)** - In sync with the repo
- **Yellow (●)** - Differs from the repo
- **Red (●)** - Missing from the home
