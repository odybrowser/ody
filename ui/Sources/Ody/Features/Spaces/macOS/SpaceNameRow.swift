import AppKit
import OdyApplication
import OdyIdentity
import SwiftUI

struct SpaceNameRow: View {
    let features: WindowFeatures
    let layout: WindowLayoutController
    let space: SpaceEntry
    let outline: SidebarOutline?
    @State private var over = false
    @State private var hovering = false
    @State private var renaming = false
    @Environment(\.sidebarDrag) private var drag
    @Environment(\.theme) private var theme
    @Environment(\.holdsHover) private var holdsHover
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let hasPinned = outline?.holdsPinned == true
        let collapsed = hasPinned && outline?.isPinnedCollapsed == true
        let showsChevron = hasPinned && (hovering || collapsed)
        HStack(spacing: 0) {
            if showsChevron || space.icon != nil {
                Group {
                    if showsChevron {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(theme.sectionHeaderText)
                            .rotationEffect(.degrees(collapsed ? -90 : 0))
                            .animation(.easeOut(duration: 0.1), value: collapsed)
                    } else if let icon = space.icon {
                        SpaceIconGlyph(icon: icon)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.maxContrast)
                    }
                }
                .frame(width: 26, height: 26)
                .padding(.trailing, 5)
            }
            if renaming {
                InlineRenameField(
                    layout: layout, text: space.name, placeholder: "", weight: .semibold, showsDoneButton: true,
                    onCommit: commitRename, onCancel: { _ in renaming = false }
                )
            } else {
                Text(space.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.sectionHeaderText)
                    .lineLimit(1)
                    .onContinuousHover { phase in
                        guard !hasPinned else { return }
                        switch phase {
                        case .active: NSCursor.iBeam.set()
                        case .ended: NSCursor.arrow.set()
                        }
                    }
            }
            if !renaming { Spacer(minLength: 0) }
            if hovering, !renaming {
                PointerMenuButton {
                    SpaceMenu(features: features, layout: layout, space: space).make()
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(theme.tertiaryText)
                }
                .buttonStyle(CellButtonStyle())
                .odyToolTip("More")
            }
        }
        .padding(.leading, showsChevron || space.icon != nil ? 5 : 8)
        .animation(reduceMotion || space.icon != nil ? nil : .easeInOut(duration: 0.15), value: showsChevron)
        .padding(.trailing, 6)
        .frame(height: 36)
        .background(
            hasPinned && hovering && !renaming ? theme.itemFill : .clear,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .background {
            if drag?.target?.header == space.id, drag?.settling == false {
                Rectangle().fill(theme.maxContrast.opacity(0.5)).padding(.horizontal, -8)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard !renaming else { return }
            if hasPinned {
                features.spacePages.togglePinnedSection(of: space.id)
            } else {
                renaming = true
            }
        }
        .popover(
            isPresented: pickingIcon, attachmentAnchor: .rect(.rect(CGRect(x: 5, y: 5, width: 26, height: 26))),
            arrowEdge: .bottom
        ) {
            SpaceIconPicker(selection: space.icon) { icon in
                features.spaces.setIcon(icon, for: space.id)
                layout.iconPickerSpaceID = nil
            }
        }
        .onChange(of: pickingIcon.wrappedValue) { layout.setHold(.popover, $1) }
        .onPagedHover { over = $0 }
        .task(id: [over, holdsHover]) {
            guard over else { return hovering = false }
            guard hovering || !holdsHover else { return }
            try? await Task.sleep(for: .milliseconds(135))
            if !Task.isCancelled { hovering = true }
        }
        .frame(height: 38, alignment: .top)
    }

    private func commitRename(_ draft: String) {
        let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { features.spaces.rename(space.id, to: name) }
        renaming = false
    }

    private var pickingIcon: Binding<Bool> {
        Binding {
            layout.iconPickerSpaceID == space.id.rawValue
        } set: {
            if !$0, layout.iconPickerSpaceID == space.id.rawValue { layout.iconPickerSpaceID = nil }
        }
    }
}
