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

# build_app <debug|release> <OdyLive|OdyStub> prints the executable's path.
build_app() {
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
  nm -gU "$framework" | grep -q " _ODYCoreMain$" || die "the Chromium framework has no ODYCoreMain; run scripts/build.sh"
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
