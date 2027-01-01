#!/usr/bin/env bash
# Build and notarize on this Mac, staple on GitHub, then sign the update here.
set -euo pipefail
export CHROMIUM_OUT=out/Official
unset ODY_UPDATE_PUBLIC_KEY ODY_UPDATE_FEED_URL
# shellcheck source=lib/chromium.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/chromium.sh"
# shellcheck source=lib/update.sh
source "$repo_root/scripts/lib/update.sh"
# shellcheck source=lib/notarize.sh
source "$repo_root/scripts/lib/notarize.sh"

case "${1:-}" in
  -h|--help|'')
    cat <<'HELP'
Usage: scripts/release.sh [--test] <version>

Release a clean, pushed main, for example scripts/release.sh 1.0.1. Prepare the notes, build the official
engine and app, submit the signed disk image to Apple, staple on a GitHub Mac and sign the Sparkle update.
The release includes the production usage data endpoint. Only an explicit y publishes the verified draft
and deploys the website. Rerun to review a saved draft.

--test   Use a disposable draft with real notarization. Delete it after verification and never publish or deploy.

Requires the Developer ID and Sparkle keys, the ody-notary Keychain profile (override with ODY_NOTARY_PROFILE),
the Google Calendar client and gh access to odybrowser/ody and odybrowser/www.
HELP
    exit 0
    ;;
esac
rehearsal=false
if [[ "$1" == --test ]]; then
  rehearsal=true
  shift
