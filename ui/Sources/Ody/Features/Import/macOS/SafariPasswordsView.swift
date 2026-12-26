import AppKit
import ODK
import SwiftUI
import UniformTypeIdentifiers

struct SafariPasswordsView: View {
    let importPasswords: (URL) async -> PasswordsImportResult
    let dismiss: () -> Void
    let done: () -> Void

    private enum Upload: Equatable { case waiting, running, succeeded, failed(PasswordsImportResult) }
    @State private var upload = Upload.waiting
    @State private var showsHelp = false

    var body: some View {
        if showsHelp { help } else { sheet }
    }

    private var sheet: some View {
        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 16) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 62, height: 62)
                    .padding(.bottom, 1)
                Text("Stay logged in").font(.system(size: 17, weight: .bold)).foregroundStyle(ImportColor.title)
                    .frame(height: 21)
                Text(
                    "To use your Safari passwords in Ody, you’ll have to export them from Safari.\n\nOnce imported, your passwords will be encrypted locally on your computer and they’ll never be stored on our servers or shared with anyone else."
                )
                .font(.system(size: 16)).lineSpacing(4).foregroundStyle(ImportColor.body)
                .frame(width: 300, alignment: .leading).fixedSize(horizontal: false, vertical: true)
            }
            .padding([.leading, .top], 28)

            VStack(alignment: .leading, spacing: 25) {
                SafariExportStep(number: 1) { SafariExportWords.openSettings }
                VStack(alignment: .leading, spacing: 5) {
                    SafariExportStep(number: 2) {
                        SafariExportWords.clickPasswords
                        Text(", click ").padding(.trailing, -1)
                        SafariExportWords.more
                        Text(" and select").padding(.trailing, -1)
                        Text(" Export All Passwords").fontWeight(.semibold)
                    }
                    Button {
                        showsHelp = true
                    } label: {
                        Text("How do I find this?").font(.system(size: 14)).foregroundStyle(ImportColor.help)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).padding(.leading, 28)
                }
                SafariExportStep(number: 3) { Text("Upload your Passwords.csv file to Ody") }
            }
            .offset(x: 358, y: 90)

            target.offset(x: 358, y: 252)

            ImportCloseButton(action: dismiss).offset(x: 876, y: 28)

            HStack(spacing: 7) {
                ImportButton(title: "Maybe Later", primary: false, isEnabled: upload != .running, action: finish)
                ImportButton(title: "Done", isEnabled: upload != .running, action: finish)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            .padding(28)
        }
        .frame(width: 920, height: 540, alignment: .topLeading)
        .background(ImportColor.sheet)
    }

    private var target: some View {
        let shape = RoundedRectangle(cornerRadius: 20)
        let (symbol, words, ink, line): (String, String, Color, Color) =
            switch upload {
            case .waiting, .running:
                (
                    "key", "Drag or click here to upload\npasswords file", ImportColor.title,
                    ImportColor.dropTargetBorder
                )
            case .succeeded: ("checkmark.circle", "Success!", ImportColor.completedInk, ImportColor.completedInk)
            case .failed(let result):
                (
                    "exclamationmark.circle", "\(result.failure)\nDrag or click here to try another",
                    ImportColor.dropTargetError, ImportColor.dropTargetError
                )
            }
        return Button(action: choose) {
            VStack(spacing: 17.5) {
                if symbol == "key" {
                    Image(systemName: symbol).font(.system(size: 29)).foregroundStyle(ImportColor.key)
                        .frame(width: 19, height: 35)
                } else {
                    Image(systemName: symbol).font(.system(size: 28, weight: .semibold)).foregroundStyle(ink)
                        .frame(width: 29, height: 29)
                }
                Text(words).font(.system(size: 20, weight: .semibold)).foregroundStyle(ink)
                    .multilineTextAlignment(.center)
            }
            .padding(.bottom, 11.5)
            .frame(width: 460, height: 200)
            .background(upload == .succeeded ? ImportColor.completed : ImportColor.dropTarget, in: shape)
            .overlay(shape.stroke(line, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [7, 5])))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .dropDestination(for: URL.self) { files, _ in
            guard takesFile, let file = files.first, file.isFileURL else { return false }
            take(file)
            return true
        }
        .accessibilityLabel(words.replacingOccurrences(of: "\n", with: " "))
        .accessibilityIdentifier("keychainDropTarget")
    }

    private var takesFile: Bool { upload != .running && upload != .succeeded }

    private func finish() {
        if case .failed = upload { dismiss() } else { done() }
    }

    private func choose() {
        guard takesFile else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        if panel.runModal() == .OK, let file = panel.url { take(file) }
    }

    private func take(_ file: URL) {
        upload = .running
        Task {
            let result = await importPasswords(file)
            upload = result == .imported ? .succeeded : .failed(result)
        }
    }

    private var help: some View {
        ZStack(alignment: .topLeading) {
            Text("Exporting Safari Passwords").font(.system(size: 36, weight: .bold))
                .foregroundStyle(ImportColor.title).offset(x: 113, y: 88)
            SafariPasswordsExportIllustration().offset(x: 102, y: 176.5)
            ImportCloseButton { showsHelp = false }.offset(x: 914, y: 28)
        }
        .frame(width: 958, height: 687, alignment: .topLeading)
        .background(ImportColor.sheet)
    }
}

extension PasswordsImportResult {
    fileprivate var failure: String {
        switch self {
        case .imported: ""
        case .nothingImported: "No new passwords in that file"
        case .unreadable: "Ody couldn’t read that file"
        case .notPasswords: "That isn’t a passwords file"
        case .tooLarge: "That file is over 1000 KB"
        case .tooMany: "That file has over 3000 passwords"
        case .profileUnavailable: "This Profile can’t take passwords"
        }
    }
}

struct SafariExportStep<Words: View>: View {
    let number: Int
    var size: CGFloat = 14
    @ViewBuilder let words: Words

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text("\(number)").font(.system(size: 12, weight: .semibold)).foregroundStyle(ImportColor.stepNumber)
                .frame(width: 20, height: 20).background(ImportColor.dropTarget, in: Circle())
            HStack(spacing: 0) { words }.font(.system(size: size)).foregroundStyle(ImportColor.title)
                .padding(.top, 1.5)
        }
    }
}

enum SafariExportWords {
    @ViewBuilder static var openSettings: some View {
        Text("Open")
        Text("Safari").fontWeight(.semibold).padding(.leading, 2)
        Image(systemName: "chevron.right").font(.system(size: 13)).frame(width: 6.5)
            .padding(.leading, 3.5).padding(.trailing, 4)
        Text("Settings").fontWeight(.semibold)
    }

    @ViewBuilder static var clickPasswords: some View {
        Text("Click on ").padding(.trailing, -1)
        Text("Passwords").fontWeight(.semibold)
    }

    static var more: some View {
        Image(systemName: "ellipsis.circle").font(.system(size: 14)).frame(width: 14, height: 14)
            .padding(.horizontal, 1)
    }
}
