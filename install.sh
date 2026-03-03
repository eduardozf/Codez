#!/usr/bin/env bash
set -euo pipefail

CODEZ_HOME="${CODEZ_HOME:-$HOME/.codez}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="$HOME/.local/bin"

echo "codez installer"
echo "==============="
echo ""

# 1. Create profiles directory
echo "Creating $CODEZ_HOME/profiles/ ..."
mkdir -p "$CODEZ_HOME/profiles"

# 2. Ensure ~/.local/bin exists
mkdir -p "$BIN_DIR"

# 3. Make codez.sh executable
chmod +x "$SCRIPT_DIR/codez.sh"

# 4. Symlink codez.sh -> ~/.local/bin/codez
LINK_TARGET="$BIN_DIR/codez"
if [[ -L "$LINK_TARGET" ]]; then
  echo "Updating existing symlink at $LINK_TARGET ..."
  rm "$LINK_TARGET"
elif [[ -e "$LINK_TARGET" ]]; then
  echo "Warning: $LINK_TARGET already exists and is not a symlink."
  echo "  Please remove it manually and re-run this installer."
  exit 1
fi

ln -s "$SCRIPT_DIR/codez.sh" "$LINK_TARGET"
echo "Symlinked $LINK_TARGET -> $SCRIPT_DIR/codez.sh"

# 5. Check if ~/.local/bin is in PATH
echo ""
if echo "$PATH" | tr ':' '\n' | grep -qx "$BIN_DIR"; then
  echo "~/.local/bin is in your PATH."
else
  echo "Warning: ~/.local/bin is NOT in your PATH."
  echo "  Add this to your ~/.bashrc or ~/.zshrc:"
  echo ""
  echo "    export PATH=\"\$HOME/.local/bin:\$PATH\""
  echo ""
fi

# 6. Done
echo ""
echo "Installation complete!"
echo ""
echo "Next steps:"
echo "  codez create personal    # Create your first profile"
echo "  codez create work        # Create a work profile"
echo "  codez help               # See all commands"
