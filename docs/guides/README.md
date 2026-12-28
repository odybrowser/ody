# Development guides

Choose a guide by the boundary your change crosses. Start with an existing
operation and follow its callers before introducing a new API.

<a id="work-in-the-mac-app"></a>

## Work in the UI layer

| Goal | Guide |
| --- | --- |
| Give an existing command a new entry point | [Make your first change](first-change/README.md) |
| Trace an interaction to its Swift implementation | [UI code examples](ui-examples/README.mdx) |
| Edit a draft from a SwiftUI view | [Add a SwiftUI component](ui/README.md) |
| Introduce a rule shared across windows | [Add a mutation](../programming/state/README.mdx#add-a-mutation) |
| Store a value across launches | [Add a saved field](../programming/persistence/README.md#add-a-saved-field) |
| Start a feature folder that the manifest and the targets accept | [Add a feature](../architecture/checks/README.md#add-a-feature) |

## Cross the engine boundary

| Goal | Guide |
| --- | --- |
| Tell a window decision from a page command | [Trace the Back command](go-back/README.md) |
| Add a protocol requirement and cover both adapters | [Add an ODK capability](engine/README.md) |
| Handle a callback that can outlive the initiating window | [Events and concurrency](../programming/events/README.md) |
| Expose an engine operation or modify upstream behavior | [Extend Core or patch Chromium](chromium/README.md) |

Finish with [verification and pull requests](verification/README.md).
If you're unsure which layer to change, start with the
[architecture map](../architecture/README.md).
