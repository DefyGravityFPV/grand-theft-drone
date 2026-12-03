# Grand Theft Drone contributor instructions

Start with [CONTRIBUTING.md](CONTRIBUTING.md) for setup, the first gameplay change, and the Git workflow. [PLAY.md](docs/PLAY.md) explains the controls and how to reach a feature in play. [ARCADE.md](docs/ARCADE.md) covers the cabinet API and its versioned producer sources.

- Keep changes focused. Start from the source in `src/`, `maps/`, `desktop/`, or `tools/`. Keep generated builds, saves and diagnostics in disposable local folders. Share the Windows player ZIP so the executable and its supporting files travel together.
- Preserve save and mission IDs, default controls, and localization keys and placeholders. Check loading and saving an existing slot if state changes. Use fictional character descriptions and original art, and record the source and license for contributed assets.
- Test the affected feature through its normal player entry point. Run the relevant suites during development and the isolated packaged playtest before proposing a change. Report the steps, results and any physical radio coverage separately from modeled EdgeTX results. Follow the [pull request template](.github/pull_request_template.md).
- Stage only the files for your change and review the staged diff. Keep credentials, personal information, raw support logs, local assistant state and unreviewed reference material out of public commits. Preserve the original game credit and license notices. [License](LICENSE)
