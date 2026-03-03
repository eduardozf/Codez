#!/usr/bin/env bash
set -euo pipefail

CODEZ_HOME="${CODEZ_HOME:-$HOME/.codez}"
PROFILES_DIR="$CODEZ_HOME/profiles"

# ── Helpers ──────────────────────────────────────────────────────────────────

die() { echo "codez: error: $*" >&2; exit 1; }
warn() { echo "codez: $*" >&2; }

# Validate profile name: alphanumeric, hyphens, underscores
validate_name() {
  local name="$1"
  [[ -z "$name" ]] && die "profile name cannot be empty"
  [[ "$name" =~ ^[a-zA-Z][a-zA-Z0-9_-]*$ ]] || \
    die "invalid profile name '$name' (must start with a letter, then letters/digits/hyphens/underscores)"
}

# Check profile exists
require_profile() {
  local name="$1"
  validate_name "$name"
  [[ -d "$PROFILES_DIR/$name" ]] || die "profile '$name' does not exist (run: codez create $name)"
}

load_env_file() {
  local envfile="$1"
  local line key value

  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%$'\r'}"

    # Skip blank lines and comments.
    [[ "$line" =~ ^[[:space:]]*$ ]] && continue
    [[ "$line" =~ ^[[:space:]]*# ]] && continue

    if [[ "$line" =~ ^[[:space:]]*([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]]; then
      key="${BASH_REMATCH[1]}"
      value="${BASH_REMATCH[2]}"

      # Trim one level of matching surrounding quotes.
      if [[ "$value" =~ ^\"(.*)\"$ ]]; then
        value="${BASH_REMATCH[1]}"
      elif [[ "$value" =~ ^\'(.*)\'$ ]]; then
        value="${BASH_REMATCH[1]}"
      fi

      export "$key=$value"
    else
      warn "ignoring invalid env line in $envfile: $line"
    fi
  done < "$envfile"
}

profile_dir() { echo "$PROFILES_DIR/$1"; }
profile_config_dir() { echo "$PROFILES_DIR/$1/config/opencode"; }
profile_data_dir() { echo "$PROFILES_DIR/$1/data/opencode"; }
profile_config() { echo "$PROFILES_DIR/$1/config/opencode/opencode.json"; }
profile_auth() { echo "$PROFILES_DIR/$1/data/opencode/auth.json"; }
profile_env() { echo "$PROFILES_DIR/$1/env"; }
profile_conf() { echo "$PROFILES_DIR/$1/profile.conf"; }

get_description() {
  local conf
  conf="$(profile_conf "$1")"
  if [[ -f "$conf" ]]; then
    grep -m1 '^description=' "$conf" 2>/dev/null | cut -d= -f2- || true
  fi
}

auth_status() {
  local auth
  auth="$(profile_auth "$1")"
  if [[ -f "$auth" ]] && [[ -s "$auth" ]]; then
    echo "authenticated"
  else
    echo "no auth"
  fi
}

# ── Commands ─────────────────────────────────────────────────────────────────

cmd_launch() {
  local name="$1"; shift
  require_profile "$name"

  local pdir
  pdir="$(profile_dir "$name")"

  # Source optional env file
  local envfile
  envfile="$(profile_env "$name")"
  if [[ -f "$envfile" ]]; then
    load_env_file "$envfile"
  fi

  export XDG_CONFIG_HOME="$pdir/config"
  export XDG_DATA_HOME="$pdir/data"

  exec opencode "$@"
}

cmd_list() {
  if [[ ! -d "$PROFILES_DIR" ]] || [[ -z "$(ls -A "$PROFILES_DIR" 2>/dev/null)" ]]; then
    echo "No profiles found. Create one with: codez create <name>"
    return 0
  fi

  printf "%-20s %-16s %s\n" "PROFILE" "AUTH" "DESCRIPTION"
  printf "%-20s %-16s %s\n" "-------" "----" "-----------"

  for dir in "$PROFILES_DIR"/*/; do
    [[ -d "$dir" ]] || continue
    local name
    name="$(basename "$dir")"
    local status desc
    status="$(auth_status "$name")"
    desc="$(get_description "$name")"
    printf "%-20s %-16s %s\n" "$name" "$status" "$desc"
  done
}

cmd_create() {
  local name="$1"
  validate_name "$name"

  local pdir
  pdir="$(profile_dir "$name")"
  [[ -d "$pdir" ]] && die "profile '$name' already exists"

  # Prompt for description
  local desc=""
  read -rp "Description (optional): " desc

  # Ask config source
  echo ""
  echo "Config source:"
  echo "  1) Empty config (start fresh)"
  echo "  2) Copy from global OpenCode config"
  echo "  3) Copy from another profile"
  echo ""
  local choice
  read -rp "Choose [1-3] (default: 1): " choice
  choice="${choice:-1}"

  # Create directory structure
  mkdir -p "$(profile_config_dir "$name")"
  mkdir -p "$(profile_data_dir "$name")"

  case "$choice" in
    1)
      echo '{}' > "$(profile_config "$name")"
      ;;
    2)
      # Try standard XDG locations, then fallback
      local global_config=""
      for candidate in \
        "${XDG_CONFIG_HOME:-$HOME/.config}/opencode/opencode.json" \
        "$HOME/.config/opencode/opencode.json"; do
        if [[ -f "$candidate" ]]; then
          global_config="$candidate"
          break
        fi
      done

      if [[ -n "$global_config" ]]; then
        cp "$global_config" "$(profile_config "$name")"
        echo "Copied config from $global_config"
      else
        warn "no global OpenCode config found, starting with empty config"
        echo '{}' > "$(profile_config "$name")"
      fi

      # Also copy global auth if it exists
      local global_auth=""
      for candidate in \
        "${XDG_DATA_HOME:-$HOME/.local/share}/opencode/auth.json" \
        "$HOME/.local/share/opencode/auth.json"; do
        if [[ -f "$candidate" ]]; then
          global_auth="$candidate"
          break
        fi
      done

      if [[ -n "$global_auth" ]]; then
        local copy_auth
        read -rp "Also copy global auth/API keys? [y/N]: " copy_auth
        if [[ "$copy_auth" =~ ^[Yy] ]]; then
          cp "$global_auth" "$(profile_auth "$name")"
          echo "Copied auth from $global_auth"
        fi
      fi
      ;;
    3)
      local source_name
      read -rp "Source profile name: " source_name
      require_profile "$source_name"

      local src_config
      src_config="$(profile_config "$source_name")"
      if [[ -f "$src_config" ]]; then
        cp "$src_config" "$(profile_config "$name")"
        echo "Copied config from profile '$source_name'"
      else
        echo '{}' > "$(profile_config "$name")"
      fi

      local src_auth
      src_auth="$(profile_auth "$source_name")"
      if [[ -f "$src_auth" ]]; then
        local copy_auth
        read -rp "Also copy auth/API keys from '$source_name'? [y/N]: " copy_auth
        if [[ "$copy_auth" =~ ^[Yy] ]]; then
          cp "$src_auth" "$(profile_auth "$name")"
          echo "Copied auth from profile '$source_name'"
        fi
      fi

      local src_env
      src_env="$(profile_env "$source_name")"
      if [[ -f "$src_env" ]]; then
        local copy_env
        read -rp "Also copy env file from '$source_name'? [y/N]: " copy_env
        if [[ "$copy_env" =~ ^[Yy] ]]; then
          cp "$src_env" "$(profile_env "$name")"
          echo "Copied env from profile '$source_name'"
        fi
      fi
      ;;
    *)
      die "invalid choice '$choice'"
      ;;
  esac

  # Save profile metadata
  {
    echo "description=$desc"
    echo "created=$(date -Iseconds)"
  } > "$(profile_conf "$name")"

  echo ""
  echo "Profile '$name' created at $pdir"
  echo ""
  echo "Next steps:"
  echo "  codez auth $name login    # Add API keys"
  echo "  codez edit $name          # Edit config"
  echo "  codez $name               # Launch OpenCode"
}

cmd_edit() {
  local name="$1"
  require_profile "$name"

  local config
  config="$(profile_config "$name")"

  if [[ ! -f "$config" ]]; then
    mkdir -p "$(profile_config_dir "$name")"
    echo '{}' > "$config"
  fi

  local editor="${EDITOR:-vi}"
  "$editor" "$config"
}

cmd_auth() {
  local name="$1"; shift
  require_profile "$name"

  local pdir
  pdir="$(profile_dir "$name")"

  export XDG_CONFIG_HOME="$pdir/config"
  export XDG_DATA_HOME="$pdir/data"

  opencode auth "$@"
}

cmd_info() {
  local name="$1"
  require_profile "$name"

  local pdir
  pdir="$(profile_dir "$name")"

  echo "Profile: $name"
  echo "Path:    $pdir"

  local desc
  desc="$(get_description "$name")"
  [[ -n "$desc" ]] && echo "Desc:    $desc"

  # Created date
  local conf
  conf="$(profile_conf "$name")"
  if [[ -f "$conf" ]]; then
    local created
    created="$(grep -m1 '^created=' "$conf" 2>/dev/null | cut -d= -f2- || true)"
    [[ -n "$created" ]] && echo "Created: $created"
  fi

  echo ""

  # Config info
  local config
  config="$(profile_config "$name")"
  if [[ -f "$config" ]]; then
    echo "Config:  $config"
    echo "  $(wc -c < "$config") bytes"
  else
    echo "Config:  (not created)"
  fi

  # Auth info
  local auth
  auth="$(profile_auth "$name")"
  echo ""
  echo "Auth:    $(auth_status "$name")"
  if [[ -f "$auth" ]] && [[ -s "$auth" ]]; then
    echo "  $auth"
    # Show provider names but redact keys
    if command -v python3 &>/dev/null; then
      python3 -c "
import json, sys
try:
    data = json.load(open(sys.argv[1]))
    if isinstance(data, dict):
        for k, v in data.items():
            if isinstance(v, str) and len(v) > 8:
                v = v[:4] + '...' + v[-4:]
            print(f'  {k}: {v}')
except: pass
" "$auth" 2>/dev/null || true
    fi
  fi

  # Env info
  local envfile
  envfile="$(profile_env "$name")"
  echo ""
  if [[ -f "$envfile" ]]; then
    echo "Env vars ($envfile):"
    # Show var names, redact values
    while IFS= read -r line; do
      # Skip comments and blank lines
      [[ "$line" =~ ^[[:space:]]*# ]] && continue
      [[ -z "$line" ]] && continue
      local varname
      varname="$(echo "$line" | cut -d= -f1)"
      echo "  $varname=***"
    done < "$envfile"
  else
    echo "Env:     (no env file)"
  fi
}

cmd_delete() {
  local name="$1"
  require_profile "$name"

  local pdir
  pdir="$(profile_dir "$name")"

  echo "This will permanently delete profile '$name' at:"
  echo "  $pdir"
  echo ""
  local confirm
  read -rp "Type the profile name to confirm deletion: " confirm
  if [[ "$confirm" != "$name" ]]; then
    echo "Aborted."
    return 1
  fi

  rm -rf -- "$pdir"
  echo "Profile '$name' deleted."
}

cmd_aliases() {
  if [[ ! -d "$PROFILES_DIR" ]] || [[ -z "$(ls -A "$PROFILES_DIR" 2>/dev/null)" ]]; then
    echo "# No profiles found. Create one with: codez create <name>"
    return 0
  fi

  echo "# codez profile aliases (add to ~/.bashrc or ~/.zshrc)"
  for dir in "$PROFILES_DIR"/*/; do
    [[ -d "$dir" ]] || continue
    local name
    name="$(basename "$dir")"
    echo "alias opencode_${name}='codez launch ${name}'"
  done

  echo ""
  echo "# codez bash completion"
  cat <<'COMP'
_codez_completions() {
  local cur="${COMP_WORDS[COMP_CWORD]}"
  local prev="${COMP_WORDS[COMP_CWORD-1]}"
  local commands="launch list create edit auth info delete aliases"

  if [[ $COMP_CWORD -eq 1 ]]; then
    local profiles=""
    if [[ -d "$HOME/.codez/profiles" ]]; then
      profiles="$(ls "$HOME/.codez/profiles" 2>/dev/null)"
    fi
    COMPREPLY=($(compgen -W "$commands $profiles" -- "$cur"))
  elif [[ $COMP_CWORD -eq 2 ]]; then
    case "$prev" in
      launch|edit|auth|info|delete)
        local profiles=""
        if [[ -d "$HOME/.codez/profiles" ]]; then
          profiles="$(ls "$HOME/.codez/profiles" 2>/dev/null)"
        fi
        COMPREPLY=($(compgen -W "$profiles" -- "$cur"))
        ;;
    esac
  fi
}
complete -F _codez_completions codez
COMP
}

cmd_help() {
  cat <<EOF
codez - OpenCode Profile Manager

Usage:
  codez <profile>              Launch OpenCode with profile
  codez launch <profile>       Same as above (explicit)
  codez list                   List all profiles
  codez create <name>          Create a new profile (interactive)
  codez edit <profile>         Edit profile's opencode.json
  codez auth <profile> <cmd>   Run opencode auth scoped to profile
  codez info <profile>         Show profile details
  codez delete <profile>       Delete a profile
  codez aliases                Print shell aliases for all profiles

Environment:
  CODEZ_HOME    Base directory (default: ~/.codez)
  EDITOR        Editor for 'codez edit' (default: vi)
EOF
}

# ── Dispatch ─────────────────────────────────────────────────────────────────

main() {
  if [[ $# -eq 0 ]]; then
    cmd_help
    exit 0
  fi

  local cmd="$1"; shift

  case "$cmd" in
    launch)
      [[ $# -lt 1 ]] && die "usage: codez launch <profile> [opencode args...]"
      cmd_launch "$@"
      ;;
    list|ls)
      cmd_list
      ;;
    create|new)
      [[ $# -lt 1 ]] && die "usage: codez create <name>"
      cmd_create "$1"
      ;;
    edit)
      [[ $# -lt 1 ]] && die "usage: codez edit <profile>"
      cmd_edit "$1"
      ;;
    auth)
      [[ $# -lt 2 ]] && die "usage: codez auth <profile> <login|logout|status|...>"
      cmd_auth "$@"
      ;;
    info)
      [[ $# -lt 1 ]] && die "usage: codez info <profile>"
      cmd_info "$1"
      ;;
    delete|rm)
      [[ $# -lt 1 ]] && die "usage: codez delete <profile>"
      cmd_delete "$1"
      ;;
    aliases)
      cmd_aliases
      ;;
    help|--help|-h)
      cmd_help
      ;;
    *)
      # Smart dispatch: if it matches a profile name, launch it
      if [[ -d "$PROFILES_DIR/$cmd" ]]; then
        cmd_launch "$cmd" "$@"
      else
        die "unknown command '$cmd' (and no profile with that name exists)\nRun 'codez help' for usage."
      fi
      ;;
  esac
}

main "$@"
