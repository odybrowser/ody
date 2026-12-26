#if DEBUG
    import AppKit

    @MainActor
    enum RehearsalPause {
        static func endEvent() async {
            let event = NSEvent.otherEvent(
                with: .applicationDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
                context: nil, subtype: 0, data1: 0, data2: 0)
            if let event { NSApp.postEvent(event, atStart: false) }
            try? await Task.sleep(for: .milliseconds(40))
        }
    }
#endif
