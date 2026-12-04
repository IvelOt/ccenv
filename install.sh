#!/usr/bin/env bash
# install.sh - Install ccenv and claude-statusline.sh into a user bin directory.
#
# Works both from a cloned repository (./install.sh ...) and piped from GitHub:
#   curl -fsSL https://raw.githubusercontent.com/IvelOt/ccenv/main/install.sh | bash
set -euo pipefail

DEFAULT_REF="main"
DEFAULT_BASE_URL="https://raw.githubusercontent.com/IvelOt/ccenv"

ROOT_DIR=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
  ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

BIN_DIR="${PREFIX:-$HOME/.local/bin}"
WIRE_STATUSLINE=0
CCENV_REF="${CCENV_REF:-$DEFAULT_REF}"
CCENV_BASE_URL="${CCENV_BASE_URL:-$DEFAULT_BASE_URL}"

TMP_DIR=""
TMP_FILE=""
cleanup() {
  if [ -n "${TMP_FILE:-}" ]; then
    rm -f "$TMP_FILE"
  fi
  if [ -n "${TMP_DIR:-}" ]; then
    rm -rf "$TMP_DIR"
  fi
}
trap cleanup EXIT

usage() {
  cat <<'EOF'
Usage: ./install.sh [--bin-dir DIR] [--statusline] [--ref REF]
       curl -fsSL https://raw.githubusercontent.com/IvelOt/ccenv/main/install.sh | bash -s -- [OPTIONS]

Options:
  --bin-dir DIR   Target directory for binaries (default: ~/.local/bin)
  --statusline    Configure statusLine in ~/.claude/settings.json (creates backup)
  --ref REF       Git ref to download from in curl mode (default: main)
  -h, --help      Show this help message

Environment:
  PREFIX          Fallback for --bin-dir
  CCENV_REF       Git ref to download from in curl mode (default: main)
  CCENV_BASE_URL  Download base URL (default: https://raw.githubusercontent.com/IvelOt/ccenv)
  CCENV_OS        Override OS detection (mainly for tests)

Supported platforms: Linux and macOS. Windows is not supported yet.
EOF
}

detect_os() {
  if [ -n "${CCENV_OS:-}" ]; then
    printf '%s\n' "$CCENV_OS"
    return 0
  fi
  local detected
  detected="$(uname -s 2>/dev/null || true)"
  if [ -n "$detected" ]; then
    printf '%s\n' "$detected"
  else
    printf '%s\n' "${OS:-unknown}"
  fi
}

classify_os() {
  local raw="$1" env_hint="${OS:-}:${Windows_NT:-}"
  case "$raw" in
    MINGW*|MSYS*|CYGWIN*|Windows_NT|windows*|Windows*)
      printf 'windows'
      ;;
    Linux*)
      printf 'linux'
      ;;
    Darwin*)
      printf 'macos'
      ;;
    *)
      case "$env_hint" in
        *Windows_NT*|*MINGW*|*MSYS*|*CYGWIN*)
          printf 'windows'
          ;;
        *)
          printf 'unknown'
          ;;
      esac
      ;;
  esac
}

require_supported_os() {
  local raw kind
  raw="$(detect_os)"
  kind="$(classify_os "$raw")"
  case "$kind" in
    windows)
      printf 'install.sh: Windows is not supported yet.\n' >&2
      printf 'Supported platforms: Linux and macOS.\n' >&2
      exit 1
      ;;
    linux|macos)
      OS_KIND="$kind"
      ;;
    *)
      printf 'install.sh: unsupported platform: %s\n' "$raw" >&2
      printf 'Supported platforms: Linux and macOS.\n' >&2
      exit 1
      ;;
  esac
}

have_local_sources() {
  [ -n "$ROOT_DIR" ] &&
    [ -f "$ROOT_DIR/bin/ccenv" ] &&
    [ -f "$ROOT_DIR/bin/claude-statusline.sh" ]
}

fetch() {
  local url="$1" dest="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$url" -o "$dest"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO- "$url" > "$dest"
  else
    printf 'install.sh: curl or wget is required to download %s\n' "$url" >&2
    exit 1
  fi
}

validate_payload() {
  local file="$1" name="$2" first_line
  if [ ! -s "$file" ]; then
    printf 'install.sh: downloaded %s is empty (check ref and URL)\n' "$name" >&2
    exit 1
  fi
  first_line="$(head -n 1 "$file" | tr -d '\r')"
  case "$first_line" in
    '#!/usr/bin/env bash'|'#!/bin/bash') ;;
    *)
      printf 'install.sh: downloaded %s is not a bash script (invalid shebang)\n' "$name" >&2
      exit 1
      ;;
  esac
}

shell_rc_file() {
  case "${SHELL:-}" in
    */zsh) printf '%s/.zshrc' "$HOME" ;;
    */bash) printf '%s/.bashrc' "$HOME" ;;
    *)
      if [ "${OS_KIND:-}" = "macos" ]; then
        printf '%s/.zshrc' "$HOME"
      else
        printf '%s/.bashrc' "$HOME"
      fi
      ;;
  esac
}

print_path_tip() {
  case ":$PATH:" in
    *":$BIN_DIR:"*) return 0 ;;
  esac
  local rc
  rc="$(shell_rc_file)"
  printf 'Tip: %s is not in your PATH. Add this line to %s:\n' "$BIN_DIR" "$rc"
  # shellcheck disable=SC2016 # $PATH is literal text for the user to paste.
  printf '  export PATH="%s:$PATH"\n' "$BIN_DIR"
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
    --ref)
      [ $# -ge 2 ] || { printf 'install.sh: --ref requires a value\n' >&2; exit 1; }
      CCENV_REF="$2"
      shift 2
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

BIN_DIR="${BIN_DIR%/}"
[ -n "$BIN_DIR" ] || BIN_DIR="/"

require_supported_os

if have_local_sources; then
  SRC_DIR="$ROOT_DIR/bin"
else
  TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/ccenv-install.XXXXXX")"
  SRC_DIR="$TMP_DIR/bin"
  mkdir -p "$SRC_DIR"
  BASE="${CCENV_BASE_URL%/}"
  for name in ccenv claude-statusline.sh; do
    url="$BASE/$CCENV_REF/bin/$name"
    printf 'Downloading %s\n' "$url"
    if ! fetch "$url" "$SRC_DIR/$name"; then
      printf 'install.sh: failed to download %s\n' "$url" >&2
      exit 1
    fi
    validate_payload "$SRC_DIR/$name" "$name"
  done
fi

mkdir -p "$BIN_DIR"
install -m 0755 "$SRC_DIR/ccenv" "$BIN_DIR/ccenv"
install -m 0755 "$SRC_DIR/claude-statusline.sh" "$BIN_DIR/claude-statusline.sh"
printf 'Installed: %s/ccenv\n' "$BIN_DIR"
printf 'Installed: %s/claude-statusline.sh\n' "$BIN_DIR"
print_path_tip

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
  TMP_FILE="$(mktemp "$SETTINGS.tmp.XXXXXX")"
  jq --arg cmd "$BIN_DIR/claude-statusline.sh" \
    '.statusLine = {"type": "command", "command": $cmd, "padding": 0}' \
    "$SETTINGS" > "$TMP_FILE"
  mv "$TMP_FILE" "$SETTINGS"
  printf 'Updated: %s (statusLine -> %s/claude-statusline.sh)\n' "$SETTINGS" "$BIN_DIR"
fi
