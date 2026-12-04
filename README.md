# ccenv

Lightweight multi-account launcher and active-account status bar for **Claude Code**, using native `CLAUDE_CONFIG_DIR` isolation without local HTTP proxies or modifying `~/.claude`.

## Features

- **Native isolation via `CLAUDE_CONFIG_DIR`**: keeps `~/.claude` intact as the `default` profile and stores extra accounts under `~/.claude-accounts/<profile>/`.
- **Shared configuration, isolated credentials**: automatically symlinks `settings.json`, `skills`, and `CLAUDE.md` into extra profiles while isolating `.credentials.json`, `.claude.json`, `projects/`, `sessions/`, and `history.jsonl`.
- **Intentional switching (`pyenv` / `uv` style)**: `ccenv <profile>`, `ccenv local`, `ccenv global`, `ccenv auto`, and `eval "$(ccenv env <profile>)"`.
- **In-TUI account email display**: includes `claude-statusline.sh` for Claude Code's native `statusLine`, showing `[profile] email (organization) | model | ctx %` offline with zero network calls.
- **Credential-precedence safety**: unsets competing environment variables (`ANTHROPIC_API_KEY`, `ANTHROPIC_AUTH_TOKEN`, `CLAUDE_CODE_OAUTH_TOKEN`, Bedrock/Vertex/Foundry flags) before launching so usage always bills to the selected account.
- **Bilingual CLI (`en` / `pt`)**: includes an interactive `ccenv lang` terminal menu (arrow keys or `1`/`2`).

## Prerequisites

- **Bash 3.2+** (the macOS system `/bin/bash` is enough; no Bash 4+ features required)
- **jq** (JSON parsing)
- **Claude Code CLI** (`claude` on `PATH`)
- **curl** or **wget** (only for the one-liner install; a `git clone` does not need them)

## Installation

### Quick install (curl)

```bash
curl -fsSL https://raw.githubusercontent.com/IvelOt/ccenv/main/install.sh | bash
```

With the status line wired into `~/.claude/settings.json`:

```bash
curl -fsSL https://raw.githubusercontent.com/IvelOt/ccenv/main/install.sh | bash -s -- --statusline
```

- Installs `ccenv` and `claude-statusline.sh` to `~/.local/bin` (override with `--bin-dir DIR`).
- `--statusline` wires `statusLine` in `~/.claude/settings.json` and saves a backup to `~/.claude/settings.json.bak-pre-ccenv`.
- If `~/.local/bin` is not on your `PATH`, the installer prints the right line to add to `~/.zshrc` (zsh/macOS) or `~/.bashrc` (bash/Linux).
- Pin a branch, tag, or commit with `--ref REF` (or `CCENV_REF=REF`). `CCENV_BASE_URL` overrides the download base URL (useful for mirrors and offline testing).

### From a clone

```bash
git clone https://github.com/IvelOt/ccenv.git
cd ccenv
./install.sh --statusline
```

The installer auto-detects whether it is running from a clone or piped from `curl`: when `bin/ccenv` and `bin/claude-statusline.sh` sit next to the script it installs them locally; otherwise it downloads them from GitHub with `curl` (falling back to `wget`).

## Supported Platforms

- **Linux** — supported.
- **macOS** — supported (Intel and Apple Silicon; works with the system Bash 3.2).
- **Windows** — **not supported yet.** Git Bash, MSYS2, and Cygwin are detected and rejected with a clear error instead of installing a broken setup.

`install.sh`, `uninstall.sh`, `ccenv`, and `claude-statusline.sh` are plain Bash and use portable tools that are available on both Linux and macOS.

## Quick Start

```bash
# 1. List existing profiles (your existing ~/.claude login is 'default')
ccenv ls

# 2. Add and authenticate a second account (e.g. personal)
ccenv login personal

# 3. Launch Claude Code using that account
ccenv personal

# 4. Pin a project directory to a specific account (creates .claude-account)
cd ~/projects/my-app
ccenv local personal
ccenv auto

# 5. Switch CLI language interactively (English / Portuguese)
ccenv lang
```

