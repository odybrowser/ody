# shellcheck shell=bash
# The credentials, Developer ID and Sparkle keys stay in the releasing Mac's Keychain.
checksum() { shasum -a 256 "$1" | cut -d' ' -f1; }

notarize() {
  local input="$1" work="$2" profile="${ODY_NOTARY_PROFILE:-ody-notary}" submission
  log "submitting $(basename "$input") to Apple"
  xcrun notarytool submit "$input" --keychain-profile "$profile" --output-format json > "$work/submission.json"
  submission="$(jq -er .id "$work/submission.json")"
  log "waiting for Apple ($submission)"
  xcrun notarytool wait "$submission" --keychain-profile "$profile" --timeout 1h ||
    log "checking Apple's log for $submission"
  xcrun notarytool log "$submission" --keychain-profile "$profile" "$work/notary-log.json"
  jq -e --arg id "$submission" --arg hash "$(checksum "$input")" \
    '.jobId == $id and .status == "Accepted" and .sha256 == $hash' "$work/notary-log.json" >/dev/null ||
    die "Apple did not accept this exact image. See $work/notary-log.json"
}

# Use the dispatched run ID for both jobs. Another release or a scheduled deploy can start concurrently.
run_workflow() {
  local repository="$1" workflow="$2" run
  shift 2
  run="$(gh api -H 'X-GitHub-Api-Version: 2026-03-10' "repos/$repository/actions/workflows/$workflow/dispatches" \
    -f ref=main "$@" | jq -er .workflow_run_id)" || return 1
  log "https://github.com/$repository/actions/runs/$run"
  gh run watch "$run" -R "$repository" --exit-status --interval 10 > /dev/null
}

# curl over HTTP/1.1: gh release upload stalls behind a proxy that inspects TLS.
upload_asset() {
  local file="$1" name="$2" type="$3" repo="$4" release="$5" result
  result="$(curl --http1.1 --fail --silent --show-error -H @- -H "Content-Type: $type" \
    --data-binary "@$file" "https://uploads.github.com/repos/$repo/releases/$release/assets?name=$name" \
    <<< "Authorization: Bearer $(gh auth token)")"
  jq -e --arg hash "sha256:$(checksum "$file")" 'select(.digest == $hash and .state == "uploaded") | .id' <<< "$result"
}

download_asset() {
  local file="$1" repo="$2" draft="$3" asset
  asset="$(jq -er --arg name "$(basename "$file")" '.assets[] | select(.name == $name and .state == "uploaded")' "$draft")"
  gh api -H 'Accept: application/octet-stream' "repos/$repo/releases/assets/$(jq -r .id <<< "$asset")" > "$file.part"
  [[ "$(jq -r .digest <<< "$asset")" == "sha256:$(checksum "$file.part")" ]] || die "download mismatch for $file"
  mv "$file.part" "$file"
}

verify_stapled_files() {
  local work="$1" image="$2" archive="$3" unpacked="$1/unpacked" file hash changes
  rm -rf "$unpacked"
  ditto -x -k "$archive" "$unpacked"
  hdiutil verify -quiet "$image"
  for file in "$image" "$unpacked/Ody.app"; do
    codesign --verify --deep --strict --all-architectures "$file"
    hash="$(codesign -dvvv "$file" 2>&1 | sed -n 's/^CDHash=//p')"
    jq -e --arg hash "$hash" 'any(.ticketContents[]; .cdhash == $hash)' "$work/notary-log.json" >/dev/null ||
      die "Apple's log does not cover $file"
  done
  # Compare files and symlinks without following Chromium's framework aliases. Only the ticket may be new.
  [[ -s "$unpacked/Ody.app/Contents/CodeResources" ]] || die "missing app ticket"
  changes="$(rsync -rlcni --delete --exclude=/Ody.app/Contents/CodeResources "$work/input/Ody/Ody.app" "$unpacked/")"
  [[ -z "$changes" ]] || die "app changed during stapling: $changes"
  spctl --assess --type execute -vv "$unpacked/Ody.app"
  spctl --assess --type open --context context:primary-signature -vv "$image"
}
