#if DEBUG
    import AppKit
    import ODK
    import OdyApplication
    import SwiftUI

    extension ServiceRehearsal {
        private func windowModel(_ id: UUID) throws -> WindowModel {
            guard let model = legacy.windows.first(where: { $0.id == id }) else { throw Failure("no window") }
            return model
        }

        private func name(of page: UUID) -> String {
            legacy.windows.lazy.compactMap { $0.page(id: page) }.first?.url?.lastPathComponent
                ?? String(page.uuidString.prefix(4))
        }

        func media(_ action: String, window: UUID, page: UUID?, value: String?) throws -> Outcome {
            let model = try windowModel(window)
            let media = legacy.features.media
            func named() throws -> any Page {
                guard let page, let found = model.page(id: page) else { throw Failure("the step needs a page") }
                return found
            }
            switch action {
            case "state": break
            case "perform":
                guard let action = value.flatMap(PictureInPictureAction.init(rawValue:)) else {
                    throw Failure("unknown picture-in-picture action")
                }
                media.perform(action)
            case "open": media.openPictureInPicture(for: try named())
            case "closeControls": media.closeMediaControls(for: try named().id)
            default: throw Failure("unknown media action \(action)")
            }
            var outcome = Outcome()
            outcome.notes = [
                "sessions": media.state.map { "\(name(of: $0.key)):\($0.value)" }.sorted().joined(separator: " "),
                "shown": media.shownPage.map(name(of:)) ?? "none",
                "tray": media.trayPages.map(name(of:)).joined(separator: " "),
                "visible": media.visibleMediaControls(inPrivateWindow: model.sidebarContext == .incognito)
                    .map { "\(name(of: $0.page.id)):\($0.type)" }.joined(separator: " "),
                "front": model.frontPage.map { name(of: $0.id) } ?? "none",
            ]
            return outcome
        }

        func capture(_ action: String, window: UUID, value: String?) throws -> Outcome {
            let model = try windowModel(window)
            let capture = model.features.capture
            capture.pasteboard = pasteboard
            let selection = model.window?.contentView.flatMap { Self.first(RegionSelectionView.self, under: $0) }
            switch action {
            case "state": break
            case "makeKey": model.window?.makeKey()
            case "begin":
                let command: CaptureCommand? =
                    switch value {
                    case "region": .region
                    case "fullPage": .fullPage
                    case "portrait": .portrait
                    default: nil
                    }
                guard let command else { throw Failure("unknown capture command") }
                pasteboard.clearContents()
                capture.perform(command)
            case "drag":
                guard let selection, let window = selection.window else { throw Failure("no selection in progress") }
                let frame = selection.convert(selection.bounds, to: nil)
                func event(_ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat) throws -> NSEvent {
                    guard
                        let event = NSEvent.mouseEvent(
                            with: type,
                            location: NSPoint(x: frame.minX + frame.width * x, y: frame.minY + frame.height * y),
                            modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
                            pressure: 1)
                    else { throw Failure("no event") }
                    return event
                }
                selection.mouseDown(with: try event(.leftMouseDown, 0.25, 0.7))
                selection.mouseDragged(with: try event(.leftMouseDragged, 0.5, 0.4))
                selection.mouseUp(with: try event(.leftMouseUp, 0.6, 0.3))
            case "edit":
                guard let selection, let menu = Self.first(NSHostingView<CaptureActionMenu>.self, under: selection)
                else { throw Failure("no capture menu") }
                menu.rootView.edit()
            case "cancel": capture.cancel()
            case "discard":
                if case .screenshotCopied(let file) = model.features.toasts.toast?.message {
                    try? FileManager.default.removeItem(at: file)
                }
                model.dismissToast()
            default: throw Failure("unknown capture action \(action)")
            }
            let now = model.window?.contentView.flatMap { Self.first(RegionSelectionView.self, under: $0) }
            var outcome = Outcome()
            var toast = "none"
            if let type = model.features.toasts.toast?.message {
                if case .capture(let text) = type {
                    toast = text
                } else if case .screenshotCopied(let file) = type {
                    toast = "full page copied (\(file.pathExtension))"
                } else {
                    toast = "other"
                }
            }
            let menu = now.flatMap { Self.first(NSHostingView<CaptureActionMenu>.self, under: $0) }
            let panels = NSApp.windows.filter(\.isVisible).map(\.className)
            outcome.notes["key"] = "\(model.window?.isKeyWindow == true)"
            outcome.notes["selecting"] = "\(now != nil)"
            outcome.notes["result"] = "\(capture.holdsResult)"
            outcome.notes["menu"] = "\(menu != nil)"
            outcome.notes["editor"] = "\(panels.filter { $0.contains("PreviewPanel") }.count)"
            outcome.notes["popover"] = "\(panels.filter { $0.contains("Popover") }.count)"
            outcome.notes["toast"] = toast
            outcome.notes["pasteboard"] = (pasteboard.types ?? []).map(\.rawValue).sorted().joined(separator: " ")
            outcome.notes["library"] = "\(capture.library.items.count)"
            outcome.notes["front"] = model.frontPage.map { name(of: $0.id) } ?? "none"
            outcome.notes["fullscreen"] = model.pages.values.filter { $0.fullscreenOrigin != nil }
                .map { name(of: $0.id) }.sorted().joined(separator: " ")
            return outcome
        }

        private static func first<V: NSView>(_ type: V.Type, under view: NSView) -> V? {
            if let found = view as? V { return found }
            for child in view.subviews { if let found = first(type, under: child) { return found } }
            return nil
        }
    }
#endif
