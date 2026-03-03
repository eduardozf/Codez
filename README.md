# codez

A profile manager for [OpenCode](https://github.com/opencode-ai/opencode). Switch between multiple OpenCode configurations (personal, work, client projects) with a single command.

## The Problem

If you use OpenCode with multiple accounts — different API providers, API keys, models, or themes — you have to manually swap config and auth files every time you switch. That's tedious and error-prone.

## How It Works

codez leverages OpenCode's XDG directory support. Each profile gets its own `XDG_CONFIG_HOME` and `XDG_DATA_HOME`, so config, auth, and session data are fully isolated — no file copying or symlink tricks.

```
~/.codez/profiles/
  personal/
    config/opencode/opencode.json   # providers, models, theme
    data/opencode/auth.json         # API keys (via opencode auth login)
    env                             # optional extra env vars
    profile.conf                    # description, metadata
  work/
    ...
```

When you run `codez personal`, it sets the XDG vars to point at that profile's directory and launches OpenCode. OpenCode sees its own isolated world.

## Install

```bash
git clone <this-repo> && cd codez
./install.sh
```

This symlinks `codez` into `~/.local/bin/`. Make sure that's in your `PATH`.

## Quick Start

```bash
# Create profiles
codez create personal
codez create work

# Add API keys (uses OpenCode's native auth flow)
codez auth personal login
codez auth work login

# Or set keys via env file
# echo "OPENAI_API_KEY=sk-..." >> ~/.codez/profiles/work/env

# Edit config (models, providers, theme, etc.)
codez edit personal

# Launch
codez personal
codez work
```

## Commands

| Command | Description |
|---|---|
| `codez <profile>` | Launch OpenCode with that profile |
| `codez list` | List all profiles with auth status |
| `codez create <name>` | Create a new profile (interactive) |
| `codez edit <profile>` | Open profile's `opencode.json` in `$EDITOR` |
| `codez auth <profile> login` | Run `opencode auth login` scoped to profile |
| `codez info <profile>` | Show profile details (config, auth, env vars) |
| `codez delete <profile>` | Delete a profile (with confirmation) |
| `codez aliases` | Print alias definitions for your shell rc file |

## Shell Aliases

Generate aliases so you can type `opencode_personal` or `opencode_work` directly:

```bash
codez aliases >> ~/.bashrc
source ~/.bashrc
```

This also sets up bash tab-completion for `codez`.

## Environment

| Variable | Default | Description |
|---|---|---|
| `CODEZ_HOME` | `~/.codez` | Base directory for profiles |
| `EDITOR` | `vi` | Editor used by `codez edit` |

## License

MIT