fi
[[ $# -eq 1 ]] || die "supply one version; use --help"
app_version="$1"
[[ "$app_version" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]] || die "expected a version like 1.0.1"
for tool in gh jq curl rsync; do
  command -v "$tool" >/dev/null || die "$tool is missing"
done
repo=odybrowser/ody
site=odybrowser/www
feed_url=https://odybrowser.com/updates.xml
analytics_endpoint=https://metrics.odybrowser.com/v1/events
tag="v$app_version"

cd "$repo_root"
commit="$(git rev-parse HEAD)"
build_number="$(git rev-list --count "$commit")"
output="$repo_root/.build/dist"
work="$output/signed-$app_version-$build_number"
image="$work/Ody-$app_version.dmg"
archive="$work/Ody-$app_version-$build_number.zip"
feed="$work/updates.xml"
input="$work/input/Ody-$app_version.dmg"
marker="$chromium_src/$chromium_out/.ody-source"

check_main() {
  [[ "$(git branch --show-current)" == main && "$(git rev-parse HEAD)" == "$commit" &&
    -z "$(git status --porcelain)" ]] || die "release from a clean, unchanged main"
  [[ "$(git rev-parse origin/main)" == "$commit" ]] || die "main differs from origin/main; pull or push"
}
unchanged() {
  check_main
  if [[ "$(engine_source)" != "$(cat "$marker")" ]] || ! cmp -s chromium/args.official.gn "$chromium_src/$chromium_out/args.gn"; then
    die "the official engine changed during the release"
  fi
}

git fetch --quiet --tags origin
check_main
previous="$(gh api "repos/$repo/releases/latest" --jq .tag_name)"
jq -en --arg next "$app_version" --arg last "${previous#v}" \
  'def version: split(".") | map(tonumber); ($next | version) > ($last | version)' >/dev/null ||
  die "choose a newer version than $previous"
if ! git merge-base --is-ancestor "$previous" "$commit" || [[ "$build_number" -le "$(git rev-list --count "$previous")" ]]; then
  die "main must advance beyond $previous"
fi
! git show-ref --verify --quiet "refs/tags/$tag" || die "$tag already exists"
[[ -f "${ODY_GOOGLE_CALENDAR_CLIENT-$repo_root/.local/GoogleCalendarClient.json}" ]] ||
  die "no Google Desktop client at .local/GoogleCalendarClient.json"
mkdir -p "$work"
mkdir "$output/.release-lock" || die "release in progress or stale .build/dist/.release-lock"
trap 'rmdir "$output/.release-lock"' EXIT
release="$(gh api "repos/$repo/releases?per_page=100" --jq ".[] | select(.tag_name == \"$tag\") | .id")"
if [[ -n "$release" ]]; then
  [[ "$rehearsal" == false && "$release" == "$(cat "$work/ready-draft" 2>/dev/null)" ]] ||
    die "$tag already has a release or unfinished draft. Inspect it on GitHub before retrying."
fi

notes="$output/notes-$app_version.md"
if "$rehearsal"; then
  notes="$work/test-notes.md"
  echo "Disposable Ody $app_version verification draft. Do not publish." > "$notes"
elif [[ ! -f "$notes" ]]; then
  cat > "$notes" <<NOTES
<!--
Replace each TODO and close the editor. This comment is left out of the release.
Committed since $previous:
$(git log --format='  %s' "$previous..HEAD")
-->
Ody $app_version TODO, for Apple silicon Macs running macOS 14 or later.

## What’s new in $app_version

- TODO

## Install

Choose **Ody ▸ Check for Updates…** or quit Ody, open the disk image and drag Ody to Applications.
Replace the previous copy if prompted. Ody is signed with Developer ID and notarized by Apple.

[Feature inventory](https://github.com/$repo/blob/$tag/docs/features/README.md) · [All changes since ${previous#v}](https://github.com/$repo/compare/$previous...$tag)
NOTES
  ${VISUAL:-${EDITOR:-vi}} "$notes"
fi
body="$(sed '/^<!--$/,/^-->$/d' "$notes")"
[[ -n "$body" && "$body" != *TODO* ]] || die "finish $notes and run the script again"

read_draft() {
  gh api "repos/$repo/releases/$release" > "$work/draft.json"
  jq -e --arg tag "$tag" --arg commit "$commit" \
    '.draft and .tag_name == $tag and .target_commitish == $commit' "$work/draft.json" >/dev/null ||
    die "draft no longer matches $tag at $commit"
}

check_analytics() {
  [[ "$(plutil -extract OdyAnalyticsEndpoint raw -o - "$1/Contents/Info.plist")" == "$analytics_endpoint" ]] ||
    die "$1 is missing the production usage data endpoint"
}

check_assets() {
  local file
  check_analytics "$work/unpacked/Ody.app"
  read_draft
  jq -e --arg text "$release_notes" '(.assets | length) == 3 and .body == $text' "$work/draft.json" >/dev/null ||
    die "check the release notes and files in draft $release"
  for file in "$image" "$archive" "$feed"; do
    jq -e --arg name "$(basename "$file")" --arg digest "sha256:$(checksum "$file")" \
      'any(.assets[]; .name == $name and .state == "uploaded" and .digest == $digest)' "$work/draft.json" >/dev/null ||
      die "GitHub does not have the verified $(basename "$file")"
  done
}

if [[ -z "$release" ]]; then
  check_main
  log "checking Apple credentials and building the official engine"
  xcrun notarytool history --keychain-profile "${ODY_NOTARY_PROFILE:-ody-notary}" --output-format json >/dev/null
  scripts/build.sh --official
  unchanged
  ODY_ANALYTICS_ENDPOINT="$analytics_endpoint" scripts/package.sh --developer-id "$app_version" "$build_number"
  check_analytics "$work/input/Ody/Ody.app"
  unchanged

  # The next Chromium build overwrites its symbols. Archive only a matching dSYM.
  symbols="$chromium_src/$chromium_out/Chromium Framework.dSYM"
  framework="$work/input/Ody/Ody.app/Contents/Frameworks/Chromium Framework.framework/Chromium Framework"
  uuid="$(xcrun dwarfdump --uuid "$framework" | awk '{print $2}')"
  [[ -n "$uuid" && "$uuid" == "$(xcrun dwarfdump --uuid "$symbols" | awk '{print $2}')" ]] ||
    die "Chromium framework and symbols differ"
  if ! "$rehearsal"; then
    ditto "$symbols" "$output/symbols/$app_version-$build_number/Chromium Framework.dSYM"
  fi

  notarize "$input" "$work"
  unchanged
  log "creating a draft for GitHub to staple"
  release="$(gh api "repos/$repo/releases" -f tag_name="$tag" -f target_commitish="$commit" \
    -f name="Ody $app_version" -F draft=true -f body="$body" --jq .id)"
  log "draft $release"
  input_id="$(upload_asset "$input" input.dmg application/octet-stream "$repo" "$release")"
  run_workflow "$repo" staple.yml -f "inputs[draft]=$release" -f "inputs[sha256]=$(jq -er .sha256 "$work/notary-log.json")" ||
    die "stapling failed. Inspect draft $release and the GitHub run above"
  read_draft
  download_asset "$image" "$repo" "$work/draft.json"
  download_asset "$archive" "$repo" "$work/draft.json"
  verify_stapled_files "$work" "$image" "$archive"
  unchanged
  log "signing the stapled update with the existing Sparkle key"
  write_update_feed "$archive" "$feed" "$app_version" "$build_number"
  upload_asset "$feed" updates.xml application/xml "$repo" "$release" >/dev/null
  read_draft
  gh api -X DELETE "repos/$repo/releases/assets/$input_id" --silent
else
  log "checking saved draft $release"
  read_draft
  verify_stapled_files "$work" "$image" "$archive"
fi

release_notes="$body

SHA-256 for \`$(basename "$image")\`

\`$(checksum "$image")\`"
# GitHub can assign an untagged placeholder if the draft update omits tag_name.
gh api -X PATCH "repos/$repo/releases/$release" -f tag_name="$tag" -f target_commitish="$commit" \
  -F draft=true -f body="$release_notes" --silent
check_assets
unchanged
if "$rehearsal"; then
  gh api -X DELETE "repos/$repo/releases/$release" --silent
  log "rehearsal passed. Deleted draft $release. No publication or deployment."
  exit 0
fi
echo "$release" > "$work/ready-draft"
printf '\n%s\n\n' "$release_notes"
log "verified $tag ($build_number) from $commit. Files in $work"
read -r -p "Publish Ody $app_version ($build_number) for everyone? It can't be taken back. [y/N] " answer || answer=
if [[ "$answer" != [yY] ]]; then
  log "not published. Run scripts/release.sh $app_version again to review this draft"
  exit 0
fi

git fetch --quiet --tags origin
unchanged
[[ "$(gh api "repos/$repo/releases/latest" --jq .tag_name)" == "$previous" ]] || die "latest release changed"
! git show-ref --verify --quiet "refs/tags/$tag" || die "$tag already exists"
check_assets
url="$(gh api -X PATCH "repos/$repo/releases/$release" -f tag_name="$tag" -f target_commitish="$commit" \
  -F draft=false -f make_latest=true --jq .html_url)"
log "published $url"
[[ "$(gh api "repos/$repo/releases/latest" --jq .id)" == "$release" ]] || die "check the latest release before deploying"
cp "$image" "$archive" "$feed" "$output/"
log "deploying the website"
run_workflow "$site" deploy.yml ||
  die "release published. Retry the deploy with gh workflow run deploy.yml -R $site --ref main"
curl --fail --silent --show-error "$feed_url" | cmp -s - "$feed" ||
  die "release published and website deployed, but $feed_url differs from this release's feed"
log "done: $feed_url offers build $build_number"
