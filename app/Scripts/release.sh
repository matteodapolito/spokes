#!/bin/sh
# Builds a release of Spokes: archive, Developer ID export, a signed DMG, notarisation,
# stapling, and the EdDSA signature Sparkle checks before installing an update. Used by the
# release and test build workflows, and runnable on the release Mac.
#
# Needs:
#   app/Config/Local.xcconfig   SPOKES_TEAM_ID = <team id>
#   a "Developer ID Application" identity of that team in the keychain. The script signs only
#   with that exact certificate and checks the result, never with another team's identity.
#   NOTARY_KEY_PATH, NOTARY_KEY_ID, NOTARY_ISSUER_ID   an App Store Connect API key (.p8)
#   SPARKLE_PRIVATE_KEY_PATH   the update signing key, exported with generate_keys -x
#
# Usage: app/Scripts/release.sh <version>   e.g. 1.0.0 or 1.0.0-beta.1; the part before any
# "-beta" must match MARKETING_VERSION.
# Writes app/build/release/Spokes-<version>.dmg, its .sha256, and Spokes-<version>.update.json
# with what the appcast needs (scripts/appcast.py).
set -eu

version="${1:?usage: release.sh <version>}"
app_dir="$(cd "$(dirname "$0")/.." && pwd)"
out="$app_dir/build/release"
archive="$out/Spokes.xcarchive"
dmg="$out/Spokes-$version.dmg"
# Outside $out so it survives between builds; Sparkle's tools come with the package.
packages="$app_dir/build/SourcePackages"

: "${NOTARY_KEY_PATH:?set NOTARY_KEY_PATH to the App Store Connect API key (.p8)}"
: "${NOTARY_KEY_ID:?set NOTARY_KEY_ID}"
: "${NOTARY_ISSUER_ID:?set NOTARY_ISSUER_ID}"
: "${SPARKLE_PRIVATE_KEY_PATH:?set SPARKLE_PRIVATE_KEY_PATH to the update signing key}"

cd "$app_dir"
xcodegen generate --quiet

settings="$(xcodebuild -project Spokes.xcodeproj -scheme Spokes -configuration Release \
    -clonedSourcePackagesDirPath "$packages" -showBuildSettings 2>/dev/null)"
setting() { printf '%s\n' "$settings" | awk -v key="$1" '$1 == key { print $3; exit }'; }

marketing_version="$(setting MARKETING_VERSION)"
team="$(setting SPOKES_TEAM_ID)"
minimum_system="$(setting MACOSX_DEPLOYMENT_TARGET)"
if [ "$marketing_version" != "${version%%-*}" ]; then
    echo "error: releasing $version, but MARKETING_VERSION in project.yml is $marketing_version." >&2
    exit 1
fi
if [ -z "$team" ]; then
    echo "error: SPOKES_TEAM_ID is empty. Set it in app/Config/Local.xcconfig." >&2
    exit 1
fi
# The Developer ID certificate of SPOKES_TEAM_ID, by its SHA-1, so no other team's identity on
# this Mac can be picked by name.
identity="$(security find-identity -v -p codesigning |
    awk -v team="($team)\"" '/"Developer ID Application: / && index($0, team) { print $2; exit }')"
if [ -z "$identity" ]; then
    echo "error: no Developer ID Application certificate of team $team in the keychain." >&2
    exit 1
fi
if [ -z "$(setting SPARKLE_PUBLIC_KEY)" ]; then
    echo "error: SPARKLE_PUBLIC_KEY in project.yml is empty, so the app couldn't verify updates." >&2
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
    -clonedSourcePackagesDirPath "$packages" \
    CURRENT_PROJECT_VERSION="$build_number" \
    SPOKES_CODE_SIGN_STYLE=Manual SPOKES_CODE_SIGN_IDENTITY="$identity" \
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
    <string>$identity</string>
    <key>teamID</key>
    <string>$team</string>
</dict>
</plist>
PLIST

echo "Exporting with Developer ID"
xcodebuild -exportArchive -archivePath "$archive" -exportPath "$out/export" \
    -exportOptionsPlist "$out/ExportOptions.plist" -quiet

# The app, Sparkle.framework and its helpers must all carry our team's signature.
codesign --verify --deep --strict "$out/export/Spokes.app"
signed_team="$(codesign -dv "$out/export/Spokes.app" 2>&1 | awk -F= '/^TeamIdentifier=/ { print $2 }')"
if [ "$signed_team" != "$team" ]; then
    echo "error: the exported app is signed by team '$signed_team', not $team." >&2
    exit 1
fi

echo "Creating the disk image"
staging="$out/dmg"
mkdir -p "$staging"
ditto "$out/export/Spokes.app" "$staging/Spokes.app"
ln -s /Applications "$staging/Applications"
hdiutil create -volname "Spokes" -srcfolder "$staging" -fs APFS -format ULFO "$dmg" -quiet
codesign --sign "$identity" --timestamp "$dmg"

echo "Notarising (this takes a few minutes)"
xcrun notarytool submit "$dmg" \
    --key "$NOTARY_KEY_PATH" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER_ID" --wait
xcrun stapler staple "$dmg"

spctl --assess --type open --context context:primary-signature --verbose "$dmg"
shasum -a 256 "$dmg" | tee "$dmg.sha256"

echo "Signing the update"
# Prints: sparkle:edSignature="..." length="..."
signature="$("$packages/artifacts/sparkle/Sparkle/bin/sign_update" --ed-key-file "$SPARKLE_PRIVATE_KEY_PATH" "$dmg")"
ed_signature="$(printf '%s' "$signature" | sed -E 's/.*sparkle:edSignature="([^"]+)".*/\1/')"
length="$(printf '%s' "$signature" | sed -E 's/.*length="([0-9]+)".*/\1/')"
cat >"$out/Spokes-$version.update.json" <<JSON
{
  "version": "$version",
  "build": "$build_number",
  "minimumSystemVersion": "$minimum_system",
  "edSignature": "$ed_signature",
  "length": $length
}
JSON
echo "Done: $dmg"
