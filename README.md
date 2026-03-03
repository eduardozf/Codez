# codez

`codez` is a lightweight profile manager for [OpenCode](https://github.com/opencode-ai/opencode).

It lets you keep multiple isolated OpenCode setups (personal, work, client) and switch between them with one command.

## Why codez

OpenCode stores config, auth, and local state under XDG paths. If you use different providers, API keys, or models per context, manually swapping files is tedious and risky.

`codez` solves this by giving each profile its own XDG config/data roots.

## How it works

When you run `codez <profile>`, codez:

1. Loads optional environment variables from that profile's `env` file.
2. Sets `XDG_CONFIG_HOME` and `XDG_DATA_HOME` to profile-specific directories.
3. Launches `opencode` in that isolated environment.

Example layout:

```text
~/.codez/profiles/
  personal/
    config/opencode/opencode.json
    data/opencode/auth.json
    env
    profile.conf
  work/
    ...
```

## Install

```bash
git clone <this-repo>
cd codez
./install.sh
```

The installer creates `~/.local/bin/codez` as a symlink to `codez.sh`.

## Quick start

```bash
# Create profiles
codez create personal
codez create work

# Add auth per profile
codez auth personal login
codez auth work login

# Edit profile config
codez edit personal

# Launch OpenCode in an isolated profile
codez personal
codez work
```

## Commands

| Command | Description |
|---|---|
| `codez <profile>` | Launch OpenCode using that profile |
| `codez launch <profile>` | Explicit launch command |
| `codez list` | List profiles and auth status |
| `codez create <name>` | Create a profile (interactive) |
| `codez edit <profile>` | Edit profile `opencode.json` |
| `codez auth <profile> <cmd>` | Run `opencode auth` inside profile |
| `codez info <profile>` | Show profile metadata and file info |
| `codez delete <profile>` | Delete profile after confirmation |
| `codez aliases` | Print shell aliases + bash completion |
| `codez help` | Show help |

## Security notes

- Profile names are validated to prevent path traversal and accidental deletion outside `CODEZ_HOME`.
- Profile env files are parsed as `KEY=VALUE` pairs (not executed as shell scripts).
- API keys and secrets are expected to live under `~/.codez` (ignored by git via `.gitignore`).

Recommended practices before publishing/forking:

- Never commit files from your profile directory (for example `auth.json` or `env`).
- Prefer `codez auth <profile> login` over copying tokens manually.
- Rotate API keys immediately if they were ever committed in history.

## Environment variables

| Variable | Default | Description |
|---|---|---|
| `CODEZ_HOME` | `~/.codez` | Profile storage location |
| `EDITOR` | `vi` | Editor used by `codez edit` |

## License

MIT
