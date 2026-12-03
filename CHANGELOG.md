# Changelog

## 0.1.0 - 2026-12-03

- Initial release of `ccenv` and `claude-statusline.sh`.
- Native multi-account isolation via `CLAUDE_CONFIG_DIR` (`~/.claude-accounts/<profile>`), leaving `~/.claude` intact as `default`.
- Bilingual CLI (`en` / `pt`) with interactive `ccenv lang` menu, `uv`-style categorized `--help`, and `pyenv`-style `local` / `global` / `*` active marker.
- Competing credential environment shedding (`ANTHROPIC_API_KEY`, `ANTHROPIC_AUTH_TOKEN`, `CLAUDE_CODE_OAUTH_TOKEN`, and cloud-provider flags).
- Portable `\x1f` JSON parsing, `NO_COLOR` support, `version` flag, `install.sh` / `uninstall.sh`, automated test suite (`tests/test_ccenv.sh`), and GitHub Actions CI.
