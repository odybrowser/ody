import AppKit
import OdyApplication
import SwiftUI

enum StatusTextTreatment { case regular, little, peek }

struct StatusText: Equatable {
    let text: String
    let outcome: LinkExplainedOutcome?
}

@MainActor
@Observable
final class StatusTextController {
    enum Style { case compact, expanded }
    enum PinPosition { case leading, trailing }

    private(set) var content: StatusText?
    private(set) var isVisible = false
    private(set) var style = Style.compact
    private(set) var pinPosition = PinPosition.leading
    @ObservationIgnored weak var container: NSView?
    @ObservationIgnored var pillWidth = 0.0
    @ObservationIgnored private var mouseMonitor: Any?
    @ObservationIgnored var treatment = StatusTextTreatment.regular
    @ObservationIgnored var modifierFlags: NSEvent.ModifierFlags = [] {
        didSet { if modifierFlags != oldValue { update() } }
    }
    @ObservationIgnored private var latest: String?
    @ObservationIgnored private var text: String?
    @ObservationIgnored private var statusText: StatusText?
    @ObservationIgnored private var throttle: Task<Void, Never>?
    @ObservationIgnored private var visibility: Task<Void, Never>?
    @ObservationIgnored private var expansion: Task<Void, Never>?
    @ObservationIgnored private var animationID: UUID?

    func receive(_ text: String?) {
        latest = text
        guard throttle == nil else { return }
        self.text = text
        modifierFlags = NSEvent.modifierFlags
        update()
        throttle = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(200))
            guard let self, !Task.isCancelled else { return }
            throttle = nil
            if latest != self.text { receive(latest) }
        }
    }

    func reset() {
        for task in [throttle, visibility, expansion] { task?.cancel() }
        (throttle, visibility, expansion) = (nil, nil, nil)
        (latest, text, statusText, animationID) = (nil, nil, nil, nil)
        (content, isVisible, style) = (nil, false, .compact)
        didHide()
    }

    private func update() {
        let statusText = text.flatMap { $0.isEmpty ? nil : StatusText(text: $0, outcome: outcome(of: $0)) }
        if let statusText { content = statusText }
        guard statusText != self.statusText else { return }
        self.statusText = statusText
        visibility?.cancel()
        visibility = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.5))
            if !Task.isCancelled { self?.show(statusText != nil) }
        }
        expansion?.cancel()
        guard let statusText else { return }
        expansion = Task { [weak self] in
            try? await Task.sleep(for: .seconds(statusText.outcome == nil ? 1.5 : 0))
            if !Task.isCancelled { self?.style = .expanded }
        }
    }

    private func show(_ visible: Bool) {
        let id = UUID()
        animationID = id
        if visible { willShow() }
        withAnimation(.timingCurve(0.25, 0.1, 0.25, 1, duration: 0.25)) {
            isVisible = visible
        } completion: { [weak self] in
            guard let self, animationID == id, !visible else { return }
            style = .compact
            didHide()
        }
    }

    private func willShow() {
        didHide()
        mouseMonitor = NSEvent.addLocalMonitorForEvents(matching: .mouseMoved) { [weak self] event in
            if let self, let container, event.window === container.window { avoidPointer(at: event.locationInWindow) }
            return event
        }
        if let point = container?.window?.mouseLocationOutsideOfEventStream { avoidPointer(at: point) }
    }

    private func didHide() {
        if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
        mouseMonitor = nil
    }

    private func avoidPointer(at windowPoint: CGPoint) {
        guard let container else { return }
        let point = container.convert(windowPoint, from: nil)
        let bounds = container.bounds
        let zone = CGSize(width: pillWidth + 20, height: 44)
        let y = container.isFlipped ? bounds.maxY - zone.height : bounds.minY
        let leading = CGRect(origin: CGPoint(x: bounds.minX, y: y), size: zone).contains(point)
        let trailing = CGRect(origin: CGPoint(x: bounds.maxX - zone.width, y: y), size: zone).contains(point)
        if leading && trailing { return }
        pinPosition = leading ? .trailing : .leading
    }

    private func outcome(of text: String) -> LinkExplainedOutcome? {
        guard let url = URL(string: text) else { return nil }
        let flags = LinkModifiers(modifierFlags)
        let isLittleEnabled = LittleBrowserPreferences.opensOnOptionCommandClick
        return switch treatment {
        case .regular:
            LinkExplainedOutcome.makeOnClick(
                url, flags, isLittleEnabled: isLittleEnabled,
                isPeekEnabled: !UserDefaults.standard.bool(forKey: "disableShiftClickToOpenLinksInModal"))
        case .little: LinkExplainedOutcome.makeOnClickInLittle(url, flags)
        case .peek: LinkExplainedOutcome.makeOnClickInPeek(url, flags, isLittleEnabled: isLittleEnabled)
        }
    }
}
