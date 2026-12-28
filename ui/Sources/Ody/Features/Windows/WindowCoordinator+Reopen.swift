import OdyIdentity

extension WindowCoordinator {
    package func stage(_ handles: [ContentID: ClosedPageSessionID], in context: ContextID) {
        for (content, handle) in handles {
            let key = ContentKey(context: context, content: content)
            if index.contents[key] == nil { reopenHandles[key] = handle }
        }
    }

    package func keepReopenHandles(where isOpen: (ContentKey) -> Bool) {
        reopenHandles = reopenHandles.filter { isOpen($0.key) }
    }
}
