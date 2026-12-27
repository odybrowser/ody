import AppKit
import SwiftUI

final class LegacyLittleWindowViewController: NSViewController {
    private let model: WindowModel

    init(model: WindowModel) {
        self.model = model
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    let card = ModalV2HostView()

    override func loadView() {
        let content = NSHostingView(
            rootView: LittleWindowView(features: model.features, host: LegacyLittleWindowHost(model: model)))
        content.sizingOptions = []
        content.autoresizingMask = [.width, .height]
        content.wantsLayer = true
        content.layer?.masksToBounds = true
        card.wantsLayer = true
        card.autoresizingMask = [.width, .height]
        card.addSubview(content)
        view = KeyboardShortcutInterceptionView(keyBindings: model.keyBindings)
        view.addSubview(card)
    }
}
