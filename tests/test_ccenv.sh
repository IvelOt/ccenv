#!/usr/bin/env bash
# Automated test suite for ccenv and claude-statusline.sh (zero network calls).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CCENV="$ROOT_DIR/bin/ccenv"
STATUSLINE="$ROOT_DIR/bin/claude-statusline.sh"

PASS=0
FAIL=0

assert_eq() {
  local desc="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    PASS=$((PASS + 1))
  else
    FAIL=$((FAIL + 1))
    printf 'FAIL [%s]: expected=%q actual=%q\n' "$desc" "$expected" "$actual" >&2
  fi
}

assert_contains() {
  local desc="$1" needle="$2" haystack="$3"
  if grep -Fq -- "$needle" <<<"$haystack"; then
    PASS=$((PASS + 1))
  else
    FAIL=$((FAIL + 1))
    printf 'FAIL [%s]: expected substring %q in:\n%s\n' "$desc" "$needle" "$haystack" >&2
  fi
}

assert_true() {
  local desc="$1"
  shift
  if "$@"; then
    PASS=$((PASS + 1))
  else
    FAIL=$((FAIL + 1))
    printf 'FAIL [%s]: condition was false\n' "$desc" >&2
  fi
}

assert_false() {
  local desc="$1"
  shift
  if ! "$@"; then
    PASS=$((PASS + 1))
  else
    FAIL=$((FAIL + 1))
    printf 'FAIL [%s]: condition was true unexpectedly\n' "$desc" >&2
  fi
}

assert_fails() {
  local desc="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    FAIL=$((FAIL + 1))
    printf 'FAIL [%s]: command succeeded unexpectedly\n' "$desc" >&2
  else
    PASS=$((PASS + 1))
  fi
}

TMPD="$(mktemp -d)"
trap 'rm -rf "$TMPD"' EXIT

# 1. Syntax check
bash -n "$CCENV" "$STATUSLINE" "$ROOT_DIR/install.sh" "$ROOT_DIR/uninstall.sh"
PASS=$((PASS + 1))

# 2. Setup isolated HOME, XDG_CONFIG_HOME, CCENV_HOME, and fake claude binary
FAKE_HOME="$TMPD/home"
FAKE_BIN="$TMPD/fakebin"
mkdir -p "$FAKE_HOME/.claude" "$FAKE_BIN" "$TMPD/cfg" "$TMPD/accounts/work" "$TMPD/accounts/personal" "$TMPD/proj"

cat <<'EOF' > "$FAKE_BIN/claude"
#!/usr/bin/env bash
printf 'FAKE_CLAUDE args=%s\n' "$*"
EOF
chmod +x "$FAKE_BIN/claude"

printf '{"oauthAccount":{"emailAddress":"main@example.com","organizationName":"MainOrg"}}\n' > "$FAKE_HOME/.claude.json"
printf '{"token":"dummy"}\n' > "$FAKE_HOME/.claude/.credentials.json"
printf '{"oauthAccount":{"emailAddress":"","organizationName":"WorkOrg"}}\n' > "$TMPD/accounts/work/.claude.json"
printf '{"oauthAccount":{"emailAddress":"personal@example.com","organizationName":"PersonalOrg"}}\n' > "$TMPD/accounts/personal/.claude.json"
printf '{"token":"dummy"}\n' > "$TMPD/accounts/personal/.credentials.json"

export HOME="$FAKE_HOME"
export XDG_CONFIG_HOME="$TMPD/cfg"
export CCENV_HOME="$TMPD/accounts"
export CLAUDE_BIN="$FAKE_BIN/claude"
unset CCENV_LANG CCENV_PROFILE CLAUDE_CONFIG_DIR CLAUDE_ACCOUNT || true

# 3. Version flag
ver="$("$CCENV" --version)"
assert_eq "version flag" "ccenv 0.1.0" "$ver"

# 4. Bilingual help & subcommand help
help_en="$(CCENV_LANG=en "$CCENV" --help)"
assert_contains "help en header" "Multi-account manager for Claude Code" "$help_en"
help_pt="$(CCENV_LANG=pt "$CCENV" --help)"
assert_contains "help pt header" "Gerenciador de multiplas contas do Claude Code" "$help_pt"
for sub in ls login logout use auto env path local global lang; do
  sub_help="$(CCENV_LANG=en "$CCENV" "$sub" --help)"
  assert_contains "subcommand $sub help" "ccenv" "$sub_help"
done

# 5. Fix #3: ccenv use --help shows ccenv use help, while ccenv <profile> --help forwards --help to claude
use_help="$(CCENV_LANG=en "$CCENV" use --help)"
assert_contains "use --help" "Unset competing credentials" "$use_help"
fwd_help="$("$CCENV" default --dry-run --help)"
assert_contains "ccenv default --help forwards --help" "CMD=$FAKE_BIN/claude --help" "$fwd_help"

