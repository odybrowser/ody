#!/usr/bin/env bash
# Package the app on the Chromium build as a disk image for other Macs.
set -euo pipefail
: "${CHROMIUM_OUT:=out/Official}"
# shellcheck source=lib/chromium.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/chromium.sh"
# shellcheck source=lib/bundle.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/bundle.sh"

# shellcheck source=lib/update.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/update.sh"

developer_id=false
if [[ "${1:-}" == --developer-id ]]; then
  developer_id=true
  shift
fi
case "${1:-}" in
  -h|--help|'')
    cat <<'HELP'
Usage: scripts/package.sh [--developer-id] <version> [build]

Build the Swift app for release, assemble Ody.app around the official Chromium build (scripts/build.sh --official)
and write .build/dist/Ody-<version>.dmg. The version is Ody's own, such as 0.1.0. The build number is what an update
is compared by; it is the commit count unless given.
By default the image is ad-hoc signed for local use. --developer-id builds the signed input for release.sh
in .build/dist/signed-<version>-<build>/input. It leaves the archive and feed until after notarization.

The build checks the feed for newer builds, and the update that brings other builds to this one is written too:
.build/dist/Ody-<version>-<build>.zip and its feed, .build/dist/updates.xml. Signing that update needs the private
half of the update key; on a Mac without it, set ODY_UPDATE_PUBLIC_KEY to nothing to package without the updater.

Environment:
  CHROMIUM_OUT           The Chromium build to package. Default: out/Official; out/Release is the development build.
  ODY_UPDATE_PUBLIC_KEY  The public EdDSA key updates are verified with. Default: Ody's release key. Empty: the
                         build has no updater.
  ODY_UPDATE_KEY_FILE    The private key's file, to sign the update with. Default: the key in the login keychain.
  ODY_UPDATE_FEED_URL    The feed the build checks. Default: https://odybrowser.com/updates.xml
  ODY_GOOGLE_CALENDAR_CLIENT
                         The JSON of the Google Desktop app OAuth client that the Google and Notion Calendar
                         previews connect with, put in the bundle. Default: .local/GoogleCalendarClient.json;
                         without that file, or set to nothing, the build has none.
  ODY_ANALYTICS_ENDPOINT Set to https://metrics.odybrowser.com/v1/events, a --developer-id build sends usage data
                         there. No other address is accepted. Default: none, and the build sends no usage data.
                         Any other build ignores it.
HELP
    exit 0
    ;;
