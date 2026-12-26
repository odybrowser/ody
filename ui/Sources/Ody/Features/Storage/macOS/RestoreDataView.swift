import OdyApplication
import SwiftUI

struct RestoreDataView: View {
    let points: [RestorePoint]
    let restore: (RestorePoint) -> Void
    let cancel: () -> Void
    @State private var selectedID: String?

    private var selected: RestorePoint? { points.first { $0.id == selectedID } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Backup:", selection: $selectedID) {
                Text(points.isEmpty ? "No backups yet" : "Choose a backup").tag(nil as String?)
                ForEach(points) { Text($0.label).tag(Optional($0.id)) }
            }
            .disabled(points.isEmpty)
            if let selected {
                if let contents = selected.contents {
                    Text("Backup can be restored").foregroundStyle(.green)
                    ScrollView {
                        Text(contents.outline)
                            .font(.system(size: 11))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                    }
                    .frame(height: 300)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.04)))
                } else {
                    Text("This backup can't be read").foregroundStyle(.red)
                }
            }
            HStack {
                Spacer()
                Button("Cancel", action: cancel).keyboardShortcut(.cancelAction)
                Button("Restore") { if let selected { restore(selected) } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(selected?.contents == nil)
            }
        }
        .padding(20)
        .frame(width: 520)
    }
}
