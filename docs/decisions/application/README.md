# Application architecture

This is the target design for the product layer above [ODK](../../architecture/odk/README.mdx).
Start with the [product vocabulary](../vocabulary/README.md) for tabs,
content, pages and panes. Compare the [current UI](../../architecture/ui/README.mdx)
with the [migration plan](../migration/README.md) before changing a feature.

Ody keeps the Arc interactions documented for each feature. Dia informed the
choice of context stores, embedded tab contents and scoped controllers. The
contracts below are Ody decisions. Static inspection of Dia cannot establish
performance gains or guarantee how it handles every failure.

## Where decisions live

Before the [migration](../migration/README.md) `ApplicationDelegate` assembled
the app, `WindowModel` combined selection, page operations and feature
commands, and `SidebarStore` kept shared data, clients and window references
and reconciled every registered window after an edit. The design moves each
decision to the smallest owner that can enforce it.

```text
Application
├─ Profiles
│  └─ Browser context
│     └─ Tab store
│        └─ Spaces
├─ Space directory
├─ Shared features
├─ Storage and restoration
└─ Window coordinator
   └─ Window
      ├─ Selection
      ├─ Feature controllers
      ├─ Presentation host
      └─ Window × context
         ├─ Browser adapter
         ├─ Live content
         └─ Presentations
```

The Space directory orders references across stores. Each store owns
its Spaces and their containers. Downloads, preferences, import and
updates belong to the application and can outlive a window.

Each window keeps a controller for every context it uses. That controller
tracks live content by `ContentID` and tab presentations by `TabID`.
Several windows can share a context. A regular context keeps its records
when its last window closes. A private context releases them.

| Question | Start here |
| --- | --- |
| How does a split change from several tabs to one? | [Tab composition](../tab-composition/README.mdx#split-representation) |
| Which identities and relationships survive an edit? | [Domain](../domain/README.md) |
| Which objects retain each other? | [Controller ownership diagram](../ui-architecture/README.mdx#controller-ownership) |
| Who receives commands and owns ongoing work? | [Controllers](../controllers/README.md) |
| Who attaches a page and gives it focus? | [Presentation](../presentation/README.md) |
| What if an operation completes late or a close is refused? | [Lifecycle](../lifecycle/README.md) |
| What survives a restart or interrupted move? | [Persistence](../persistence/README.md) |
| Where should a Swift file live? | [Platforms and targets](../feature-folders/README.md) |

## Dependency direction

These are proposed SwiftPM targets. Each branch points to a dependency.
The application defines the interfaces it needs from storage and the engine.
The native assembly supplies their implementations.

```text
OdyLive → Ody + ODKLive
OdyStub → Ody + ODKStub

Ody
├─ OdyApplication
│  └─ OdyDomain
├─ OdyPersistence
│  └─ OdyApplication
└─ ODK
```

- **OdyDomain** contains identities, values, membership and validation.
  It stays [one target](../domain-modules/README.md).
- **OdyApplication** owns context stores, feature behavior, presentation state
  and the commands and queries callers can use.
- **OdyPersistence** maps validated values and changes to durable records.
  Only this target needs GRDB.
- **Ody** assembles the app, keeps its resources and hosts macOS renderers and
  adapters. The entry points supply the existing live or stub engine. Core and
  Chromium continue to implement browser infrastructure.

## A command and its consequences

When a user pins a split, the initiating feature sends one command with the
tab and destination. The owning store validates membership and moves one
item. The initiating controller can read the result immediately. The change
identifies which outlines and selections need reconciliation. Other windows
on the Space gain the pinned row without selecting it. The writer saves the
committed revision independently of any view.

An engine event follows the opposite route. A title update reaches the content
controller, which checks the reporting page and resolves the current owning
tab. The store applies the saved-address rules. Interested views get fresh
display values. A title change alone does not require a structural list edit.

## Technology choices

Use typed Swift values, Swift Collections for ordered membership and
Identified Collections for embedded contents. Use main-actor commands,
Observation for display state and asynchronous sequences for ongoing events.
Pass feature dependencies explicitly. Keep native SwiftUI and AppKit work
where it already fits. Introduce GRDB during the storage migration. Retain
existing Sparkle and domain-parsing integrations behind their current roles.

These choices leave room to change an individual renderer or storage adapter
without changing the product vocabulary. The migration introduces each
dependency with its first consumer.