## Commands

Run `ccenv --help` or `ccenv <command> --help` for full details.

### Accounts
- `ccenv ls [--live]` — List profiles (`*` marks the active profile for the current directory/environment). `--live` queries `claude auth status` per profile.
- `ccenv login <profile>` — Initialize `~/.claude-accounts/<profile>` with shared symlinks and run `claude auth login`.
- `ccenv logout <profile>` — Run `claude auth logout` for that profile.

### Execution
- `ccenv <profile> [claude args...]` / `ccenv use <profile> [--dry-run] [--] [claude args...]` — Launch `claude` under `<profile>`. Flags after `<profile>` (including `--help`) are forwarded directly to `claude`.
- `ccenv auto [--dry-run] [--] [claude args...]` — Launch `claude` using the resolved project/global profile.
- `ccenv env <profile>` — Print shell `unset`/`export` statements for `eval "$(ccenv env <profile>)"`.
- `ccenv path <profile>` — Print `ordinary` for `default` or the absolute `CLAUDE_CONFIG_DIR` path.

### Preferences
- `ccenv local [profile | --unset]` — Show, set, or remove `.claude-account` in the current directory.
- `ccenv global [profile | --unset]` — Show, set, or reset the global default profile (`~/.config/ccenv/default`).
- `ccenv lang [pt | en | show]` — Open the interactive language menu, set language directly, or show the active source.
- `ccenv version` (`-V`, `--version`) — Print `ccenv` version.

## Profile Resolution Order (`ccenv auto` / `ccenv ls`)

1. `CLAUDE_ACCOUNT` environment variable
2. Nearest `.claude-account` file walking up parent directories
3. `CLAUDE_ACCOUNT=...` in `./.env`
4. Global default in `~/.config/ccenv/default` (`ccenv global`)
5. `default` (`~/.claude`, `CLAUDE_CONFIG_DIR` unset)

## Status Line (`claude-statusline.sh`)

Reads `oauthAccount.emailAddress` and `oauthAccount.organizationName` from the active `.claude.json` (`$CLAUDE_CONFIG_DIR/.claude.json` when set, otherwise `~/.claude.json`) and combines them with the session JSON passed on `stdin` by Claude Code:

```text
[default] user@example.com (OrgName) | Opus | ctx 15%
```

Set `NO_COLOR=1` to disable ANSI color escapes.

## Isolation & Security Model

- **Default profile stays untouched**: `default` leaves `CLAUDE_CONFIG_DIR` unset so `~/.claude` and `~/.claude.json` behave identically to stock `claude`.
- **Private profile directories**: extra directories are created with mode `700`.
- **No token reading**: `ccenv` and `claude-statusline.sh` never read `.credentials.json` contents or OAuth tokens—only public account metadata in `.claude.json` (`emailAddress`, `organizationName`).
- **Clean environment**: `ccenv` unsets `ANTHROPIC_API_KEY`, `ANTHROPIC_AUTH_TOKEN`, `CLAUDE_CODE_OAUTH_TOKEN`, and cloud-provider flags before launching `claude`.

## Platform Notes (Linux & macOS)

- On **Linux**, Claude Code stores OAuth credentials in `$CLAUDE_CONFIG_DIR/.credentials.json` (or `~/.claude/.credentials.json`).
- On **macOS**, Claude Code keys its Keychain entry by `CLAUDE_CONFIG_DIR`, so keeping `default` with `CLAUDE_CONFIG_DIR` unset preserves the standard Keychain entry while each named profile gets its own isolated Keychain item.

## Testing

```bash
bash tests/test_ccenv.sh
```

## Uninstalling

From a clone:

```bash
./uninstall.sh
```

Or without cloning:

```bash
curl -fsSL https://raw.githubusercontent.com/IvelOt/ccenv/main/uninstall.sh | bash
```

Account directories (`~/.claude` and `~/.claude-accounts`) are never deleted by `uninstall.sh`.

## License

[MIT](LICENSE)
