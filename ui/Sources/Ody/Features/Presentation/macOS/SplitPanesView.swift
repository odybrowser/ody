import OdyApplication
import SwiftUI

struct SplitPanesView<Pane: View, Pending: View>: View {
    private static var dropPreviewAnimation: Animation { .timingCurve(0.25, 0.46, 0.45, 0.94, duration: 0.21) }

    private let presentation: WindowPresentation
    private let pane: (PresentedPane, PaneFrame) -> Pane
    private let pending: () -> Pending
    @State private var dragStart: [Double]?
    @State private var opensSlot: Bool

    init(
        presentation: WindowPresentation, @ViewBuilder pane: @escaping (PresentedPane, PaneFrame) -> Pane,
        @ViewBuilder pending: @escaping () -> Pending
    ) {
        self.presentation = presentation
        self.pane = pane
        self.pending = pending
        if case .insert = presentation.proposal?.target {
            _opensSlot = State(initialValue: true)
        } else {
            _opensSlot = State(initialValue: false)
        }
    }

    var body: some View {
        let slots = presentation.slots
        let snapshot = presentation.snapshot
        let panes = snapshot?.panes ?? []
        let inSplit = snapshot?.isSplit == true
        let vertical = presentation.orientation == .vertical
        let stored = snapshot?.shares ?? [1]
        let resizes = slots.count == panes.count
        let shares = resizes ? stored : slots.map { _ in 1 / Double(slots.count) }
        let proposal = presentation.proposal
        let quiet = presentation.pending == nil && proposal == nil
        GeometryReader { geometry in
            let extent = Double(vertical ? geometry.size.height : geometry.size.width)
            let lengths = PaneMetrics.lengths(shares, in: extent)
            let resting = proposal == nil ? nil : PaneMetrics.lengths(stored, in: extent)
            let closedSlot = opensSlot && resting != nil ? slots.firstIndex(of: .proposal) : nil
            let closedGap = closedSlot.map { $0 < slots.count - 1 ? $0 : $0 - 1 }
            let layout = vertical ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
            layout {
                ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                    let length = Self.length(of: index, lengths: lengths, resting: resting, closedSlot: closedSlot)
                    Group {
                        switch slot {
                        case .pane(let shown):
                            let position = panes.firstIndex { $0.id == shown.id } ?? 0
                            let width = vertical ? geometry.size.width : CGFloat(lengths[index])
                            let rest = resting.map { CGFloat($0[min(position, $0.count - 1)]) }
                            pane(
                                shown,
                                PaneFrame(
                                    width: width, restingLength: rest, isVertical: vertical,
                                    isDropTarget: proposal?.target == .replace(position),
                                    isFocused: quiet && snapshot?.focused == shown.id, inSplit: inSplit))
                        case .pending:
                            pending()
                        case .proposal:
                            PaneDropSlot()
                        }
                    }
                    .frame(width: vertical ? nil : length, height: vertical ? length : nil)
                    .zIndex(slot.pane.map { $0.id == snapshot?.focused } == true ? 1 : 0)
                    if index < slots.count - 1, inSplit, resizes {
                        handle(at: index, lengths: lengths, vertical: vertical)
                    } else if index < slots.count - 1 {
                        let gap: CGFloat = index == closedGap ? 0 : PaneMetrics.handle
                        Color.clear.frame(width: vertical ? nil : gap, height: vertical ? gap : nil)
                    }
                }
            }
            .animation(Self.dropPreviewAnimation, value: proposal)
            .onChange(of: extent, initial: true) { presentation.extent = extent }
        }
        .onAppear { if opensSlot { withAnimation(Self.dropPreviewAnimation) { opensSlot = false } } }
        .onDisappear { presentation.cancelPreview() }
    }

    private static func length(of index: Int, lengths: [Double], resting: [Double]?, closedSlot: Int?) -> CGFloat {
        guard let closedSlot, let resting else { return CGFloat(lengths[index]) }
        if index == closedSlot { return 0 }
        return CGFloat(resting[min(index - (index > closedSlot ? 1 : 0), resting.count - 1)])
    }

    private func handle(at index: Int, lengths: [Double], vertical: Bool) -> some View {
        PaneHandle(isVertical: vertical)
            .zIndex(2)
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .onChanged { value in
                        let start = dragStart ?? lengths
                        dragStart = start
                        let moved = Double(vertical ? value.translation.height : value.translation.width)
                        if moved != 0 { presentation.resize(from: start, at: index, by: moved) }
                    }
                    .onEnded { value in
                        let moved = Double(vertical ? value.translation.height : value.translation.width)
                        if moved != 0, let dragStart {
                            presentation.resize(from: dragStart, at: index, by: moved)
                            presentation.commitPreview()
                        }
                        dragStart = nil
                    }
            )
            .simultaneousGesture(
                TapGesture(count: 2).onEnded {
                    withAnimation(.easeOut(duration: 0.19)) { _ = presentation.equalize(lengths, at: index) }
                }
            )
    }
}
