#!/usr/bin/env bash
# Installs the exact XcodeGen, SwiftFormat and SwiftLint versions CI uses into
# a tools directory and prints the directories to add to PATH. Pinned and
# checksum-verified so a new upstream release can never change lint results or
# the generated project between two runs of the same commit.
#
# Usage: scripts/ci/install-tools.sh <tools-dir>
# Bump a version by updating its URL and SHA-256 together (the digest is shown
# on the release's asset list on GitHub).
set -euo pipefail

tools_dir="${1:?usage: install-tools.sh <tools-dir>}"
mkdir -p "$tools_dir"

fetch() {
  local name="$1" url="$2" sha256="$3"
  local archive="$tools_dir/$name.zip"
  curl --fail --silent --show-error --location --output "$archive" "$url"
  echo "$sha256  $archive" | shasum -a 256 --check --quiet
  mkdir -p "$tools_dir/$name"
  unzip -q -o "$archive" -d "$tools_dir/$name"
  rm "$archive"
}

fetch xcodegen \
  "https://github.com/yonaskolb/XcodeGen/releases/download/2.46.0/xcodegen.zip" \
  4d9e34b62172d645eed6457cac13fc222569974098ef4ee9c3368bedf0196806
fetch swiftformat \
  "https://github.com/nicklockwood/SwiftFormat/releases/download/0.64.7/swiftformat.zip" \
  e82e224325cbd3403fc7b68caf6c917926dc106de3af875fca4b87e3c4634038
fetch swiftlint \
  "https://github.com/realm/SwiftLint/releases/download/0.65.1/portable_swiftlint.zip" \
  c1e429b0599cf1b516f369a2d9ec04eaf0e436f3c12b637df8851fa52ff694d0

# XcodeGen's binary loads presets from its sibling share/ folder, so it runs
# from the unpacked tree rather than being copied out.
chmod +x "$tools_dir/xcodegen/xcodegen/bin/xcodegen" "$tools_dir/swiftformat/swiftformat" \
  "$tools_dir/swiftlint/swiftlint"
echo "$tools_dir/xcodegen/xcodegen/bin"
echo "$tools_dir/swiftformat"
echo "$tools_dir/swiftlint"
