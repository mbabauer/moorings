# Security policy

## Reporting a vulnerability

Please report security problems privately through GitHub's
[private vulnerability reporting](https://github.com/mbabauer/moorings/security/advisories/new)
rather than in a public issue. Include what you found, how to reproduce it, and
the version of Moorings and macOS.

You can expect an acknowledgement within a week. Fixes go into the next release,
and the advisory is published once the fix is out.

## Supported versions

Only the latest release gets security fixes.

## Scope

Moorings uses the macOS Accessibility API to read and move other apps' windows,
and stores saved layouts in `~/Library/Application Support/com.moorings.app/`.
It has no network code. Problems such as reading more than window positions and
titles, writing outside its own folder, or anything that widens what the
Accessibility grant exposes are in scope.

## Release builds

Release builds are currently ad-hoc signed and not notarized (see the
[README](README.md#install)). Each release lists the SHA-256 of its DMG; check
it before installing.
