#!/bin/sh
# Builds a release of Spokes: archive, Developer ID export, a signed DMG, notarisation and
# stapling. Used by .github/workflows/release.yml and runnable on the release Mac.
#
# Needs:
#   app/Config/Local.xcconfig   SPOKES_TEAM_ID = <team id>
#   a "Developer ID Application" identity for that team in the keychain
#   NOTARY_KEY_PATH, NOTARY_KEY_ID, NOTARY_ISSUER_ID   an App Store Connect API key (.p8)
#
# Usage: app/Scripts/release.sh <version>   e.g. 1.0.0 or 1.0.0-beta.1; the part before any
# "-beta" must match MARKETING_VERSION.
# Writes app/build/release/Spokes-<version>.dmg.
set -eu

version="${1:?usage: release.sh <version>}"
app_dir="$(cd "$(dirname "$0")/.." && pwd)"
out="$app_dir/build/release"
archive="$out/Spokes.xcarchive"
dmg="$out/Spokes-$version.dmg"

: "${NOTARY_KEY_PATH:?set NOTARY_KEY_PATH to the App Store Connect API key (.p8)}"
: "${NOTARY_KEY_ID:?set NOTARY_KEY_ID}"
: "${NOTARY_ISSUER_ID:?set NOTARY_ISSUER_ID}"

cd "$app_dir"
xcodegen generate --quiet

settings="$(xcodebuild -project Spokes.xcodeproj -scheme Spokes -configuration Release -showBuildSettings 2>/dev/null)"
setting() { printf '%s\n' "$settings" | awk -v key="$1" '$1 == key { print $3; exit }'; }

marketing_version="$(setting MARKETING_VERSION)"
team="$(setting SPOKES_TEAM_ID)"
if [ "$marketing_version" != "${version%%-*}" ]; then
    echo "error: releasing $version, but MARKETING_VERSION in project.yml is $marketing_version." >&2
    exit 1
fi
if [ -z "$team" ]; then
    echo "error: SPOKES_TEAM_ID is empty. Set it in app/Config/Local.xcconfig." >&2
    exit 1
fi

# Build numbers only ever grow, which Sparkle relies on: the commit count is enough.
build_number="$(git rev-list --count HEAD)"

rm -rf "$out"
mkdir -p "$out"

echo "Archiving Spokes $version ($build_number)"
xcodebuild archive \
    -project Spokes.xcodeproj -scheme Spokes -configuration Release \
    -destination 'generic/platform=macOS' -archivePath "$archive" \
    CURRENT_PROJECT_VERSION="$build_number" \
    SPOKES_CODE_SIGN_STYLE=Manual SPOKES_CODE_SIGN_IDENTITY="Developer ID Application" \
    -quiet

cat >"$out/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key>
    <string>developer-id</string>
    <key>signingStyle</key>
    <string>manual</string>
    <key>signingCertificate</key>
    <string>Developer ID Application</string>
    <key>teamID</key>
    <string>$team</string>
</dict>
</plist>
PLIST

echo "Exporting with Developer ID"
xcodebuild -exportArchive -archivePath "$archive" -exportPath "$out/export" \
    -exportOptionsPlist "$out/ExportOptions.plist" -quiet

echo "Creating the disk image"
staging="$out/dmg"
mkdir -p "$staging"
ditto "$out/export/Spokes.app" "$staging/Spokes.app"
ln -s /Applications "$staging/Applications"
hdiutil create -volname "Spokes" -srcfolder "$staging" -fs APFS -format ULFO "$dmg" -quiet
codesign --sign "Developer ID Application" --timestamp "$dmg"

echo "Notarising (this takes a few minutes)"
xcrun notarytool submit "$dmg" \
    --key "$NOTARY_KEY_PATH" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER_ID" --wait
xcrun stapler staple "$dmg"

spctl --assess --type open --context context:primary-signature --verbose "$dmg"
shasum -a 256 "$dmg" | tee "$dmg.sha256"
echo "Done: $dmg"
