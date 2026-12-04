# Changelog

## Unreleased

- `install.sh` can now be piped from GitHub: `curl -fsSL .../install.sh | bash`, with `--ref`, `CCENV_REF`, and `CCENV_BASE_URL` support, `curl`/`wget` fallback, payload validation, and `mktemp` staging cleaned by a single `EXIT` trap.
- Added OS detection to `install.sh`: Linux and macOS are supported; Windows (Git Bash/MSYS2/Cygwin) and unknown platforms exit with a clear error.
- macOS portability audit across all shell scripts (Bash 3.2, BSD `mktemp`/`install`).
- README documents the curl installer, supported platforms, and Windows status.
- Test suite covers local/remote install modes, OS detection, trap safety, and invalid payload rejection.

## 0.1.0 - 2026-12-03

- Initial release of `ccenv` and `claude-statusline.sh`.
- Native multi-account isolation via `CLAUDE_CONFIG_DIR` (`~/.claude-accounts/<profile>`), leaving `~/.claude` intact as `default`.
- Bilingual CLI (`en` / `pt`) with interactive `ccenv lang` menu, `uv`-style categorized `--help`, and `pyenv`-style `local` / `global` / `*` active marker.
- Competing credential environment shedding (`ANTHROPIC_API_KEY`, `ANTHROPIC_AUTH_TOKEN`, `CLAUDE_CODE_OAUTH_TOKEN`, and cloud-provider flags).
- Portable `\x1f` JSON parsing, `NO_COLOR` support, `version` flag, `install.sh` / `uninstall.sh`, automated test suite (`tests/test_ccenv.sh`), and GitHub Actions CI.
