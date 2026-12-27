import AppKit
import SwiftUI

final class LittleWindowViewController: NSViewController {
    private let scope: WindowScope
    let card = ModalV2HostView()

    init(scope: WindowScope) {
        self.scope = scope
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        let content = NSHostingView(
            rootView: LittleWindowView(features: scope.features, host: StoreLittleWindowHost(scope: scope)))
        content.sizingOptions = []
        content.autoresizingMask = [.width, .height]
        content.wantsLayer = true
        content.layer?.masksToBounds = true
        card.wantsLayer = true
        card.autoresizingMask = [.width, .height]
        card.addSubview(content)
        view = KeyboardShortcutInterceptionView(keyBindings: scope.app.keyBindings)
        view.addSubview(card)
    }
}
