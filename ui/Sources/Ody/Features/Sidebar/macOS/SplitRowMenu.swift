import OdyApplication
import OdyDomain
import SwiftUI

struct SplitRowMenu: View {
    let sidebar: WindowSidebar
    let row: SplitRowState
    let changeIcon: () -> Void
    let rename: () -> Void

    var body: some View {
        let tab = row.tab
        Button("Share Split View…") {}.disabled(true)
        Divider()
        Button("Separate All Tabs") { sidebar.perform(.separateAll(tab)) }
        Button("Add Tab…") { sidebar.perform(.addPane(tab)) }
            .disabled(!row.canAddPane)
        Button(row.isVertical ? "Convert to Horizontal Split View" : "Convert to Vertical Split View") {
            sidebar.perform(.flipOrientation(tab))
        }
        Section("Tab Options") {
            ForEach(row.panes) { pane in
                Menu(pane.title) {
                    Button("Separate from Split View") { sidebar.perform(.separate(pane.content)) }
                    Divider()
                    Button("Archive Item") { sidebar.perform(.close(pane.content)) }
                }
            }
        }
        Divider()
        if row.isNamed {
            Button("Reset Name and Icon") { sidebar.perform(.resetSplitNameAndIcon(tab)) }
        }
        Button("Change Icon…", action: changeIcon)
        Button("Rename…", action: rename)
        Divider()
        Button("Duplicate") { sidebar.perform(.duplicateSplit(tab)) }
        Menu("Move to") {
            ForEach(row.destinations) { destination in
                Button(destination.name) { sidebar.perform(.moveSplit(tab, to: destination.space)) }
                    .disabled(!destination.isAllowed)
            }
            Divider()
            Button("New Space…") { sidebar.perform(.moveSplitToNewSpace(tab)) }
        }
        Divider()
        Button("Archive Item") { sidebar.perform(.closeSplit(tab)) }
    }
}
