# Extend Core or patch Chromium

A native change starts with one question. **Does Chromium already expose
the operation or callback you need?** If it does, implement the integration
in [Core](../../architecture/core/README.mdx). If Chromium makes the decision
internally, keep the patch small enough to expose a hook and implement
Ody’s side of that hook in Core.

| Example | Where the change belongs |
| --- | --- |
| Copy a page with its history | Chromium already exposes `WebContents::Clone()`. [PageImpl::Clone][clone] calls it and wraps the result in Core. |
| Supply a native permission prompt | [Patch 0004][prompt] exposes a factory registration point. [Core startup][startup] registers [Ody’s implementation][factory]. |

If the engine already supplies the right data and only the user’s action
changes, start at the [ODK interface](../../reference/README.md) and its
caller. You may need no native change at all.

## Understand the two checkouts

Run the commands in this guide from the Ody repository root. For a new
worktree, follow the [build prerequisites][build] first.

```sh
scripts/build.sh --check
scripts/build.sh
scripts/patches.sh status
```

The first command checks prerequisites. The second provisions a local
Chromium checkout and builds it. Budget roughly 100 GB of downloads and
several hours on the first run. Each Ody worktree needs its own checkout.

```text
Ody repository
├── core/                    native code tracked in Ody
├── chromium/patches/        patch files tracked in Ody
└── .local/chromium/src/     separate Chromium repository
    ├── ody → core/          link to the same Ody source
    └── chrome/              Chromium source on ody-patches
```

The [build script][script] links `core/` into the checkout as `//ody`,
applies the patch series, then compiles Chromium. A change under
`.local/chromium/src/ody/` is a change to the outer repository’s `core/`.

## Extend an existing Core interface

1. Add the operation to the appropriate header under `core/public/` and
   implement it beside the object that owns its lifetime. Register new
   source files in [core/BUILD.gn][gn].
2. If Swift needs the operation, expose it through `core/objc/ODYCore.h`
   and `ODYCore.mm`. Connect the [ODK adapters and caller](../engine/README.md).
3. Format the changed native files with the checkout’s clang-format and
   rebuild with `scripts/build.sh`. Adding a method to an existing exported
   class usually ends here.

### Exporting a new Objective-C class

Declare the class with `ODY_EXPORT NS_SWIFT_UI_ACTOR` in the header.
Add its class symbol to [Chromium Framework.tbd][tbd] in Ody and to
`chrome/app/framework.exports` and `chrome/app/framework.order` in
Chromium. Follow the [existing class export patch][exports] for the exact
spelling. Export the Chromium edits using the next section.

The [bundle checks][checks] compare the declared classes, the linker stub
and the built framework’s exported symbols. They cannot tell you whether
a method on an existing class has changed. Rebuild after a method change
even when those checks pass.

## Carry a Chromium change back to Ody

The inner repository holds commits. The outer repository distributes them
as patch files. A teammate building a fresh checkout gets only the changes
you export and include in your Ody commit.

### 1. Check the baseline

```sh
scripts/patches.sh status
git -C .local/chromium/src status --short --branch
git status --short -- chromium/patches
```

Confirm the inner branch is `ody-patches` and review any differences
before editing. The status script compares committed patch IDs. The two
Git commands also expose uncommitted work. The DevTools frontend and
FFmpeg are separate nested repositories with their own series.

The scripts read, write and compare the series with [one fixed set of
diff settings][settings]. Your own Git configuration, such as another
diff algorithm, more context lines, changed prefixes or an attributes
file, changes neither the status answer nor an exported patch. Exporting
an unchanged series rewrites no file.

### 2. Commit inside Chromium

Change the smallest upstream surface that lets Core do its job. Format
the changed files. Stage new source files explicitly by path. For edits
to existing tracked files, inspect and stage the intended hunks.

```sh
git -C .local/chromium/src diff
git -C .local/chromium/src add -p
git -C .local/chromium/src diff --cached
```

Commit the reviewed changes with a short, descriptive subject. The
exporter uses the subject in the patch filename.

```sh
git -C .local/chromium/src commit
```

### 3. Export and inspect

```sh
scripts/patches.sh export
scripts/patches.sh status
git status --short -- chromium/patches
git diff --stat -- chromium/patches
```

[Export][export] rewrites each series from the commits on its
`ody-patches` branch. Preserve any local edits to patch files before
exporting. Look for the new numbered patch in `git status` and read it
directly. An untracked patch will be absent from `git diff --stat`.
Include it with the corresponding Core changes in your Ody commit.

**Apply runs in the opposite direction.** It reconstructs the branches
from the saved patches. A commit on the branch counts as saved when the
series holds it now or held it in any earlier revision of
`chromium/patches`. A patch that was exported again, changed for a new
version or dropped because Chromium took it never stops the rebuild.

The [apply step][apply] stops only for a commit the series never held
and names it. Nothing is dropped for you.

- **On the pinned revision** run `scripts/patches.sh export` to keep it.
- **On an older revision** export refuses the old base. Rename the branch
  as the message says, rerun, cherry-pick the commit onto the rebuilt
  branch and export.
- **Without `refs/ody/base`** the branch's own commits can't be told from
  the series. Apply stops with the same rename.

`FORCE=1` drops the named commits. For a version change or a conflict
during `git am`, follow [Update Chromium][upgrade].

## Verify the native change

Run `scripts/build.sh` again after export. Check that all three series
are in step and exercise the operation in an [isolated live build](../verification/README.md).
Record the initial condition, the expected engine response and what the
UI observed. For a new callback, include a case where the target goes
away before delivery. The stub can exercise UI handling but cannot
establish that Chromium invoked the hook.

[clone]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/core/browser/page_impl.mm#L958-L967
[prompt]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/chromium/patches/0004-ody-let-an-embedder-supply-permission-prompts.patch
[startup]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/core/app/engine.mm#L388
[factory]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/core/browser/ui/permission_prompt_impl.cc#L92-L103
[build]: https://github.com/odybrowser/ody/blob/main/CONTRIBUTING.md#build-and-run
[script]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/scripts/build.sh#L113-L140
[gn]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/core/BUILD.gn
[tbd]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODYCore/Chromium%20Framework.tbd
[exports]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/chromium/patches/0058-ody-export-the-classes-of-ODYCore.h-from-the-framewo.patch
[checks]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/scripts/lib/bundle.sh#L17-L46
[export]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/scripts/patches.sh#L19-L41
[apply]: https://github.com/odybrowser/ody/blob/main/scripts/lib/chromium.sh
[settings]: https://github.com/odybrowser/ody/blob/main/scripts/lib/chromium.sh
[upgrade]: https://github.com/odybrowser/ody/blob/main/CONTRIBUTING.md#update-chromium
