# Verification and pull requests

Decide what would demonstrate the change before choosing a build. A
successful compile confirms the types and symbols fit together. A runtime
check should exercise the behavior that matters to the user.

## Choose a build

| Change | First check | Follow up |
| --- | --- | --- |
| View layout, editing or selection | `scripts/run.sh --stub` | Check the live app for focus, native page placement and real data. |
| Shared state | Rename a pin in two standard windows showing its Space. | Check independent selection, normal quit and relaunch using the same development data. |
| ODK contract | Build both products and check the stub’s implementation. | Exercise the live adapter and inspect the failure or cancellation path. |
| Core or Chromium | Rebuild with `scripts/build.sh`. | Run `scripts/run.sh` and verify the affected path on the rebuilt engine. |
| A new, moved or renamed Swift file, an import or a manifest | `scripts/check_architecture.py` | Build both products. The [check](../../architecture/checks/README.md) compiles nothing. |
| Documentation | Run `bun run build` in `docs/docusaurus`. | Run `bun run serve` and check links, search and diagrams under `/ody/`. |

### Compile without launching

From the repository root, SwiftPM can compile and link both products
without a Chromium checkout. The live product links against a text stub.
Running it still requires the actual framework.

```sh
swift build --package-path ui --product OdyStub
swift build --package-path ui --product OdyLive
```

Use the repository’s run script for the assembled app. It supplies the
macOS SDK flags and packages the resources and frameworks.

## Isolate the data

Create a temporary directory for each engine. Reuse the same directory for
a relaunch check. These commands assume the repository root and a single
Terminal session.

```sh
profiles=$(mktemp -d)
echo "$profiles"
ODY_DATA_DIRECTORY="$profiles/stub" scripts/run.sh --stub
```

Quit that development app before rebuilding. Both products use the same
bundle path. Once Chromium is built, run the live check separately.

```sh
ODY_DATA_DIRECTORY="$profiles/live" scripts/run.sh
```

The directory override separates app data. It does not isolate preferences,
Keychain or system permissions. Keep personal data and release profiles out
of development builds. See [Contributing][contributing] for build identities
and packaging details.

## Debug a missing update

Place breakpoints at the point where the input arrives, the owner that
accepts the change and the consumer that displays it. For a tab name, use
[the rename trace](../../programming/state/README.mdx#follow-a-rename).

1. Inspect the target ID. A context menu can act on an unselected tab.
2. Inspect the authoritative record immediately after the mutation. Check
   a second window before assuming the model is wrong.
3. If only relaunch loses the change, follow [the write](../../programming/persistence/README.md#follow-a-write).
   If an engine callback changes the wrong row, check the reporting page
   ID and the current holder after any suspension.

A stub that always succeeds cannot demonstrate a refused operation.
Report what you observed separately from what you inferred from source.

## Prepare the pull request

- Format changed Swift files with `swift format --in-place` and the file
  paths. Use the Chromium checkout’s formatter for native changes.
- Run `git diff --check` and review `git status --short`. Check for
  generated output and unrelated changes. If you edited Chromium, include
  the [exported patches](../chromium/README.md).
- Explain what changed and why. Identify the owner of the behavior and any
  new contract or migration. Update the related guide or reference.
- List the builds and scenarios you checked, the outcomes and any remaining
  gaps. Include a screenshot for a visible change when it helps review.

[contributing]: https://github.com/odybrowser/ody/blob/main/CONTRIBUTING.md
