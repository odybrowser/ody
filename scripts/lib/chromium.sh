# shellcheck shell=bash
# Shared setup for scripts/*.sh. Source it; don't run it.

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
chromium_root="$repo_root/.local/chromium"
chromium_src="$chromium_root/src"
chromium_out="${CHROMIUM_OUT:-out/Release}"
patches_dir="$repo_root/chromium/patches"
version="$(tr -d '[:space:]' < "$repo_root/chromium/VERSION")"

# The DevTools frontend is a repository of its own inside the checkout, pinned by Chromium's DEPS, with its own series
# on a branch and base of the same names.
frontend_src="$chromium_src/third_party/devtools-frontend/src"
frontend_patches_dir="$patches_dir/devtools-frontend"
# FFmpeg is another, the same way.
ffmpeg_src="$chromium_src/third_party/ffmpeg"
ffmpeg_patches_dir="$patches_dir/ffmpeg"

patch_branch="ody-patches"
patch_base_ref="refs/ody/base"

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
export PATH="$chromium_root/depot_tools:$PATH"
export DEPOT_TOOLS_METRICS=0

log() { printf '==> %s\n' "$*" >&2; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "invalid chromium/VERSION"

require_checkout() {
  [[ -d "$chromium_src/.git" ]] || die "no Chromium checkout at $chromium_src; run scripts/build.sh"
}

lock_checkout() {
  local name=.ody-build-lock
  [[ ! -f "$chromium_root/.oa-checkout" ]] || name=.oa-build-lock
  checkout_lock="$chromium_root/$name"
  mkdir "$checkout_lock" 2>/dev/null || die "another checkout operation is running, or an interrupted one left $checkout_lock"
  trap 'rmdir "$checkout_lock"' EXIT
}

pinned_commit() {
  git -C "$chromium_src" rev-parse --verify --quiet "refs/tags/$version^{commit}"
}

# deps_pinned_commit <DEPS variable> [repository] [revision], the checkout at the pinned tag by default
deps_pinned_commit() {
  git -C "${2:-$chromium_src}" show "${3:-refs/tags/$version}:DEPS" | sed -n "s/^ *'$1': '\([0-9a-f]*\)',\$/\1/p"
}

frontend_pinned_commit() { deps_pinned_commit devtools_frontend_revision; }
ffmpeg_pinned_commit() { deps_pinned_commit ffmpeg_revision; }

# require_clean_tree [repository], the Chromium checkout by default. Submodules are left out: the frontend and FFmpeg
# are in Chromium's tree, each on its own branch, and are checked on their own.
require_clean_tree() {
  local repo="${1:-$chromium_src}"
  [[ -z "$(git -C "$repo" status --porcelain --untracked-files=no --ignore-submodules=all)" ]] ||
    die "$repo has uncommitted changes. Commit them on $patch_branch and run scripts/patches.sh export, or discard them"
}

# engine_source prints what a Chromium build is made from, the trees of core/ and chromium/, or nothing while either
# has uncommitted changes. build.sh records it in the build's directory and release.sh compares it.
engine_source() {
  [[ -n "$(git -C "$repo_root" status --porcelain -- core chromium)" ]] ||
    git -C "$repo_root" rev-parse HEAD:core HEAD:chromium | paste -sd' ' -
}

diff_settings=(-c diff.algorithm=myers -c diff.context=3 -c diff.interHunkContext=0 -c diff.indentHeuristic=true
  -c diff.renames=true -c diff.noprefix=false -c diff.mnemonicPrefix=false -c diff.relative=false
  -c diff.suppressBlankEmpty=false -c core.attributesFile=/dev/null)
diff_options=(--no-ext-diff --no-textconv --no-color --full-index)

range_patches() {
  GIT_ATTR_NOSYSTEM=1 git -C "${2:-$chromium_src}" "${diff_settings[@]}" log --reverse -p "${diff_options[@]}" \
    --format='commit %H' "$1" |
    git patch-id --stable
}

# range_patch_ids <range> [repository]
range_patch_ids() {
  range_patches "$@" | cut -d' ' -f1
}

# format_series <range> <output directory>, in the series' repository
format_series() {
  GIT_ATTR_NOSYSTEM=1 git "${diff_settings[@]}" format-patch "${diff_options[@]}" --quiet --zero-commit --no-signature \
    --no-numbered --output-directory "$2" "$1"
}

# series_patch_ids [patch directory]
series_patch_ids() {
  local patch
  for patch in "${1:-$patches_dir}"/*.patch; do
    [[ -e "$patch" ]] || continue
    git patch-id --stable < "$patch" | cut -d' ' -f1
  done
}

saved_patch_ids() {
  local dir="${1#"$repo_root"/}" blob
  git -C "$repo_root" log --all -m --format= --raw --no-abbrev --no-renames --diff-filter=AM -- "$dir" 2>/dev/null |
    awk -F'\t' '$2 ~ /\.patch$/ {split($1, mode, " "); print mode[4]}' | sort -u |
    while read -r blob; do git -C "$repo_root" cat-file blob "$blob"; done |
    git patch-id --stable | cut -d' ' -f1
}

link_core() {
  local link="$chromium_src/ody"
  if [[ -e "$link" && ! -L "$link" ]]; then
    die "$link exists and is not a symlink; move it away"
  fi
  ln -sfn "$repo_root/core" "$link"
  local exclude
  exclude="$(git -C "$chromium_src" rev-parse --path-format=absolute --git-path info/exclude)"
  mkdir -p "$(dirname "$exclude")"
  grep -qxF "/ody" "$exclude" 2>/dev/null || printf '/ody\n' >> "$exclude"
}

apply_patches() {
  local base frontend_base ffmpeg_base
  base="$(pinned_commit)" || die "tag $version is missing from the checkout"
  frontend_base="$(frontend_pinned_commit)"
  [[ -n "$frontend_base" ]] || die "Chromium $version's DEPS pins no DevTools frontend"
  ffmpeg_base="$(ffmpeg_pinned_commit)"
  [[ -n "$ffmpeg_base" ]] || die "Chromium $version's DEPS pins no FFmpeg"
  apply_series "$chromium_src" "$patches_dir" "$base"
  apply_series "$frontend_src" "$frontend_patches_dir" "$frontend_base"
  apply_series "$ffmpeg_src" "$ffmpeg_patches_dir" "$ffmpeg_base"
  cd "$chromium_src"
}

series_paths() {
  local dir
  for dir in "$@"; do
    [[ -d "$dir" ]] || continue
    find "$dir" -maxdepth 1 -name '*.patch' -exec awk '/^diff --git /{print substr($3, 3); print substr($4, 3)}' {} +
  done | sort -u
}

prepare_series() (
  repo="$1" dir="$2" base="$3"
  shift 3
  applied=$#
  sparse=(-c core.sparseCheckout=true -c core.sparseCheckoutCone=false -c core.fsmonitor=false)
  scratch="$(git -C "$repo" rev-parse --path-format=absolute --git-path ody-series)" || exit 1
  discard_scratch() {
    git -C "$repo" worktree remove --force --force "$scratch" 2> /dev/null || {
      rm -rf "$scratch"
      git -C "$repo" worktree prune
    }
  }
  discard_scratch
  trap discard_scratch EXIT
  trap 'exit 1' HUP INT TERM
  git -C "$repo" worktree add --quiet --no-checkout --detach "$scratch" "$base" >&2 || exit 1
  patterns="$(git -C "$scratch" rev-parse --path-format=absolute --git-path info/sparse-checkout)" || exit 1
  mkdir -p "$(dirname "$patterns")" || exit 1
  series_paths "$dir" | sed 's|^|/|' > "$patterns" || exit 1
  git -C "$scratch" "${sparse[@]}" read-tree -mu HEAD || exit 1
  if ! git -C "$scratch" "${sparse[@]}" am --quiet --3way "$@" > /dev/null 2>&1; then
    next="$(cat "$(git -C "$scratch" rev-parse --path-format=absolute --git-path rebase-apply/next)" 2> /dev/null)" || next=1
    applied=$((next - 1))
  fi
  tip="$(git -C "$scratch" rev-parse HEAD)" || exit 1
  echo "$tip $applied"
)

apply_series() {
  local repo="$1" dir="$2" base="$3"
  cd "$repo"
  [[ ! -d "$(git rev-parse --git-path rebase-apply)" ]] ||
    die "a git am is in progress in $repo; finish it (git am --continue) or abort it (git am --abort)"
  require_clean_tree "$repo"
  shopt -s nullglob
  local patches=("$dir"/*.patch)
  shopt -u nullglob
  local series_ids tip="$base" applied=0 aside=false
  series_ids="$(series_patch_ids "$dir")"
  if git rev-parse --verify --quiet "refs/heads/$patch_branch" > /dev/null; then
    local old_base branches branch_ids
    old_base="$(git rev-parse --verify --quiet "$patch_base_ref" || true)"
    [[ -n "$old_base" || "${FORCE:-0}" == "1" ]] ||
      die "$patch_branch in $repo has no $patch_base_ref, so its own commits can't be told from the series. Keep it with
  git -C $repo branch -m $patch_branch $patch_branch-kept
and rerun. Then cherry-pick anything of yours from $patch_branch-kept and run scripts/patches.sh export"
    branches="$([[ -z "$old_base" ]] || range_patches "$old_base..$patch_branch" "$repo")"
    branch_ids="$(cut -d' ' -f1 <<< "$branches")"
    if [[ "$old_base" == "$base" && "$branch_ids" == "$series_ids" ]]; then
      git checkout --quiet "$patch_branch"
      return 0
    fi
    local unsaved
    unsaved="$(comm -23 <(sort -u <<< "$branch_ids") <(sort -u <<< "$series_ids"))"
    [[ -z "$unsaved" ]] || unsaved="$(comm -23 <(echo "$unsaved") <(saved_patch_ids "$dir" | sort -u))"
    if [[ -n "$unsaved" && "${FORCE:-0}" != "1" ]]; then
      local commits keep="Run scripts/patches.sh export to keep them"
      commits="$(grep -F -f <(echo "$unsaved") <<< "$branches" | cut -d' ' -f2 |
        xargs -n1 git log -1 --format='  %h %s')"
      [[ "$old_base" == "$base" ]] || keep="Keep them with
  git -C $repo branch -m $patch_branch $patch_branch-kept
and rerun. Then cherry-pick them from $patch_branch-kept and run scripts/patches.sh export"
      die "$patch_branch in $repo has commits that ${dir#"$repo_root"/} never held:
$commits
$keep. FORCE=1 drops them"
    fi
    if [[ "$old_base" == "$base" && (-z "$branch_ids" || "$series_ids" == "$branch_ids"$'\n'*) ]]; then
      tip="$(git rev-parse "refs/heads/$patch_branch")"
      applied="$(grep -c . <<< "$branch_ids" || true)"
    else
      aside=true
    fi
  fi
  if ((applied)); then
    log "adding $((${#patches[@]} - applied)) patch(es) to $patch_branch in ${repo#"$chromium_root"/}"
  else
    log "rebuilding $patch_branch in ${repo#"$chromium_root"/} on $(git rev-parse --short "$base")"
  fi
  if "$aside" && ((${#patches[@]})); then
    local prepared
    if prepared="$(prepare_series "$repo" "$dir" "$base" "${patches[@]}")"; then
      read -r tip applied <<< "$prepared"
    else
      log "could not prepare the series beside the checkout; replaying it in place"
    fi
  fi
  git checkout --quiet --no-overwrite-ignore -B "$patch_branch" "$tip" ||
    die "$repo could not take the series and is as it was. Clear what git names above and rerun"
  git update-ref "$patch_base_ref" "$base"
  ((${#patches[@]})) || return 0
  if ((${#patches[@]} > applied)) && ! git am --quiet --3way "${patches[@]:applied}"; then
    local next failed
    next="$(cat "$(git rev-parse --git-path rebase-apply/next)" 2> /dev/null || echo 1)"
    failed="${patches[applied + next - 1]##*/}"
    die "$failed did not apply. Resolve it in $repo, run git am --continue, then scripts/patches.sh export"
  fi
  log "applied ${#patches[@]} patch(es)"
}