# 6. Fix #5: Reserved profile names rejected
for bad in ls lang global version rm ../evil "bad name"; do
  assert_fails "reject invalid/reserved profile $bad" "$CCENV" path "$bad"
done

# 7. Fix #2 & #4: Empty-field \x1f parsing and portable table alignment in ccenv ls
ls_out="$(CCENV_LANG=en "$CCENV" ls)"
assert_contains "ls default row" "*  default" "$ls_out"
assert_contains "ls work empty email preserves WorkOrg" "WorkOrg" "$ls_out"
assert_contains "ls personal row" "personal@example.com" "$ls_out"

# 8. Fix #2 & #8: statusline empty-field \x1f parsing, bilingual not-logged-in, and NO_COLOR
sl_empty_email="$(printf '{"model":{},"context_window":{"used_percentage":42}}' | NO_COLOR=1 CCENV_LANG=en CLAUDE_CONFIG_DIR="$TMPD/accounts/work" CCENV_PROFILE="work" "$STATUSLINE")"
assert_eq "statusline empty email & model" "[work] not-logged-in | ctx 42%" "$sl_empty_email"

sl_pt="$(printf '{}' | NO_COLOR=1 CCENV_LANG=pt CLAUDE_CONFIG_DIR="$TMPD/nonexistent" CCENV_PROFILE="demo" "$STATUSLINE")"
assert_eq "statusline pt not-logged-in" "[demo] nao-logado" "$sl_pt"

sl_real="$(printf '{"model":{"display_name":"Opus"},"context_window":{"used_percentage":15}}' | NO_COLOR=1 CCENV_LANG=en CLAUDE_CONFIG_DIR="" CCENV_PROFILE="" "$STATUSLINE")"
assert_eq "statusline default account" "[default] main@example.com (MainOrg) | Opus | ctx 15%" "$sl_real"

# 9. Fix #6: CRLF .claude-account and .env parsing + global/local priority
"$CCENV" global personal >/dev/null
assert_eq "global returns personal" "personal" "$("$CCENV" global)"
auto_global="$("$CCENV" auto --dry-run)"
assert_contains "auto falls back to global" "CCENV_PROFILE=personal" "$auto_global"

printf 'work\r\n' > "$TMPD/proj/.claude-account"
auto_local="$(cd "$TMPD/proj" && "$CCENV" auto --dry-run)"
assert_contains "local CRLF overrides global" "CCENV_PROFILE=work" "$auto_local"

mkdir -p "$TMPD/envproj" "$TMPD/envproj_sq"
printf 'export CLAUDE_ACCOUNT="personal" # comment\r\n' > "$TMPD/envproj/.env"
auto_env="$(cd "$TMPD/envproj" && "$CCENV" auto --dry-run)"
assert_contains ".env export+quoted+comment" "CCENV_PROFILE=personal" "$auto_env"

printf "CLAUDE_ACCOUNT='work'\r\n" > "$TMPD/envproj_sq/.env"
auto_env_sq="$(cd "$TMPD/envproj_sq" && "$CCENV" auto --dry-run)"
assert_contains ".env single-quoted" "CCENV_PROFILE=work" "$auto_env_sq"

(cd "$TMPD/proj" && "$CCENV" local --unset >/dev/null)
"$CCENV" global --unset >/dev/null
assert_eq "global unset returns default" "default" "$("$CCENV" global)"

# 10. Language persistence
CCENV_LANG="" "$CCENV" lang en >/dev/null
assert_contains "lang show en" "en (" "$(CCENV_LANG="" "$CCENV" lang show)"
CCENV_LANG="" "$CCENV" lang pt >/dev/null
assert_contains "lang show pt" "pt (" "$(CCENV_LANG="" "$CCENV" lang show)"

# 11. install.sh & uninstall.sh roundtrip
INST_BIN="$TMPD/instbin"
"$ROOT_DIR/install.sh" --bin-dir "$INST_BIN" --statusline >/dev/null
assert_true "installed ccenv executable" test -x "$INST_BIN/ccenv"
assert_true "installed statusline executable" test -x "$INST_BIN/claude-statusline.sh"
assert_contains "settings.json wired" "$INST_BIN/claude-statusline.sh" "$(cat "$FAKE_HOME/.claude/settings.json")"
"$ROOT_DIR/uninstall.sh" --bin-dir "$INST_BIN" >/dev/null
assert_false "uninstalled ccenv removed" test -e "$INST_BIN/ccenv"

printf 'Tests: %d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
