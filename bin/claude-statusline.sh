#!/usr/bin/env bash
# Fast, offline Claude Code statusLine renderer showing the active account profile and email.
set -euo pipefail

input=""
if [ ! -t 0 ]; then
  input="$(cat || true)"
fi

resolve_lang() {
  local v="${CCENV_LANG:-}"
  if [ "$v" = "pt" ] || [ "$v" = "en" ]; then
    printf '%s\n' "$v"
    return 0
  fi
  local lang_file="${XDG_CONFIG_HOME:-$HOME/.config}/ccenv/lang"
  if [ -r "$lang_file" ]; then
    v="$(tr -d '[:space:]\r' < "$lang_file" 2>/dev/null || true)"
    if [ "$v" = "pt" ] || [ "$v" = "en" ]; then
      printf '%s\n' "$v"
      return 0
    fi
  fi
  local sys_lang="${LC_ALL:-${LANG:-}}"
  case "$sys_lang" in
    pt*) printf 'pt\n' ;;
    *) printf 'en\n' ;;
  esac
}

lang="$(resolve_lang)"
if [ "$lang" = "pt" ]; then
  not_logged_label="nao-logado"
else
  not_logged_label="not-logged-in"
fi

if [ -n "${CLAUDE_CONFIG_DIR:-}" ]; then
  cfg_json="${CLAUDE_CONFIG_DIR}/.claude.json"
  profile="${CCENV_PROFILE:-$(basename "$CLAUDE_CONFIG_DIR")}"
else
  cfg_json="$HOME/.claude.json"
  profile="${CCENV_PROFILE:-default}"
fi

email=""
org=""
model=""
ctx=""

if command -v jq >/dev/null 2>&1; then
  if [ -r "$cfg_json" ]; then
    acct_line="$(jq -r '[(.oauthAccount.emailAddress // ""), (.oauthAccount.organizationName // "")] | join("\u001f")' "$cfg_json" 2>/dev/null || true)"
    if [ -n "$acct_line" ]; then
      IFS=$'\x1f' read -r email org <<<"$acct_line"
    fi
  fi

  if [ -n "$input" ]; then
    sess_line="$(printf '%s' "$input" | jq -r '[(.model.display_name // .model.id // ""), (if .context_window.used_percentage != null then (.context_window.used_percentage | round | tostring) else "" end)] | join("\u001f")' 2>/dev/null || true)"
    if [ -n "$sess_line" ]; then
      IFS=$'\x1f' read -r model ctx <<<"$sess_line"
    fi
  fi
fi

if [ -n "${NO_COLOR:-}" ]; then
  reset=""
  bold=""
  dim=""
  pcolor=""
else
  reset=$'\033[0m'
  bold=$'\033[1m'
  dim=$'\033[2m'
  if [ "$profile" = "default" ]; then
    pcolor=$'\033[32m'
  else
    sum="$(printf '%s' "$profile" | cksum | awk '{print $1}')"
    case $((sum % 3)) in
      0) pcolor=$'\033[36m' ;;
      1) pcolor=$'\033[33m' ;;
      *) pcolor=$'\033[35m' ;;
    esac
  fi
fi

out="${pcolor}${bold}[${profile}]${reset}"
if [ -n "$email" ]; then
  out+=" ${email}"
  if [ -n "$org" ]; then
    out+=" ${dim}(${org})${reset}"
  fi
else
  out+=" ${dim}${not_logged_label}${reset}"
fi

if [ -n "$model" ]; then
  out+=" ${dim}|${reset} ${model}"
fi
if [ -n "$ctx" ]; then
  out+=" ${dim}|${reset} ctx ${ctx}%"
fi

printf '%s\n' "$out"
