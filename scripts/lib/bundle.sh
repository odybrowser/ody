# shellcheck shell=bash
# Building the Swift app and assembling its bundle, for run.sh and package.sh. Source it after chromium.sh.

chromium_app="$chromium_src/$chromium_out/Chromium.app"

# Only the release packager sets a Developer ID. Local development stays ad hoc.
sign() {
  if [[ -n "$signing_identity" ]]; then
    codesign --force --timestamp --options runtime --sign "$signing_identity" "$@"
  else
    codesign --force --sign - "$@"
  fi
}
signing_identity=

core_header="$repo_root/core/objc/ODYCore.h"
link_stub="$repo_root/odk/Sources/ODYCore/Chromium Framework.tbd"

# What OdyLive may bind from the Chromium framework: the linker stub's list, which stands for the framework at link time.
stub_symbols() {
  sed -n 's/^ *- \(_[A-Za-z_$]*\)$/\1/p' "$link_stub" | sort
}

# A class the stub lacks fails the link and one it has without the header never binds, so they are kept equal.
check_link_stub() {
  local declared
  declared="$({
    echo _ODYCoreMain
    sed -n 's/^ODY_EXPORT NS_SWIFT_UI_ACTOR @interface \(ODY[A-Za-z]*\) .*/_OBJC_CLASS_$_\1/p' "$core_header"
  } | sort)"
  [[ "$declared" == "$(stub_symbols)" ]] ||
    die "${link_stub#"$repo_root"/} and ${core_header#"$repo_root"/} name different classes:
$(diff <(echo "$declared") <(stub_symbols) | sed -n 's/^</  only the header has/p; s/^>/  only the stub has/p')
List each ODY_EXPORT class of the header in the stub and in chromium/patches' framework.exports and framework.order"
}

# check_engine_exports <framework binary>: OdyLive binds these when it launches, so an engine built before a class
# was exported would only fail in dyld, after the bundle is made.
check_engine_exports() {
  local exported
  exported="$(nm -gU "$1" | awk '{ print $NF }' | grep -E '^_(ODYCoreMain$|OBJC_CLASS_\$_ODY)' | sort)"
  [[ "$exported" == "$(stub_symbols)" ]] ||
    die "the Chromium framework in $chromium_app was built from another core/ or chromium/patches:
$(diff <(stub_symbols) <(echo "$exported") | sed -n 's/^</  it lacks/p; s/^>/  it also exports/p')
Rebuild it with scripts/build.sh, or scripts/build.sh --official for out/Official"
}

# build_app <debug|release> <OdyLive|OdyStub> prints the executable's path.
build_app() {
  [[ "$2" != OdyLive ]] || check_link_stub
  # Without an explicit Darwin sysroot the linker records the deployment target as the SDK, selecting legacy AppKit controls.
  local sdk_path bin
  sdk_path="$(xcrun --sdk macosx --show-sdk-path)"
  local build=(swift build --package-path "$repo_root/ui" --scratch-path "$repo_root/.build/swift" -c "$1"
    --product "$2" -Xswiftc -Xclang-linker -Xswiftc "-isysroot$sdk_path")
  "${build[@]}" >&2
  bin="$("${build[@]}" --show-bin-path)"
  [[ -x "$bin/$2" ]] || die "swift build produced no $2 executable"
  printf '%s\n' "$bin/$2"
}

# assemble_live_bundle <executable> <bundle>
assemble_live_bundle() {
  local executable="$1" bundle="$2"
  [[ -d "$chromium_app" ]] || die "no $chromium_app; run scripts/build.sh"
  local framework="$chromium_app/Contents/Frameworks/Chromium Framework.framework/Chromium Framework"
  check_engine_exports "$framework"
  log "assembling $bundle around $chromium_app"
  ditto "$chromium_app" "$bundle"
  rm -f "$bundle/Contents/MacOS/Chromium"
  cp "$executable" "$bundle/Contents/MacOS/Ody"
  local plist="$bundle/Contents/Info.plist" key
  plutil -replace CFBundleExecutable -string Ody "$plist"
  plutil -replace CFBundleIdentifier -string org.odybrowser.Ody "$plist"
  plutil -replace CFBundleName -string Ody "$plist"
  plutil -replace CFBundleDisplayName -string Ody "$plist"
  plutil -remove CFBundleIconName "$plist"
  plutil -remove ASWebAuthenticationSessionWebBrowserSupportCapabilities "$plist"
  plutil -replace LSMinimumSystemVersion -string 14.0 "$plist"
  for key in NSLocationUsageDescription NSLocationWhenInUseUsageDescription NSLocationAlwaysUsageDescription \
    NSLocationAlwaysAndWhenInUseUsageDescription; do
    plutil -replace "$key" -string "Websites may use your location for features on their site." "$plist"
  done
  plutil -replace NSCameraUsageDescription -string "Websites may use your camera for features on their site." "$plist"
  plutil -replace NSMicrophoneUsageDescription -string "Websites may use your microphone for features on their site." \
    "$plist"
}

# finish_bundle <executable> <bundle>: what the live and stub bundles share.
finish_bundle() {
  local executable="$1" bundle="$2"
  cp "$repo_root/ui/AppIcon.icns" "$bundle/Contents/Resources/app.icns"
  plutil -replace CFBundleIconFile -string app.icns "$bundle/Contents/Info.plist"
  plutil -replace OdyOutlookClientID -string \
    "${ODY_OUTLOOK_CLIENT_ID-${OA_OUTLOOK_CLIENT_ID-c5787d3e-5f9c-49af-aace-4f653aed9a5b}}" "$bundle/Contents/Info.plist"
  # As Arc, whose Google client is part of the app. Ody's is a file kept outside the repository.
  local calendar_client="${ODY_GOOGLE_CALENDAR_CLIENT-$repo_root/.local/GoogleCalendarClient.json}"
  if [[ -n "${ODY_GOOGLE_CALENDAR_CLIENT:-}" || -f "$calendar_client" ]]; then
    local client_id
    client_id="$(plutil -extract installed.client_id raw -o - "$calendar_client" 2>/dev/null || true)"
    [[ "$client_id" == *.apps.googleusercontent.com ]] ||
      die "$calendar_client is not the JSON of a Google Desktop app OAuth client"
    install -m 644 "$calendar_client" "$bundle/Contents/Resources/GoogleCalendarClient.json"
  else
    log "no Google client for this build: the Calendar previews need one in the data directory"
  fi
  # SwiftPM leaves Sparkle.framework beside the executable, which looks for it here.
  mkdir -p "$bundle/Contents/Frameworks"
  ditto "$(dirname "$executable")/Sparkle.framework" "$bundle/Contents/Frameworks/Sparkle.framework"
  local resources
  for resources in Ody_Ody DomainParser_DomainParser; do
    ditto "$(dirname "$executable")/$resources.bundle" "$bundle/Contents/Resources/$resources.bundle"
  done
}
