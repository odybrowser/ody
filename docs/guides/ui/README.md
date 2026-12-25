# Add a SwiftUI component

A component often needs permission to edit one value. Giving it access to
the entire window also gives it responsibility for finding that value and
choosing how to write it. A binding keeps those decisions in the parent.

In this local exercise, add a clear button beside the Space name field.
The text field and button should edit one draft. You can build and check
the change on the stub.

Follow [Create Space through the UI](../../architecture/ui/README.mdx#follow-create-space)
to see when the draft becomes shared.

## Locate the draft

[SpaceCreationState][state] holds the title being edited and derives
`canCreate` from the trimmed text. [SpaceCreationView][view] already
exposes a `title` binding. Its setter calls `model.updateSpaceCreation`.

The draft belongs to this window. Another window should only see a new
Space once [completeSpaceCreation][commit] inserts it through the shared
store. Clearing a field should never start a shared edit.

## Give the component one input

Add this private view at file scope in `SpaceCreationView.swift`.

```swift
private struct ClearSpaceNameButton: View {
    @Binding var title: String

    var body: some View {
        if !title.isEmpty {
            Button {
                title = ""
            } label: {
                Image(systemName: "xmark.circle.fill")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Clear Space name")
        }
    }
}
```

Inside the name card, place the following line after the text field’s
`.onSubmit` modifier, as a sibling of the field.

```swift
ClearSpaceNameButton(title: title)
```

The parent’s `title` already has type `Binding<String>`. A separate
`@State` copy in the button would let the two controls disagree. The
button has no need to know about profiles, persistence or ODK.

## Verify the boundary

Rebuild with `scripts/run.sh --stub` and open **New Space…**.

- An empty field should have no clear button. Entering a name should reveal
  it and enable **Create Space**.
- Clear the name. The field should empty, the button should disappear and
  creation should be disabled. Press Return to check the model’s guard too.
- Type only spaces. There is text to clear, but the name is still invalid.
  The control and the model intentionally answer different questions.
- Cancel during editing. No Space should have been added.

If a change needs to outlive the draft, move on to
[shared state and mutations](../../programming/state/README.mdx).

[state]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/SpaceCreation/SpaceCreationState.swift
[view]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SpaceCreation/SpaceCreationView.swift#L73-L172
[commit]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L2032-L2071
