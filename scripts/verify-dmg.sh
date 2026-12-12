#!/bin/bash
# Verify the local package without starting the app or changing login and input settings.
set -euo pipefail

fail() {
    echo "LockInput verification failed: $*" >&2
    exit 1
}

if (( $# < 1 || $# > 2 )); then
    echo "Usage: $0 package.dmg [path/to/lockinput.app]" >&2
    exit 2
fi
image=$1
[[ -f "$image" ]] || fail "Missing disk image"
hdiutil verify "$image" >/dev/null

work=$(mktemp -d "${TMPDIR:-/tmp}/LockInput-verify.XXXXXX")
volume="$work/volume"
cleanup() {
    local result=$?
    if [[ -d "$volume" && "$(stat -f %d "$volume")" != "$(stat -f %d "$work")" ]]; then
        diskutil eject "$volume" >/dev/null || hdiutil detach "$volume" >/dev/null || result=1
    fi
    if [[ -d "$volume" ]]; then rmdir "$volume" || result=1; fi
    rmdir "$work" || result=1
    exit "$result"
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP

if diskutil image attach --help >/dev/null 2>&1; then
    diskutil image attach --readOnly --nobrowse --mountPoint "$volume" "$image" >/dev/null
else
    hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$volume" "$image" >/dev/null
fi

app="$volume/lockinput.app"
plist="$app/Contents/Info.plist"
binary="$app/Contents/MacOS/lockinput"
[[ "$(readlink "$volume/Applications")" == /Applications ]] || fail "Invalid Applications link"
[[ -x "$binary" ]] || fail "Missing executable"
[[ "$(plutil -extract CFBundleIdentifier raw -o - "$plist")" == com.cloudwings.lockinput ]] || fail "Bundle ID"
[[ "$(plutil -extract LSUIElement raw -o - "$plist")" == true ]] || fail "Menu bar metadata"
[[ -s "$app/Contents/Resources/AppIcon.icns" ]] || fail "Missing icon"
[[ ! -e "$app/Contents/Resources/Info.plist" ]] || fail "Duplicate Info.plist"

for language in en zh-Hans de fr ja; do
    strings="$app/Contents/Resources/$language.lproj/Localizable.strings"
    plutil -lint "$strings" >/dev/null || fail "Invalid or missing localization: $language"
done

archs=$(xcrun lipo -archs "$binary")
[[ " $archs " == *" arm64 "* && " $archs " == *" x86_64 "* ]] || fail "Expected a universal build"
commands=$(xcrun otool -arch all -l "$binary")
[[ "$commands" != *"__llvm_prf_"* ]] || fail "Release contains coverage instrumentation"
if LC_ALL=C grep -aqE '/(Users|private/var/folders|var/folders)/[^/]+/.*(Objects-normal|Intermediates.noindex)/' "$binary"; then
    fail "Release contains local Xcode build paths"
fi
codesign --verify --strict --all-architectures --deep "$app"
if (( $# == 2 )); then
    [[ -d "$2" ]] || fail "Missing reference app"
    diff -qr "$2" "$app" || fail "Packaged app differs from build output"
fi

version=$(plutil -extract CFBundleShortVersionString raw -o - "$plist")
build=$(plutil -extract CFBundleVersion raw -o - "$plist")
echo "LockInput $version ($build) passed local integrity checks for $archs."
echo "Check Developer ID distribution and notarization separately."
shasum -a 256 "$image"
