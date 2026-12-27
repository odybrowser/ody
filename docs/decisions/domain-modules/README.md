# Domain modules

**Design decision · Brief 45.** `OdyDomain` stays one SwiftPM target. Dia
keeps its tab, content pane and Space models in separate Swift modules, and
[brief 45](../migration/README.md#45--optional-domain-modules) asked whether
the same boundaries would let Ody's code depend on less. They would not.
Every target that uses the [tab domain](../domain/README.md) uses all of it.
A split would add modules and edges while each target still reached every
model.

The decision changed no source, saved format or package manifest. Nothing
changes for the code that uses the domain.

## Who uses the domain

Measured at `f641dffd`, after the [migration](../migration/README.md)
removed the legacy owners.

| Target | Declares | Reaches |
| --- | --- | --- |
| `OdyDomain` | OrderedCollections, IdentifiedCollections | Both packages |
| `OdyApplication` | `OdyDomain` | `OdyDomain` and both packages |
| `OdyPersistence` | `OdyApplication`, `OdyDomain`, GRDB | The same and GRDB |
| `Ody` | `OdyApplication`, `OdyDomain`, `OdyPersistence`, ODK, DomainParser, Sparkle | Everything above and its own three packages |
| `OdyLive`, `OdyStub` | `Ody` and one engine | Everything `Ody` reaches |

Three targets depend on `OdyDomain` directly. The graph has no cycle and no
module re-exports another. Everything the domain shares is `package`, and
nothing is `public`. The two executables reference no domain symbol.

## What each target uses

The domain's 37 files fall into nine groups. Each count is the number of a
target's files that reference a symbol of the group.

| Group | Types | `OdyApplication` | `OdyPersistence` | `Ody` |
| --- | --- | --- | --- | --- |
| Identity | `Identifier` and the typed IDs, `ContextID`, the session IDs | 121 | 11 | 151 |
| Themes | `ThemeColor`, `WindowTheme` | 11 | 1 | 55 |
| Space | `Space` | 12 | 3 | 22 |
| Content | `Content`, `MuteSetting`, `SessionLink` | 12 | 2 | 31 |
| Tab | `Tab`, `TabLayout` | 27 | 2 | 53 |
| Outline | `Folder`, `ItemID`, `ContainerKey`, `ParentID`, `ItemPlace` | 30 | 4 | 51 |
| Archive | `ArchiveRecord`, `ClosedTab`, `ClosedContent` | 8 | 2 | 11 |
| Records | `ContextRecords`, `RecordChanges`, `TransferRecord`, `InvariantViolation` | 25 | 6 | 34 |
| Edits | `TabEdit`, `Expectation`, `EditRejection` | 24 | None | 31 |
| Any | | 131 of 239 | 12 of 23 | 195 of 503 |

`OdyApplication` and `Ody` use all nine groups. `OdyPersistence` names no
edit. It still reaches `TabEdit` through `OdyApplication`, whose storage
interfaces it implements. So no candidate module could be left out of a
target's dependencies.

## Files and features that use less

A file is a smaller unit than a target, and many files use little. 338 of
the 765 files in the three targets reference the domain.

| Uses only | By the file's own references | Following the files it references |
| --- | --- | --- |
| Identities | 129 | 82 |
| Identities or theme values | 187 | 125 |
| Values, with no Archive record, context record or edit | 256 | 157 |

Brief 45 asks whether a feature that needs only Space identities can avoid
tab edits and Archive records. 102 files name `SpaceID`. 67 of them
reference no Archive record, context record or edit. 30 still reference
none once the files they use are followed.

Eight portable feature folders stay inside identities even then: Capture,
Dialogs, LittleOdy, Media, Peek, Profiles, SidebarPreviews and Switcher.
Themes and Toasts stay inside theme values. In the native target Themes,
Toasts, ToolTips, Updates and WindowContents use theme values alone. Every
other native feature folder reaches the context records and their edits
through the files it uses.

These files are compiled into `OdyApplication` and `Ody`. Both targets also
hold the stores and the features that edit them. Each keeps every domain
dependency whatever its files import.

What code uses alone is identities and theme values. The three models are
read together with the records: 31 of the 37 files that reference `Space`
also reference an Archive record, a context record or an edit. So do 30 of
the 45 that reference `Content`. 20 of the 21 that reference an Archive
record also reference a context record or an edit.

## Inside the module

| Group | References |
| --- | --- |
| Identity, themes | Nothing else in the module |
| Space | Identity, themes |
| Content, outline | Identity |
| Tab | Identity, content |
| Archive | Identity, content, tab, outline, records |
| Records | Identity, Space, content, tab, outline, Archive |
| Edits | Every other group |

Archive and records reference each other. `ContextRecords` holds the
Archive, and `closedTab(_:)` and `closedContent(_:detachedAs:)` read the
records to describe what a close keeps.

Edits write the nine collections of `ContextRecords`. Their setters are
internal to the module, so `apply(_:)` is the only way another target can
change a context's records. With records and edits in separate modules
those setters would become `package`. Any target could then assign `tabs`
or `membership` without a check.

## Splits considered

| Split | Domain modules | Edges from the three targets | Target that reaches less |
| --- | --- | --- | --- |
| One target | 1 | 3 | |
| Identities apart | 2 | 6 | None |
| Identities and theme values apart | 3 | 9 | None |
| Space, content and tab modules as in Dia, with records and edits over them | 6 | 18 | None |
| Records and edits apart | 2 | 5 | None |

Identities and theme values could move without a change of access, because
they reference nothing else. 129 files would import the identity module in
place of `OdyDomain` and 154 would import both. With Dia's boundaries 84 of
the 338 files would import three to five domain modules.

A narrower import would only limit the names a file can write. Swift
resolves a member without the file importing its module. Seven files use
`WindowTheme`, `TabLayout` or an identifier through a property and have no
`import OdyDomain`.

With records and edits apart `OdyPersistence` would not declare the edits
module and would still reach it through `OdyApplication`. The two stay
together whatever the targets need, for the setters above.

Build time gives no reason to split. On an 18-core M5 Pro a clean debug
build of `OdyStub`, packages included, took 51 seconds. A rebuild after
adding a `package` member to `TabEdit` took 9 seconds.

## What would change the decision

Feature targets would. If a feature folder became its own target, the ten
portable folders above could depend on an identity or theme module alone.
Extract identities first in that case: 283 of the 338 files reference them
and they reference nothing. Keep `ContextRecords`, its Archive and transfer
records, the invariants and `TabEdit` in one module in any layout.

## How it was measured

Build `OdyStub` and `OdyLive` in debug with the command in
`scripts/lib/bundle.sh`. The compiler writes an index of every symbol
occurrence under `.build/swift/out`. Read it with the toolchain's
`libIndexStore` and keep the occurrences of symbols that belong to
`OdyDomain`. A file reaches another when it references a symbol the other
defines. The target edges are from `swift package describe --type json`.

A search by name would miss a member used through a property and would count
other modules' names, such as SwiftUI's `Tab`. `ui/Sources` has no
conditional compilation, so a release build references the same symbols.

Following references works by file: a file that uses one member of another
counts as reaching everything the other references. The second column of
the file table is therefore a lower bound. Dia's module layout is taken from
the brief and was not inspected again.

## Left as it is

None of these changes what a target depends on. Each belongs to a change
that edits the files for another reason.

- 31 files import `OdyDomain` and reference nothing in it.
- 16 files of `OdyApplication` import `OdyApplication`, which the compiler
  ignores with a warning.
- `ContextReader`, `TransferPlan`, `ImportTranslation` and
  `LegacyTabConverter` import IdentifiedCollections to build a tab's
  contents. Their targets receive that package through `OdyDomain` and do
  not declare it. `--explicit-target-dependency-import-check` reports
  nothing under the default build system, so the manifest was compared with
  the imports by hand.
- 91 of the domain's 462 `package` declarations are referenced only inside
  it. Most are rejection and violation cases and record fields. Five are
  helper methods: `keepsAddress(_:)`, `subtreeDepth(of:)`,
  `position(among:)`, `settleLayout()` and `pendingTransfers(naming:)`.
