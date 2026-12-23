#!/usr/bin/env bash
# Package main as a release, publish it on GitHub and have the website serve its update feed.
set -euo pipefail
# A release is the official build with the release key and feed, whatever the shell has set for test builds.
export CHROMIUM_OUT=out/Official
unset ODY_UPDATE_PUBLIC_KEY ODY_UPDATE_FEED_URL
# shellcheck source=lib/chromium.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/chromium.sh"

case "${1:-}" in
  -h|--help|'')
    cat <<'HELP'
Usage: scripts/release.sh <version>

Release main as Ody <version>, such as 0.3.0: write the release notes in your editor, package with
scripts/package.sh, upload the disk image, the update and its feed to a draft release on GitHub and, after a last
question, publish it and deploy the website, which serves the feed that installed builds check.

It stops before packaging when main is not clean and pushed, when nothing was committed since the last release, or
when the official Chromium build was not made from this commit's core/ and chromium/, which scripts/build.sh
--official does, or when the release's Google client is not at .local/GoogleCalendarClient.json or the path in
ODY_GOOGLE_CALENDAR_CLIENT. Nothing is public until the question is answered with y. A published release can't be
taken back: a build that took it never goes to a lower build number.

The notes are .build/dist/notes-<version>.md. A file that is already there is used as it is.
HELP
    exit 0
    ;;
