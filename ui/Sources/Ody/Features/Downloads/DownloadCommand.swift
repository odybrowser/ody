package enum DownloadCommand: Hashable, Sendable {
    case open, copy, reveal, share(DownloadShareService), cancel, hide, trash

    package func action(on id: DownloadItem.ID) -> DownloadsAction {
        switch self {
        case .open: .open(id)
        case .copy: .copy(id)
        case .reveal: .reveal(id)
        case .share(let service): .share(id, service)
        case .cancel: .cancel(id)
        case .trash: .trash(id)
        case .hide: .remove(id)
        }
    }
}

package enum DownloadSurface: Sendable {
    case library, flyout, preview
}

package struct DownloadMenuEntry: Hashable, Sendable {
    package let command: DownloadCommand
    package let isEnabled: Bool
}

extension DownloadItem {
    package func allows(_ command: DownloadCommand) -> Bool {
        switch command {
        case .open: isFinished || isRunning
        case .copy, .reveal, .share, .trash: isFinished
        case .cancel: !isFinished && !hasEnded
        case .hide: true
        }
    }

    package func noun(on surface: DownloadSurface) -> String {
        let name = kind?.name
        guard surface == .library else { return name ?? "File" }
        return name ?? file.map(\.pathExtension).flatMap { $0.isEmpty ? nil : $0 } ?? "File"
    }

    package func menu(on surface: DownloadSurface, opensInApplication: Bool = false) -> [[DownloadMenuEntry]] {
        let sections: [[DownloadCommand]] =
            switch surface {
            case .library:
                [[.open, .copy, .reveal], isRunning ? [.cancel] : [], isFinished ? [.hide, .trash] : [.hide]]
            case .flyout where isFinished:
                [
                    [.copy], [.share(.message), .share(.airDrop)], (opensInApplication ? [.open] : []) + [.reveal],
                    [.hide, .trash],
                ]
            case .flyout: hasEnded ? [] : [[.cancel]]
            case .preview: [[.share(.message), .share(.airDrop), .reveal]]
            }
        return sections.filter { !$0.isEmpty }.map { section in
            section.map { DownloadMenuEntry(command: $0, isEnabled: allows($0)) }
        }
    }
}