esac
[[ $# -le 2 ]] || die "too many arguments; use --help"
app_version="$1"
[[ "$app_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "the version must look like 0.1.0"
build_number="${2:-$(git -C "$repo_root" rev-list --count HEAD)}"
[[ "$build_number" =~ ^[0-9]+$ ]] || die "the build must be a number"
[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] || die "this setup currently supports Apple silicon Macs"
[[ -d "$chromium_app" ]] ||
  die "no $chromium_app; run scripts/build.sh --official, or set CHROMIUM_OUT=out/Release for the development build"

output="$repo_root/.build/dist"
if "$developer_id"; then
  output="$output/signed-$app_version-$build_number/input"
  signing_identity="$(security find-identity -v -p codesigning |
    awk '/"Developer ID Application: .* \(U6U7U5CXA5\)"/ {print $2}')"
  [[ "$signing_identity" =~ ^[a-fA-F0-9]{40}$ ]] || die "expected one Developer ID Application identity for U6U7U5CXA5"
fi
stage="$output/Ody"
bundle="$stage/Ody.app"
image="$output/Ody-$app_version.dmg"
# As Arc's feed at releases.arc.net/updates.xml and its Arc-<version>-<build>.zip archives.
feed_url="${ODY_UPDATE_FEED_URL:-https://odybrowser.com/updates.xml}"
archive="$output/Ody-$app_version-$build_number.zip"
feed="$output/updates.xml"

log "building the app"
executable="$(build_app release OdyLive)"
rm -rf "$stage" "$image" "$output/plain.dmg" "$archive" "$feed"
mkdir -p "$stage"
assemble_live_bundle "$executable" "$bundle"
finish_bundle "$executable" "$bundle"
plist="$bundle/Contents/Info.plist"
plutil -replace CFBundleShortVersionString -string "$app_version" "$plist"
plutil -replace CFBundleVersion -string "$build_number" "$plist"
if [[ -n "$public_key" ]]; then
  # Arc's updater keys and values: Sparkle checks every eight hours and downloads what it finds without asking.
  plutil -replace SUFeedURL -string "$feed_url" "$plist"
  plutil -replace SUPublicEDKey -string "$public_key" "$plist"
  plutil -replace SUEnableAutomaticChecks -bool true "$plist"
  plutil -replace SUAutomaticallyUpdate -bool true "$plist"
  plutil -replace SUScheduledCheckInterval -integer 28800 "$plist"
else
  log "ODY_UPDATE_PUBLIC_KEY is empty: this build will not update itself"
fi
if "$developer_id" && [[ -n "${ODY_ANALYTICS_ENDPOINT:-}" ]]; then
  [[ "$ODY_ANALYTICS_ENDPOINT" == https://metrics.odybrowser.com/v1/events ]] ||
    die "ODY_ANALYTICS_ENDPOINT must be https://metrics.odybrowser.com/v1/events: the app sends usage data nowhere else"
  plutil -replace OdyAnalyticsEndpoint -string "$ODY_ANALYTICS_ENDPOINT" "$plist"
  log "usage data: this build sends Minimal usage data to $ODY_ANALYTICS_ENDPOINT unless it is turned off"
else
  log "usage data: this build sends none"
fi

# Inside out, in the order of Chromium's sign_chrome.py: the build's linker signatures alone fail strict verification.
# Sparkle's parts go in the order its documentation signs them.
log "signing"
versioned="$bundle/Contents/Frameworks/Chromium Framework.framework/Versions/$version"
for code in "$versioned"/Libraries/*.dylib "$versioned"/Helpers/*; do
  case "$code" in
    *"GPU).app") sign --entitlements "$chromium_src/chrome/app/helper-gpu-entitlements.plist" "$code" ;;
    *"Renderer).app") sign --entitlements "$chromium_src/chrome/app/helper-renderer-entitlements.plist" "$code" ;;
    *) sign "$code" ;;
  esac
done
sign "$bundle/Contents/Frameworks/Chromium Framework.framework"
sparkle="$bundle/Contents/Frameworks/Sparkle.framework"
sign "$sparkle/Versions/B/XPCServices/Installer.xpc"
sign --preserve-metadata=entitlements "$sparkle/Versions/B/XPCServices/Downloader.xpc"
sign "$sparkle/Versions/B/Autoupdate"
sign "$sparkle/Versions/B/Updater.app"
sign "$sparkle"
if "$developer_id"; then
  sign --entitlements "$chromium_src/chrome/app/app-entitlements.plist" "$bundle"
else
  sign "$bundle"
fi

if ! "$developer_id" && [[ -n "$public_key" ]]; then
  log "writing $archive and $feed"
  ditto -c -k --sequesterRsrc --keepParent "$bundle" "$archive"
  write_update_feed "$archive" "$feed" "$app_version" "$build_number"
fi

# hdiutil create -srcfolder mounts its volume where Finder and Spotlight see it, and fails when the volume is still
# busy at unmount. hdiutil makehybrid needs no mount but adds Finder information that breaks the signature.
log "writing $image"
ln -s /Applications "$stage/Applications"
cp "$repo_root/scripts/dmg/background.png" "$stage/.background.png"
cp "$repo_root/ui/AppIcon.icns" "$stage/.VolumeIcon.icns"
plain="$output/plain.dmg"
volume="$output/volume"
trap 'hdiutil detach -quiet -force "$volume" 2>/dev/null || true; rm -f "$plain"' EXIT
megabytes="$(du -sm "$stage" | cut -f1)"
hdiutil create -quiet -size "$((megabytes + 50))m" -fs HFS+ -volname Ody "$plain"
hdiutil attach -quiet -nobrowse -mountpoint "$volume" "$plain"
ditto "$stage" "$volume"
SetFile -a C "$volume"
PYTHONPATH="$chromium_src/third_party/ds_store/src/src:$chromium_src/third_party/mac_alias/src/src" \
  python3 -B "$repo_root/scripts/dmg/layout.py" "$volume"
codesign --verify --deep --strict "$volume/Ody.app"
# The volume can stay busy for a moment after it is written and verified.
tries=0
until hdiutil detach -quiet "$volume" 2>/dev/null; do
  (( ++tries < 10 )) || die "the disk image's volume stayed busy; run the script again"
  sleep 2
done
hdiutil convert -quiet "$plain" -format ULMO -o "$image"
if "$developer_id"; then
  sign --identifier org.odybrowser.Ody.dmg "$image"
  codesign --verify --strict "$image"
  hdiutil verify -quiet "$image"
fi
log "done: $image ($(du -h "$image" | cut -f1))"
