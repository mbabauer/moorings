#!/usr/bin/env bash
# Builds a universal (arm64 + x86_64), ad-hoc signed Release Moorings.app and
# packages it as a drag-to-Applications DMG plus a SHA-256 file.
#
# Usage: scripts/release/package.sh <version> <build-number> <output-dir>
#   version       X.Y.Z (CFBundleShortVersionString allows only digits and dots)
#   build-number  a positive integer (CFBundleVersion)
#
# Needs xcodegen on PATH. Run from the repository root.
set -euo pipefail

version="${1:?usage: package.sh <version> <build-number> <output-dir>}"
build_number="${2:?usage: package.sh <version> <build-number> <output-dir>}"
output_dir="${3:?usage: package.sh <version> <build-number> <output-dir>}"

if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "package: version must be X.Y.Z, got '$version'" >&2
  exit 1
fi
if [[ ! "$build_number" =~ ^[1-9][0-9]*$ ]]; then
  echo "package: build number must be a positive integer, got '$build_number'" >&2
  exit 1
fi

derived_data=".build/ReleaseDerivedData"
app="$derived_data/Build/Products/Release/Moorings.app"
binary="$app/Contents/MacOS/Moorings"
dmg="$output_dir/Moorings-$version.dmg"

xcodegen generate --quiet

# Ad-hoc signing ("-") until there is a Developer ID certificate. The team from
# a developer's Config/Local.xcconfig is cleared so a local run signs the same
# way CI does. No base entitlements: they would add the debug-only
# get-task-allow entitlement to a release build.
xcodebuild build -project Moorings.xcodeproj -scheme Moorings -configuration Release \
  -derivedDataPath "$derived_data" -destination 'generic/platform=macOS' \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
  MARKETING_VERSION="$version" CURRENT_PROJECT_VERSION="$build_number" \
  -quiet

# Fail rather than ship a single-architecture or mislabeled build.
archs="$(lipo -archs "$binary")"
for arch in arm64 x86_64; do
  if [[ " $archs " != *" $arch "* ]]; then
    echo "package: $binary is missing $arch (has: $archs)" >&2
    exit 1
  fi
done
shipped_version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")"
if [[ "$shipped_version" != "$version" ]]; then
  echo "package: Info.plist has version '$shipped_version', expected '$version'" >&2
  exit 1
fi
codesign --verify --strict --verbose=1 "$app"
if ! codesign --display --verbose=1 "$app" 2>&1 | grep -q "flags=.*runtime"; then
  echo "package: $app is not signed with the Hardened Runtime" >&2
  exit 1
fi

staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
ditto "$app" "$staging/Moorings.app"
ln -s /Applications "$staging/Applications"

mkdir -p "$output_dir"
hdiutil create -volname "Moorings $version" -srcfolder "$staging" \
  -fs HFS+ -format UDZO -ov "$dmg" -quiet
(cd "$output_dir" && shasum -a 256 "$(basename "$dmg")" > "$(basename "$dmg").sha256")

echo "$dmg"
