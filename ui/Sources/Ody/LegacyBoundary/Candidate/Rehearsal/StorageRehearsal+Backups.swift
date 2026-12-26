#if DEBUG
    import AppKit
    import OdyApplication
    import OdyDomain
    import OdyPersistence

    extension StorageRehearsal {
        func restore(_ backup: String, direct: Bool) throws -> [String: String] {
            var notes: [String: String] = [:]
            if direct {
                guard let stored = storage.backups.list().first(where: { $0.id == backup }) else {
                    throw Failure("no backup \(backup)")
                }
                _ = try storage.restore(stored)
            } else {
                let source = storage.restoreData
                let points = source.points()
                for point in points { notes[point.id] = point.contents?.summary ?? "can't be read" }
                notes["current"] = source.current()
                guard let point = points.first(where: { $0.id == backup }) else { throw Failure("no backup \(backup)") }
                guard point.contents != nil else { throw Failure("can't be read \(backup)") }
                notes["outline"] = point.contents?.outline
                try source.restore(point)
            }
            notes["selected"] = (try? StorageSelection.read(storage.layout))?.generation.uuidString
            return notes
        }

        func damage(_ backup: String, _ mode: String) throws {
            guard let stored = storage.backups.list().first(where: { $0.id == backup }),
                let file = stored.manifest.files.first(where: { $0.kind == .context })
            else { throw Failure("no backup \(backup)") }
            let url = stored.url.appendingPathComponent(file.name)
            var data = try Data(contentsOf: url)
            switch mode {
            case "digest":
                data[data.count / 2] ^= 0xFF
                try data.write(to: url)
            case "content":
                data.replaceSubrange(
                    100..<min(data.count, 4096), with: Data(repeating: 0xA5, count: min(data.count, 4096) - 100))
                try data.write(to: url)
                let manifestURL = stored.url.appendingPathComponent("manifest.json")
                var text = try String(contentsOf: manifestURL, encoding: .utf8)
                let digest = LegacySource.digest(of: data)
                text = text.replacingOccurrences(of: file.digest, with: digest)
                try text.write(to: manifestURL, atomically: true, encoding: .utf8)
            default: throw Failure("unknown damage \(mode)")
            }
        }

        func reopen(_ window: WindowID?, into outcome: inout Outcome) throws -> WindowModel? {
            let closed = storage.closedWindows
            guard let saved = window.map({ closed.reopen($0) }) ?? closed.reopenLast() else {
                outcome.notes["reopened"] = "none"
                return nil
            }
            outcome.notes["reopened"] = "\(saved.id)"
            let space = saved.shownSpace ?? storage.stores.directory.references.first?.space
            guard let space else { throw Failure("no Space to show") }
            let selected = saved.selection[space].map { $0.focus?.rawValue ?? $0.tab.rawValue }
            return shell.reopen(
                WindowRecord(
                    id: saved.id.rawValue, style: .standard(sidebarContext: .global), selectedSpaceID: space.rawValue,
                    sidebarMode: legacy.sidebarViewPreferences.sidebarMode,
                    sidebarWidth: legacy.sidebarViewPreferences.sidebarWidth, lastActiveDates: [:], createdDates: [:],
                    collapsedPinnedSpaces: [], selectedTabID: selected))
        }
    }
#endif
