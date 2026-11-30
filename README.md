# Moorings

A macOS menu-bar utility that remembers where your windows belong.

Moorings detects which displays are connected, matches the setup against your saved profiles, and automatically restores each app's window to its correct position and size. A real-time colored border overlay on each tracked window shows its placement status at a glance.

> **Status**: Early development. The MVP works — save a layout in setup mode and have it restored on display changes — but expect rough edges.

## Requirements

- macOS 13 Ventura or later
- Accessibility permission (requested from the menu)
- Distributed outside the Mac App Store (App Sandbox is incompatible with the Accessibility API)

## Features

Done:

- Per-display-configuration window layout profiles
- Setup mode: a border and lock badge on every visible window; entering setup puts locked windows back in their saved spots, and leaving it saves each locked window's display, position and size to the profile for the current display configuration
- Restore: saved window positions are reapplied when the display configuration changes, at launch (can be turned off in Options), and on demand
- Menu-bar actions: Accessibility status and grant, Enter/Exit Setup Mode, Restore Windows Now, Options, Quit
- Options window (menu-bar "Options…", ⌘,): Restore windows when Moorings starts

Planned:

- Real-time per-window status overlay outside setup mode (amber = present but not locked, red = should be running but not placed, green = placed; colors are configurable)
- Live status summary in the menu
- Launching missing apps, and better handling of apps with many windows
- JSON profile import/export

### MVP flow

Choose "Open Accessibility Settings…" from the menu and grant access. Choose "Enter Setup Mode", click a badge to lock each window you want remembered, then choose "Exit Setup Mode (Save)". Saved windows are restored on display changes and at launch; "Restore Windows Now" does it on demand. To skip the launch restore, turn off "Restore windows when Moorings starts" in Options.

### Privacy

Moorings has no network code and needs no Screen Recording permission. Layouts are stored locally in `~/Library/Application Support/<bundle id>/profiles.json`. When an app has more than one window, the saved rule includes the locked window's title (as a pattern) to tell them apart, so window titles, such as document names, can end up in that file.

## Building

The `.xcodeproj` is generated from [`project.yml`](project.yml) via
[XcodeGen](https://github.com/yonaskolb/XcodeGen) and is **not** committed —
`project.yml` is the source of truth.

```bash
# One-time setup
brew install xcodegen

# Generate (or regenerate, after editing project.yml or adding/removing files)
xcodegen generate

# Open in Xcode
open Moorings.xcodeproj

# Or build and test from the command line
xcodebuild -project Moorings.xcodeproj -scheme Moorings -configuration Debug \
  -derivedDataPath .build/DerivedData -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild test -project Moorings.xcodeproj -scheme Moorings \
  -derivedDataPath .build/DerivedData -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO
```

The full command list — single test class, the separately signed
`MooringsUITests` scheme, and the SwiftFormat/SwiftLint checks every commit
must pass — is in [`AGENTS.md`](AGENTS.md#commands).

To run the app with Accessibility permission, copy
`Config/Local.xcconfig.example` to `Config/Local.xcconfig` (gitignored), set
your `DEVELOPMENT_TEAM` (a free personal team works), and run from Xcode.
macOS ties the Accessibility grant to the code signature. An ad-hoc or unsigned
build gets a new signature on every rebuild, so the grant stops applying even
though the switch in System Settings still shows on. The command-line builds
above use their own `.build/DerivedData` so they never overwrite the signed
app Xcode builds.

`com.moorings.app` is a placeholder bundle identifier — update the
`bundleIdPrefix` / `PRODUCT_BUNDLE_IDENTIFIER` values in `project.yml` before
distributing a build.

## Contributing

Contributions are welcome. Please read [`AGENTS.md`](AGENTS.md) before opening a PR — it covers the project architecture, coding conventions, TDD workflow, and commit format.

## License

MIT — see [`LICENSE`](LICENSE).
