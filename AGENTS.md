# Moorings — Agent Directive

Moorings is a macOS 13+ menu-bar utility (non-sandboxed, Developer ID distributed) that detects the display configuration, matches it to a saved profile, restores each app's window placement, and draws a colored border overlay on each tracked window: **A** amber = present but not locked, **B** red = app should be running but its window isn't placed, **C** green = correctly placed. These are the defaults in `AppPreferences`; users can change them.

Claude Code users: Claude-specific notes are in `CLAUDE.md`.

## Commands

The `.xcodeproj` is generated from `project.yml` and gitignored — regenerate after editing `project.yml` or adding/removing files.

Command-line builds use `-derivedDataPath .build/DerivedData` so they never overwrite the signed app Xcode builds for manual runs; an overwritten, unsigned app loses its Accessibility grant. The signing team comes from the gitignored `Config/Local.xcconfig` (see `Config/Local.xcconfig.example`).

```bash
xcodegen generate

# Build
xcodebuild -project Moorings.xcodeproj -scheme Moorings -configuration Debug \
  -derivedDataPath .build/DerivedData -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build

# Full test suite (coverage is enabled in the scheme)
xcodebuild test -project Moorings.xcodeproj -scheme Moorings \
  -derivedDataPath .build/DerivedData -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO

# One test class — use this while iterating
xcodebuild test -project Moorings.xcodeproj -scheme Moorings \
  -derivedDataPath .build/DerivedData -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO \
  -only-testing:MooringsTests/<ClassName>Tests

# UI tests live in their own scheme: the XCUITest runner must be signed,
# so this one cannot run with CODE_SIGNING_ALLOWED=NO
xcodebuild test -project Moorings.xcodeproj -scheme MooringsUITests \
  -destination 'platform=macOS'

# Lint / format — both must pass with no violations before a commit
swiftformat .                # format (writes files)
swiftformat --lint .         # check only
swiftlint lint --strict

# Universal, ad-hoc signed release DMG (what the release workflow runs)
scripts/release/package.sh <X.Y.Z> <build-number> dist

# Pre-commit secret scan (needs `brew install gitleaks`), once per clone
git config core.hooksPath scripts/git-hooks
```

CI (`.github/workflows/ci.yml`) runs the linters, the unit tests, the DMG packaging and a gitleaks scan on every pull request, with tool versions pinned in `scripts/ci/install-tools.sh`. Pushing a `vX.Y.Z` tag on `main` runs `.github/workflows/release.yml`, which creates a draft GitHub Release.

## Issue tracking

