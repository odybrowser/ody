import AppKit
import OdyApplication
import SwiftUI

@MainActor
final class RestoreDataController: NSWindowController {
    private let source: () -> RestoreDataSource
    private let relaunch: () -> Void

    init(source: @escaping () -> RestoreDataSource, relaunch: @escaping () -> Void) {
        self.source = source
        self.relaunch = relaunch
        let window = NSWindow(
            contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Restore Data"
        window.isReleasedWhenClosed = false
        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func show() {
        guard let window else { return }
        let source = source()
        let view = RestoreDataView(points: source.points()) { [weak self] in
            self?.confirm($0, from: source)
        } cancel: { [weak self] in
            self?.close()
        }
        let wasVisible = window.isVisible
        window.contentViewController = NSHostingController(rootView: view)
        if !wasVisible { window.center() }
        showWindow(nil)
        window.makeKeyAndOrderFront(nil)
    }

    private func confirm(_ point: RestorePoint, from source: RestoreDataSource) {
        guard let contents = point.contents else { return }
        let alert = NSAlert()
        alert.messageText = "Restore the sidebar from \(point.when)?"
        alert.informativeText =
            "Ody quits and comes back with that sidebar, \(contents.summary). Your current sidebar, "
            + "\(source.current()), is kept as a backup you can restore the same way."
        alert.addButton(withTitle: "Restore")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            try source.restore(point)
            relaunch()
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}

extension RestorePoint {
    var when: String { date.formatted(date: .abbreviated, time: .standard) }
    var label: String { "\(when) · \(contents?.summary ?? "can't be read")" }
}