esac
[[ $# -eq 1 ]] || die "too many arguments; use --help"
app_version="$1"
[[ "$app_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "the version must look like 0.1.0"
for tool in gh jq curl; do
  command -v "$tool" >/dev/null || die "$tool is missing"
done
repo=odybrowser/ody
site=odybrowser/www
feed_url=https://odybrowser.com/updates.xml
tag="v$app_version"

cd "$repo_root"
[[ "$(git branch --show-current)" == main ]] || die "a release is made from main"
[[ -z "$(git status --porcelain)" ]] || die "main has uncommitted changes"
git fetch --quiet --tags origin
[[ "$(git rev-parse HEAD)" == "$(git rev-parse origin/main)" ]] || die "main differs from origin/main; pull or push"
previous="$(gh api "repos/$repo/releases/latest" --jq .tag_name)"
[[ "$(git rev-list --count "$previous..HEAD")" -gt 0 ]] ||
  die "nothing was committed since $previous; an update is offered only for a higher build number"
# Drafts have no tag yet, so only the list shows one from an earlier run.
earlier="$(gh api "repos/$repo/releases?per_page=100" \
  --jq ".[] | select(.tag_name == \"$tag\") | if .draft then .id else \"published\" end")"
[[ "$earlier" != *published* ]] || die "$tag is already published; a release is never replaced, so use the next version"
# package.sh checks what the file holds. Without it the Calendar previews of an installed build never appear.
[[ -f "${ODY_GOOGLE_CALENDAR_CLIENT-$repo_root/.local/GoogleCalendarClient.json}" ]] ||
  die "no .local/GoogleCalendarClient.json, the JSON of Ody's Google Desktop app OAuth client"
marker="$chromium_src/$chromium_out/.ody-source"
[[ "$(engine_source)" == "$(cat "$marker" 2>/dev/null)" ]] ||
  die "$chromium_out was not built from this commit's core/ and chromium/; run scripts/build.sh --official"
commit="$(git rev-parse HEAD)"
# The checkout is shared and the editor can stay open for long: what was checked has to be what is packaged.
unchanged() {
  [[ "$(git rev-parse HEAD)" == "$commit" && -z "$(git status --porcelain)" &&
    "$(engine_source)" == "$(cat "$marker" 2>/dev/null)" ]] ||
    die "the checkout or the Chromium build changed since the release started; run the script again"
}

output="$repo_root/.build/dist"
notes="$output/notes-$app_version.md"
if [[ ! -f "$notes" ]]; then
  mkdir -p "$output"
  cat > "$notes" <<NOTES
<!--
Write what a user sees in place of each TODO, then save and close. This comment is left out of the release.
Committed since $previous:
$(git log --format='  %s' "$previous..HEAD")
-->
Ody $app_version TODO, for Apple silicon Macs running macOS 14 or later.

**Updating from 0.2.0 or later:** Ody finds this build itself, at launch or within eight hours, or at once with **Ody ▸ Check for Updates…**. Ody isn’t notarized yet, so macOS asks for your login keychain password for **Ody Safe Storage** on the first launch after the update.

## What’s new in $app_version

- TODO

## Install

1. Quit Ody. Open the disk image and drag Ody to Applications, replacing the previous copy if prompted.
2. Open Ody. This build is ad-hoc signed and isn’t notarized by Apple. If macOS says it can’t verify Ody, click **Done**.
3. In **System Settings → Privacy & Security**, click **Open Anyway** next to Ody and confirm.

[Feature inventory](https://github.com/$repo/blob/$tag/docs/features/README.md) · [All changes since ${previous#v}](https://github.com/$repo/compare/$previous...$tag)
NOTES
  ${VISUAL:-${EDITOR:-vi}} "$notes"
fi
body="$(sed '/^<!--$/,/^-->$/d' "$notes")"
[[ "$body" != *TODO* ]] || die "$notes still has a TODO; finish it and run the script again"

unchanged
"$repo_root/scripts/package.sh" "$app_version"
unchanged
build_number="$(git rev-list --count "$commit")"
image="$output/Ody-$app_version.dmg"
archive="$output/Ody-$app_version-$build_number.zip"
feed="$output/updates.xml"
for file in "$image" "$archive" "$feed"; do
  [[ -s "$file" ]] || die "package.sh did not write $file"
done
checksum() { shasum -a 256 "$1" | cut -d' ' -f1; }

log "uploading to a draft release"
for id in $earlier; do
  gh api --silent -X DELETE "repos/$repo/releases/$id"
done
release="$(gh api "repos/$repo/releases" -f tag_name="$tag" -f target_commitish="$commit" \
  -f name="Ody $app_version" -F draft=true --jq .id -f body="$body

SHA-256 for \`$(basename "$image")\`

\`$(checksum "$image")\`")"
# curl over HTTP/1.1: gh release upload stalls behind a proxy that inspects TLS.
for file in "$image" "$archive" "$feed"; do
  name="$(basename "$file")"
  type=application/octet-stream
  [[ "$name" != *.xml ]] || type=application/xml
  digest="$(curl --http1.1 --fail --silent --show-error -H @- -H "Content-Type: $type" --data-binary "@$file" \
    "https://uploads.github.com/repos/$repo/releases/$release/assets?name=$name" \
    <<< "Authorization: Bearer $(gh auth token)" | jq -r .digest)"
  [[ "$digest" == "sha256:$(checksum "$file")" ]] ||
    die "GitHub holds another $name than this Mac; run the script again"
done

read -r -p "Publish Ody $app_version ($build_number) for everyone? It can't be taken back. [y/N] " answer || answer=
if [[ "$answer" != [yY] ]]; then
  log "not published. The draft stays on GitHub, and the next run replaces it"
  exit 0
fi
url="$(gh api -X PATCH "repos/$repo/releases/$release" -F draft=false -f make_latest=true --jq .html_url)"
log "published $url"

# The website copies the feed from the latest release when it is built.
deploy="gh workflow run deploy.yml -R $site --ref main"
deploy_site() {
  local started run=
  started="$(date -u -v-1M +%Y-%m-%dT%H:%M:%SZ)"
  $deploy || return
  for _ in {1..12}; do
    sleep 5
    run="$(gh run list -R "$site" --workflow deploy.yml --event workflow_dispatch --created ">=$started" --limit 1 \
      --json databaseId --jq '.[0].databaseId // empty')" || continue
    [[ -z "$run" ]] || break
  done
  [[ -n "$run" ]] && gh run watch "$run" -R "$site" --exit-status > /dev/null
}
log "deploying the website; it takes about two minutes"
deploy_site ||
  die "the release is public, but installed builds see it only after the website's deploy passes: $deploy"
curl --fail --silent --show-error "$feed_url" | cmp -s - "$feed" ||
  die "the release is public and the website is deployed, but $feed_url is not this release's feed"
log "done: $feed_url offers build $build_number"
