@AGENTS.md

---

# Claude Code notes

Notes for anyone working on Moorings with Claude Code. Maintainers may keep extra instructions in a gitignored `CLAUDE.local.md`; nothing here depends on it.

## Gotchas

- SourceKit/LSP errors right after `xcodegen generate` are stale-index noise; confirm with a real `xcodebuild` before acting on them.
- The app is the unit-test host. Launch-time restore and monitoring are skipped when `XCTestConfigurationFilePath` is set, so tests never move real windows or touch the real profile store; keep it that way.
- Building into Xcode's shared DerivedData replaces the signed app and drops its Accessibility grant; command-line builds use `-derivedDataPath .build/DerivedData` (see `AGENTS.md`).
- The `.xcodeproj` is gitignored, so a fresh clone or a new git worktree needs `xcodegen generate` before building.