[GitHub Issues](https://github.com/mbabauer/moorings/issues). Reference an issue as `#<number>` in commits and pull requests; use `Fixes #<number>` in the pull request body when it resolves the issue. Comment on the issue with what was done and anything left over.

## Security — never commit credentials

No secret of any kind in a committed file: API keys and tokens, notarization or app-specific passwords, Developer ID keys or provisioning profiles, or URLs to private infrastructure.

Secrets live in environment variables or user-level tool configuration, never in the repository. If a task would require writing a credential into a source file, stop and tell the user. Never paste tokens or the contents of credential files into commits, pull request text, issue comments, or code comments.

If one is committed: rotate it first, then remove it from history (`git filter-repo`), and force-push only after the rotated credential is in place.

## Hard constraints

### Display identity
- `CGDirectDisplayID` is transient (resets on reboot) and is not used as a persistent key.
- Profile keys are `CGDisplayCreateUUIDFromDisplayID` + vendor/model/serial. UUID stability across reboots is community-observed, not Apple-guaranteed — design defensively.

### Accessibility API
- App Sandbox stays off; the app depends on the Accessibility API. (unconfirmed rationale: earlier research notes say Apple DTS confirmed the incompatibility; no link recorded.)
- Every AX call path is gated by `AXIsProcessTrusted()` and is a no-op when false.
- Geometry set sequence: size → position → re-assert size. Never position-only.
- Overlay lag during an active drag is expected. (unconfirmed: earlier research notes say `AXObserver` notifications fire at the end of a drag/resize; no link recorded.)

### Overlay windows
- `ignoresMouseEvents = true`, `isOpaque = false`, `backgroundColor = .clear`, `hasShadow = false`.
- Level `.floating` — not high enough to cover the menu bar or Dock. The setup lock badge sits one level higher (`.floating + 1`) so it stays clickable above the border windows.
- `collectionBehavior`: `.canJoinAllSpaces` + `.stationary`.

### Display reconfiguration callback
- The C callback cannot capture Swift closures: wrap context in a retained object passed via `userInfo`.
- Debounce display-change events ~300–500 ms before evaluating a profile.

### Permissions
- `NSAccessibilityUsageDescription` stays in `Info.plist`.
- Prompt via `AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt: true])`.
- No Screen Recording permission; read titles with `kAXTitleAttribute`, not `kCGWindowName`.

### Distribution
- Hardened Runtime on. Release builds are universal (arm64 + x86_64) DMGs.
- Until there is a Developer ID certificate, releases are ad-hoc signed and not notarized, so users re-grant Accessibility after each update. Once there is one: Developer ID Application signing, notarize with `notarytool`, staple before distributing.
- The bundle identifier `com.moorings.app` is fixed; changing it resets users' Accessibility grant, preferences and saved layouts.
- Notarization credentials go in the keychain (`xcrun notarytool store-credentials <profile>`) and are used with `--keychain-profile <profile>`; never pass `--password`, and never keep an API key file (`AuthKey_*.p8`) in the repository.

## Coding conventions

- `struct`/`enum` by default; `class` only for identity or shared mutable state.
- Functions < 50 lines, files < 800 lines, nesting ≤ 4.
- `async/await` for async work; Combine or `AsyncStream` for event streams. Strict concurrency is `complete` (`project.yml`).
- Small protocols (1–3 methods), defined at the call site. Platform APIs (AX, CoreGraphics, NSWorkspace) sit behind one so logic is testable.
- No force-unwrap without a documented invariant. `try?` only at genuine best-effort boundaries.

### Comments
- Explain *why*: a constraint, workaround, ordering requirement, platform quirk. Reference a GitHub issue (`// Refs #123`) only where it explains a non-obvious decision.
- `///` doc comments on protocol requirements and types whose contract isn't obvious from the signature — units, coordinate space, threading/actor expectations, what `nil`/`false` means. Not on code whose name already says it.
- No commented-out code, change-log comments, or comments restating the next line.

### Documentation
- `README.md` is updated in the same commit whenever requirements, features (planned → done), build/setup, or architecture change.
- A completed issue gets a comment recording what was done, the pull request, and any follow-ups.

## TDD

Every non-trivial behavior starts with a test.

1. **RED** — write a test for the requirement; run it; see it fail for the right reason (an assertion, not a build error or typo).
2. **GREEN** — write the minimum code to pass it. Do not change the test to make it pass.
3. **REFACTOR** — clean up with the tests green.

If logic is too coupled to a platform API to test first, extract the API behind a protocol, then write the test.

## Testing conventions

- XCTest only.
- `MooringsTests/<Area>/<ClassName>Tests.swift`, mirroring `Moorings/<Area>/`.
- Test names describe behavior: `test_<subject>_<condition>_<expectedResult>`.
- Mock AX and display services behind protocols; never call them from unit tests. No sleeps — use expectations or an injected clock.
- Coverage target 100% of meaningful behavior. Don't write tests that only execute trivial code (stored-property getters, one-line inits, `description`).
- `XCTSkipIf` for tests that need a real display or TCC permission.

## Git and commits

[Conventional Commits 1.0](https://www.conventionalcommits.org/en/v1.0.0/):

```
<type>(<optional scope>): <imperative subject, ≤ 72 chars>

<optional body: why, not what>

Refs #<issue>
```

- Types: `feat`, `fix`, `refactor`, `test`, `docs`, `chore`, `perf`, `ci`, `build`. Breaking changes: `!` after type/scope plus a `BREAKING CHANGE:` footer.
- Scopes: `display`, `ax`, `overlay`, `menubar`, `settings`, `storage`, `onboarding`, `app`.
- One logical change per commit; tests and implementation for a change go in the same commit.
- Branches: `<type>/<short-description>`.
- Never `--no-verify`.
- Changes reach main only through a pull request; nobody commits or pushes to main directly.

## Out of scope

- Moving windows between Spaces (requires disabling SIP)
- Removing window shadows via private APIs
- App Store / sandboxed distribution
- SwiftData (would raise the minimum to macOS 14; deferred to v2)
- Screen Recording permission (unless `kAXTitleAttribute` proves insufficient)
