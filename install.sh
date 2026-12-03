#!/usr/bin/env bash
# install.sh - Install ccenv and claude-statusline.sh into a user bin directory.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="${PREFIX:-$HOME/.local/bin}"
WIRE_STATUSLINE=0

usage() {
  cat <<'EOF'
Usage: ./install.sh [--bin-dir DIR] [--statusline]

Options:
  --bin-dir DIR   Target directory for binaries (default: ~/.local/bin)
  --statusline    Configure statusLine in ~/.claude/settings.json (creates backup)
  -h, --help      Show this help message
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --bin-dir)
      [ $# -ge 2 ] || { printf 'install.sh: --bin-dir requires a path\n' >&2; exit 1; }
      BIN_DIR="$2"
      shift 2
      ;;
    --statusline)
      WIRE_STATUSLINE=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'install.sh: unknown option: %s\n' "$1" >&2
      exit 1
      ;;
  esac
done

mkdir -p "$BIN_DIR"
install -m 0755 "$ROOT_DIR/bin/ccenv" "$BIN_DIR/ccenv"
install -m 0755 "$ROOT_DIR/bin/claude-statusline.sh" "$BIN_DIR/claude-statusline.sh"
printf 'Installed: %s/ccenv\n' "$BIN_DIR"
printf 'Installed: %s/claude-statusline.sh\n' "$BIN_DIR"

if [ "$WIRE_STATUSLINE" = "1" ]; then
  if ! command -v jq >/dev/null 2>&1; then
    printf 'install.sh: jq is required to update ~/.claude/settings.json\n' >&2
    exit 1
  fi
  CLAUDE_DIR="$HOME/.claude"
  SETTINGS="$CLAUDE_DIR/settings.json"
  mkdir -p "$CLAUDE_DIR"
  if [ ! -f "$SETTINGS" ]; then
    printf '{}\n' > "$SETTINGS"
  elif [ ! -e "$SETTINGS.bak-pre-ccenv" ]; then
    cp "$SETTINGS" "$SETTINGS.bak-pre-ccenv"
    printf 'Backup: %s.bak-pre-ccenv\n' "$SETTINGS"
  fi
  TMP_FILE=""
  trap 'rm -f "${TMP_FILE:-}"' EXIT
  TMP_FILE="$(mktemp "$SETTINGS.tmp.XXXXXX")"
  jq --arg cmd "$BIN_DIR/claude-statusline.sh" \
    '.statusLine = {"type": "command", "command": $cmd, "padding": 0}' \
    "$SETTINGS" > "$TMP_FILE"
  mv "$TMP_FILE" "$SETTINGS"
  printf 'Updated: %s (statusLine -> %s/claude-statusline.sh)\n' "$SETTINGS" "$BIN_DIR"
fi
