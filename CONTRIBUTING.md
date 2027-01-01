# Contributing

The app, ODK, Core and the Chromium build live in this repository. UI work
runs on the stub engine and needs no Chromium checkout.

## Build and run

You need an Apple silicon Mac and [Xcode 27 or newer](https://developer.apple.com/xcode/)
at `/Applications/Xcode.app`. Open Xcode once to finish its setup.

1. Clone the repository:

   ```sh
   git clone https://github.com/odybrowser/ody.git
   cd ody
   ```

2. Build:

   ```sh
   scripts/build.sh
   ```

   The first build takes about **3 hours** and downloads roughly **100 GB**.
   The exact time depends on your Mac and connection. The script downloads the
   tools and pinned Chromium source, links `core/` into the checkout as
   `src/ody`, applies `chromium/patches` on the `ody-patches` branch, then compiles.

   **Later builds are incremental:** they reuse the downloaded source and existing
   build output. Small rebuilds can take seconds; larger changes, clean builds and
   Chromium updates can take longer.

3. Run:

   ```sh
   scripts/run.sh
   ```

   This builds the Swift app, assembles `.build/native/Ody.app` around the
   Chromium build and opens it. You should see a native window with a page in it.
   Run the build command again after changing `core/` or the patches: the app
   binds Core's classes when it starts, so `scripts/run.sh` and
   `scripts/package.sh` stop with a rebuild message when the Chromium build
   exports other classes than `core/objc/ODYCore.h` declares, or lacks a method
   it declares for them. Use
   `ODY_DATA_DIRECTORY=/tmp/ody-dev scripts/run.sh` for a separate data directory.

   Without a Chromium build, `scripts/run.sh --stub` runs the app on placeholder
   pages, which is enough for most UI work.

The app is one library, `ui/Sources/Ody`, and two executables that each give
it an engine: `OdyLive` links ODK's Chromium adapter and `OdyStub` links the
stub. `scripts/run.sh` and `scripts/package.sh` build `OdyLive`;
`scripts/run.sh --stub` builds `OdyStub` and compiles no Chromium adapter. Both
are installed as `Contents/MacOS/Ody`.

The code that needs no Mac builds as smaller libraries under it:
`OdyIdentity` for the typed identifiers, `OdyDomain` for the records and
their edits, `OdyApplication` for the shared feature code, `OdyPersistence`
for the databases, and a target each for the rules of eleven features, such as
`OdyMedia`. `ui/Package.swift` names them, and
[feature folders](docs/decisions/feature-folders/README.md#targets-and-packaging)
says which target a new file belongs to.

`scripts/check_architecture.py` checks that each file is in the folder and
target it belongs to, that the lists in `ui/Package.swift` match the files,
and that no target or import crosses a boundary: portable code naming
AppKit or ODK, a feature target reaching another feature, or the app
library naming an engine adapter. It takes about two seconds and needs no
build and no Chromium checkout. Run it before committing a change that
adds, moves or renames a Swift file or edits an import or a manifest. Every
pull request runs it too. The
[architecture check](docs/architecture/checks/README.md) has the rules and
an example of adding a feature.

The adapter imports `core/objc/ODYCore.h` itself, as the `ODYCore` module, and
`OdyLive` links the Chromium framework, as Arc links ArcCore. At build time
`odk/Sources/ODYCore/Chromium Framework.tbd` stands for the framework: it names
the framework's place in the bundle and the classes the header exports, so
both products build without a Chromium checkout.

A bundle keeps the engine it was built with. `ODY_ENGINE=stub scripts/run.sh`
is the same as `--stub`, so it builds the stub app with the stub's bundle ID
and profile. A built app reads `ODY_ENGINE` only to refuse it: a live app
opened with `ODY_ENGINE=stub` prints the reason and exits, and the stub app
ignores the variable.

The two engines can share a data directory, so each executable names its own
records of an unfinished import: `PendingImport.json` and `PendingHistory.json`
for `OdyLive`, `StubPendingImport.json` and `StubPendingHistory.json` for
`OdyStub`.

macOS loads the Chromium framework before the live app's own code runs. Opened
without the framework, or with one that lacks a class the app binds, the app
does not start: dyld reports `Library not loaded` or `Symbol not found` and
macOS writes a crash report. The scripts' check above keeps such a bundle from
being assembled.

The Chromium checkout and build output live in `.local/chromium/` inside
your Ody checkout. Each project keeps its own Chromium build. The live and
stub development apps keep separate profiles under
`~/Library/Application Support/` named `org.odybrowser.Ody.dev` and
`org.odybrowser.Ody.stub`. Use a disposable directory for overrides.

`scripts/build.sh --check` checks prerequisites without downloading or building.
The Chromium version and build flags are in `chromium/`.

## Package a build

```sh
scripts/build.sh --official
scripts/package.sh 0.1.0
```

Ody releases run on an official Chromium build, as Arc's
does: optimised with Chrome's profile, stripped, and a `CHECK` that Chromium
has not yet made fatal reports instead of crashing. `scripts/build.sh
--official` builds it from `chromium/args.official.gn` into `out/Official`,
beside the development build, which stays as it is. On an 18-core M5 Pro the
first build took 84 minutes with every core busy and 22 GB of disk, and a
rebuild after a change in `core/` took 4 minutes.

The build writes `.dSYM` folders into `out/Official` and the next build
replaces them. A crash report from a stripped build can't be read without
them, so copy `Chromium Framework.dSYM` aside for a build you hand out.

`scripts/package.sh` builds the Swift app for release, assembles it around that
build and writes `.build/dist/Ody-0.1.0.dmg` for Apple silicon Macs on macOS 14
or newer. `CHROMIUM_OUT=out/Release scripts/package.sh 0.1.0` packages the
development build instead. This command creates an ad-hoc build for local testing.
Use `scripts/release.sh` for distribution. It calls `package.sh --developer-id`
to sign the app, helpers and image and defers the update until after stapling.

Ody stores the key for cookies and saved passwords in the login keychain
under `Ody Browser Safe Storage`. The account combines the signing team
and the app's signing identifier. Keep both stable across Developer ID
updates. Ad-hoc builds use a separate account and can prompt after a rebuild.
Never run an ad-hoc package on a signed release's profile.

The first Developer ID release keeps the existing Ody data directory and
`sidebar.json`, including Spaces, folders and tabs. It leaves the old
`Ody Safe Storage` item untouched. Before updating, make sure you have a
separate copy of any passwords you need. Expect to sign in again and
re-enter saved passwords and payment details.

### Updates

A packaged build updates itself through [Sparkle](https://sparkle-project.org),
as Arc does. It checks `https://odybrowser.com/updates.xml` at launch and every
eight hours, downloads a newer build in the background and then shows the new
version banner. **Restart and Update** installs it and relaunches; quitting
installs it too. **Check for Updates…** in the Ody menu checks at once and
shows what it finds in a window. An update you put off there stays on offer in
the banner, which downloads it. With **Automatically update my Ody** on in
Settings ▸ General, Ody also restarts into a downloaded update after you have
been away from the Mac; View ▸ Developer ▸ Simulate Time Away tries that at
once. A `scripts/run.sh` build has no updater, and its menu item and that
switch are dimmed.

Updates are verified with an EdDSA key. Its public half is the default of
`ODY_UPDATE_PUBLIC_KEY` in `scripts/lib/update.sh`; the private half is in the
login keychain of the Mac that packages releases and never goes into the
repository. `package.sh` also writes the update that brings other builds to
this one: `.build/dist/Ody-0.2.0-<build>.zip` and its feed,
`.build/dist/updates.xml`, which expects the archive on the GitHub release
`v0.2.0`. The archive is signed with the private key from the login keychain,
which asks before it is used, or from the file named by `ODY_UPDATE_KEY_FILE`.
The script stops when the public key does not verify that signature.
A build is newer when its build number is higher: the commit count, or the
script's second argument.

On a Mac without the private half, package without the updater:

```sh
ODY_UPDATE_PUBLIC_KEY= scripts/package.sh 0.2.0
```

To try updates with a key of your own, Sparkle's `generate_keys`, in
`.build/swift/artifacts/sparkle/Sparkle/bin` after a build, creates one, keeps
its private half in the login keychain and prints the public one to pass as
`ODY_UPDATE_PUBLIC_KEY`.

Sparkle installs an update when the running build's key verifies the archive,
so ad-hoc signed builds update each other. To try it, package two builds with
`ODY_UPDATE_FEED_URL` set to a local server's address, change the archive's
address in the newer build's `updates.xml` to that server and serve both files.

The build an update relaunches opens your own profile unless its own
`Info.plist` says otherwise; nothing carries over from the copy it replaced. So
give both builds another bundle identifier and an `ODY_DATA_DIRECTORY` under
`LSEnvironment`: the older one in a copy, signed again, and the newer one
inside its archive. Unpack the archive, change and sign the bundle, pack it
with `ditto -c -k --sequesterRsrc --keepParent`, and put what `sign_update`
prints for the new archive into `updates.xml`. Use the same test identifier
for both builds, for example `org.odybrowser.Ody.upgradeTest`. For a legacy
build that still shares `Ody Safe Storage`, launch the old copy with
`--use-mock-keychain` to keep the test away from your real keychain item.

### Release

From a clean, pushed `main` on the signing Mac, choose a version newer than
the latest release. Run one command, for example:

```sh
scripts/release.sh 1.0.1
```

The Mac needs a valid Developer ID Application identity for team
`U6U7U5CXA5`, the existing Sparkle key, a validated `notarytool` Keychain
profile named `ody-notary` (or set `ODY_NOTARY_PROFILE`), the Google Calendar
client, `jq` and a current `gh` signed in with release and Actions access to
`odybrowser/ody` and deployment access to `odybrowser/www`. Keep credentials
on the Mac. The GitHub workflow uses only its temporary repository token.

The release script sets the [usage data endpoint](docs/features/usage-data/README.md#rollout)
to `https://metrics.odybrowser.com/v1/events` regardless of the shell's
`ODY_ANALYTICS_ENDPOINT`. It checks the signed app before notarization and
the app in the update archive before publication, including on a resumed
draft. A user's **Off** setting survives the update.

1. Edit `.build/dist/notes-1.0.1.md` when prompted. An existing file is reused.
   The script builds the official engine incrementally, checks its source and
   build flags, signs the app and disk image with the hardened runtime and
   timestamps, and saves matching Chromium symbols in `.build/dist/symbols/`.
2. The Mac submits the signed image once to Apple and checks the accepted
   submission against the image checksum. The image contains the app, so
   the approval covers both. The submission ID and log stay under
   `.build/dist/signed-<version>-<build>/`.
3. The script creates a GitHub draft and dispatches `staple.yml`. A hosted
   Mac attaches Apple's tickets and checks Gatekeeper for both files.
   This works when HTTPS inspection blocks local access to Apple's ticket
   service. No Apple or Sparkle key is sent to the runner.
4. The signing Mac checks the returned files against Apple's log and the
   original app, signs the final ZIP with Sparkle and verifies its signature.
   It checks the draft's three files and shows the release notes.
5. Only `y` publishes. Any other answer keeps the verified draft for review.
   Rerun the same command on the same commit to resume. After publication
   the script deploys the website and verifies the live update feed.

For a rehearsal run `scripts/release.sh --test 1.0.1` with an unused version.
It makes a real Apple submission and disposable GitHub draft, verifies the
same files, deletes that draft and exits without publishing or deploying.
Neither mode overwrites an unrelated or incomplete draft. If a run fails,
inspect the reported Apple submission, workflow run or draft before retrying.
Discard an incomplete draft only after confirming that it belongs to that run.
If deployment fails after publication, retry only the website with
`gh workflow run deploy.yml -R odybrowser/www --ref main`.

Releases ignore `CHROMIUM_OUT`, `ODY_UPDATE_PUBLIC_KEY` and `ODY_UPDATE_FEED_URL`.
`ODY_UPDATE_KEY_FILE` can name a private key file. Keep the same update key
across releases. A published build cannot be replaced or rolled back through
Sparkle. Publish a higher build number to fix it.

## Upgrading from Oa

Quit Oa before opening Ody with the same data directory. A fresh install uses
`~/Library/Application Support/Ody`. If only the former `Oa` directory exists,
Ody continues using it in place, including sidebar backups, preview credentials
and Chromium profiles. If both exist, Ody uses `Ody`. Set `ODY_DATA_DIRECTORY`
to select a different directory. Existing `Oa-<UUID>` Chromium profiles retain
their paths and IDs. New profiles use `Ody-<UUID>`.

On its first launch, Ody imports missing preferences from the corresponding
live or stub Oa bundle ID, including window frame settings. The first launch
can recover standard windows from `windows.json`. macOS associates its own
saved window state, default browser registration and privacy grants with the
app's identity. You may need to select Ody as your default browser and allow
camera, microphone or location access again.

The former `OA_DATA_DIRECTORY`, `OA_ENGINE`, `OA_ASSEMBLE_ONLY` and
`OA_OUTLOOK_CLIENT_ID` variables are accepted when their `ODY_` equivalents
are unset. `OA_ENGINE` follows `ODY_ENGINE`: `scripts/run.sh` builds the stub
app for it and a live app refuses it. An existing Chromium checkout keeps its old marker, revision file
and build lock. The new patch branches start from the pinned revisions. Your
old `oa-patches` branches and `refs/oa/base` remain available in Chromium and
DevTools. Port any local commits from those branches to `ody-patches` before
exporting them. Use a separate Chromium checkout for each worktree.

## Configure Outlook previews

`scripts/run.sh` includes Ody’s public Microsoft application ID. To use your own
registration, set `ODY_OUTLOOK_CLIENT_ID` to the public application ID of a Microsoft
Entra desktop app that supports organizational and personal Microsoft accounts.
Register the mobile and desktop redirect URI `https://login.microsoftonline.com/common/oauth2/nativeclient` and
delegated Microsoft Graph permissions `Mail.Read` for Mail and `Calendars.Read` for Calendar.
Each preview requests its permission when connected. Ody uses PKCE and requests
`offline_access` to refresh the connection. Outlook preview tokens are stored as
unencrypted, owner-readable JSON under `OutlookPreviews/` in the Ody data directory.
Exclude this folder when sharing a development profile.

## Connect Google Calendar in a development build

Enable the Google Calendar API in your Google Cloud project, create a Desktop app
OAuth client and download its JSON. Save it as `GoogleCalendarClient.json` in
`ODY_DATA_DIRECTORY` or, for the default profile directory, in
`~/Library/Application Support/Ody/`. Restart Ody, hover a pinned Google Calendar
tab and choose **Connect Calendar**. [Google desktop authorization guide](https://developers.google.com/identity/protocols/oauth2/native-app)

A build for other people carries its client inside the app, as Arc's does. Save
the JSON as `.local/GoogleCalendarClient.json` in your Ody checkout, which git
ignores, and `scripts/package.sh` or `scripts/run.sh` copies it into the bundle,
where Ody looks before the data directory. `ODY_GOOGLE_CALENDAR_CLIENT` names
another path, and set to nothing leaves the client out. `scripts/release.sh`
stops without the file. Never commit it: it holds the client secret, which ends
up in the download as any desktop app's does but which scanners report in a
commit. A build without the file shows no Google or Notion Calendar preview
unless the data directory has one.

Google Calendar preview tokens are stored as unencrypted, owner-readable JSON under
`GoogleCalendarPreviews/` in the Ody data directory. Exclude this folder when sharing a development profile.

## Change Chromium

Code goes in `core/` (`//ody`) whenever it can. A change to Chromium itself is a
commit on the `ody-patches` branch in `.local/chromium/src`, exported with
`scripts/patches.sh export` into `chromium/patches/`, which you commit here.
`scripts/patches.sh status` shows whether the checkout matches the series. After
a Chromium update, rerun `scripts/generate_forwarding_delegate.py`.

Applying a changed series writes only the files whose content differs, so the
next build recompiles what the change reaches and not every patched file. The
[Chromium guide](docs/guides/chromium/README.md#what-a-changed-series-costs-the-next-build)
has the cases.

A class added to `core/objc/ODYCore.h` is marked `ODY_EXPORT` and named in
three lists: Chromium's `chrome/app/framework.exports` and
`chrome/app/framework.order`, through the patch that exports Core's classes,
and `odk/Sources/ODYCore/Chromium Framework.tbd`. The framework's link fails
on a class the first list names and the header hides, and the scripts stop
when the lists disagree.

Swift is formatted with `swift format --in-place --recursive ui odk`; C++ in
`core/` follows Chromium style (`git cl format` in the checkout).

## Update Chromium

Every six hours a workflow compares `chromium/VERSION` with Chrome Stable for Apple silicon Macs. For a newer version
at full rollout it applies the patches to that version on a hosted runner, without a Chromium checkout, and opens a
draft pull request from the `chromium-upgrade` branch. The pull request lists the patches that apply directly, those
that merged and those that need review. Once main is on Stable, a version in early rollout gets the same.

The check only applies patches. Nothing is compiled, so the rest is done on a Mac:

1. Check out `chromium-upgrade` and run `scripts/build.sh`. It downloads the new version and stops at the first
   patch that needs review. Resolve it in the checkout and run `git am --continue` until the series is through. If
   every patch applied, the branch already holds the new series.
2. Run `scripts/patches.sh export`. It saves the Chromium series, then stops if DevTools or FFmpeg is still on the
   old revision, since a conflict in Chromium ends the apply before it reaches them. Run `scripts/patches.sh apply`
   to move them, resolve there the same way and export again.
3. Run `python3 scripts/generate_forwarding_delegate.py`, bring `core/` up to the new version, then build and verify.
4. Push to the branch. From your first commit there the workflow stops pushing to it and only keeps its report in the
   pull request current. Delete the branch after merging.

`scripts/upgrade.sh check <version>` runs the same check on your Mac, and **Run workflow** on the Chromium upgrade
action reports on any version. The workflow can open the pull request only if the repository lets GitHub Actions
create pull requests, under Settings ▸ Actions ▸ General. Without that it pushes the branch and its run summary
links to the draft.

## Edit the documentation

With [Node.js 24](https://nodejs.org/en/download) and
[Bun 1.4.4](https://bun.com/docs/installation#installing-a-specific-version)
installed, run from your Ody checkout:

```sh
cd docs/docusaurus
bun install --frozen-lockfile
bun run start
```

Open <http://localhost:3000/ody/>. The preview refreshes as you edit.
Press `Ctrl+C` to stop it. Run `bun run build` before opening a pull request.
Use `bun run serve` to check search against the production index.

Choose a chapter by what the reader needs to do.

- `docs/learn/` helps new contributors run Ody and find the right layer.
- `docs/primitives/` defines the objects a change touches, their identities,
  lifetimes and owners. Distinguish the current model from proposed types.
- `docs/programming/` explains how data changes, how events are delivered
  and how work ends. Trace a real operation through the source.
- `docs/guides/` follows a concrete task through the implementation. Say
  what can be checked with the stub and what needs the live engine.
- `docs/architecture/` explains ownership and dependencies. Keep proposed
  changes in `docs/decisions/` with their status and open questions.
- `docs/reference/` describes Swift interfaces. Check the declaration, both
  adapters and the caller. Document the result, timing and failure cases.
  The member index reads the public protocols in `odk/Sources/ODK/` during
  the build. If their declaration format changes, check `odk-members.js`.
- `docs/features/` records behavior and verification limits. Link new notes
  from the inventory and keep existing links working.

Use a `README.md` in each chapter directory, or `README.mdx` for interactive
examples. Add it to `docs/docusaurus/sidebars.js`. Link the guide and its
reference in both directions. Keep the result of an interaction readable in
text and check diagrams at phone width in light and dark mode.
