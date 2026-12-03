#!/usr/bin/env bash
# uninstall.sh - Remove ccenv binaries without touching ~/.claude or ~/.claude-accounts.
set -euo pipefail

BIN_DIR="${PREFIX:-$HOME/.local/bin}"

usage() {
  cat <<'EOF'
Usage: ./uninstall.sh [--bin-dir DIR]

Removes ccenv and claude-statusline.sh from DIR (default: ~/.local/bin).
Account directories (~/.claude and ~/.claude-accounts) are preserved.
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --bin-dir)
      [ $# -ge 2 ] || { printf 'uninstall.sh: --bin-dir requires a path\n' >&2; exit 1; }
      BIN_DIR="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'uninstall.sh: unknown option: %s\n' "$1" >&2
      exit 1
      ;;
  esac
done

rm -f "$BIN_DIR/ccenv" "$BIN_DIR/claude-statusline.sh"
printf 'Removed ccenv binaries from %s (account data preserved).\n' "$BIN_DIR"
