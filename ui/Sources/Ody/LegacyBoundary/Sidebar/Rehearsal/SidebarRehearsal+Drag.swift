#if DEBUG
    import AppKit
    import OdyApplication
    import OdyDomain

    extension SidebarRehearsal {
        func drag(
            _ label: String, in window: WindowModel, item: UUID, members: [UUID], favorite: Bool, to spot: DragSpot
        ) async throws -> DragReport {
            guard let layout = window.window?.contentViewController as? WindowLayoutController else {
                throw RuntimeRehearsal.Failure("no layout for window \(window.id)")
            }
            let drag = window.sidebarDrag
            let grab = grab([item] + members.filter { $0 != item }, favorite: favorite, in: window)
            if drag.grab == nil {
                let rect = favorite ? grab.lead.tab.flatMap { drag.tiles[$0] } : drag.rows[grab.lead]?.rect
                guard let rect else { throw RuntimeRehearsal.Failure("no frame for \(item)") }
                let start = CGPoint(x: rect.midX, y: rect.midY)
                let previous = window.sidebar.shownSpace.flatMap(window.sidebar.current)
                drag.update(grab, at: start, start: start, previous: previous, layout: layout)
                drag.update(grab, at: CGPoint(x: start.x + 6, y: start.y + 6), start: start, layout: layout)
            }
            guard let point = spot.point(in: drag, lead: grab.lead, state: window.state) else {
                throw RuntimeRehearsal.Failure("no frame for the spot of \(label)")
            }
            drag.update(grab, at: point, start: point, layout: layout)
            try? await Task.sleep(for: .milliseconds(260))
            drag.update(grab, at: point, start: point, layout: layout)
            try? await Task.sleep(for: .milliseconds(320))
            return held(label, in: window)
        }

        func release(_ label: String, in window: WindowModel) async throws -> DragReport {
            guard let layout = window.window?.contentViewController as? WindowLayoutController else {
                throw RuntimeRehearsal.Failure("no layout for window \(window.id)")
            }
            var report = held(label, in: window)
            window.sidebarDrag.finish(layout: layout)
            try? await Task.sleep(for: .milliseconds(520))
            report.isHeld = window.sidebarDrag.grab != nil
            return report
        }

        func drop(
            _ label: String, in window: WindowModel, items: [UUID], favorite: Bool, at spot: DropSpot, stored: Bool
        ) throws -> DragReport {
            guard let shown = window.sidebar.shownSpace,
                let placement = spot.placement(shown: shown, state: window.state)
            else { throw RuntimeRehearsal.Failure("no placement for \(label)") }
            let grab = grab(items, favorite: favorite, in: window)
            var report = DragReport(label: label, isPrivate: RuntimePrivacy(legacy).hides(window: window.id))
            if !report.isPrivate { report.target = DragReport.describe(placement) }
            if case .join(let row, _) = placement { report.joins = window.sidebar.joinCount(grab, onto: row) }
            guard stored else {
                report.accepted = window.sidebar.accepts(.items(grab), at: placement)
                report.dropped = window.sidebar.drop(grab, at: placement)
                return report
            }
            report.storedAccepted = self.stored(for: window).accepts(.items(grab), at: placement)
            let commands = storedCommands(for: window)
            report.storedDropped = commands.drop(grab, at: placement)
            report.history = [commands.history.undo, commands.history.redo]
            return report
        }

        func storedCommands(for window: WindowModel) -> StoreSidebarCommands {
            if let kept = commands[window.id] { return kept }
            let made = StoreSidebarCommands(window: window.windowID, stores: stores)
            made.shownSpace = { [weak window] in window?.membership().shownSpace }
            made.shownTab = { [weak window, stores] in
                guard let membership = window?.membership(), let space = membership.shownSpace,
                    let content = membership.selection[space]
                else { return nil }
                return stores.store(owning: space)?.owner(of: content)
            }
            made.fallback = { [weak self] _ in self?.passedOn += 1 }
            commands[window.id] = made
            return made
        }

        private func grab(_ items: [UUID], favorite: Bool, in window: WindowModel) -> SidebarGrab {
            let all = items.map { LegacySidebarQueries.item($0, in: window.state) }
            let pinned = items.first.map { window.state.isPinnedItem($0) } ?? false
            return SidebarGrab(
                lead: all.first ?? .tab(TabID(UUID())), members: all.count > 1 ? all : [],
                origin: favorite ? .favorites : pinned ? .pinned : .ordinary)
        }

        private func held(_ label: String, in window: WindowModel) -> DragReport {
            let drag = window.sidebarDrag
            var report = DragReport(label: label, isPrivate: RuntimePrivacy(legacy).hides(window: window.id))
            report.isHeld = drag.grab != nil
            report.morph = Double(drag.morph)
            report.card = Double(drag.pageCard)
            guard !report.isPrivate else { return report }
            report.target = drag.target.map { DragReport.describe($0.placement) }
            report.line = drag.target?.line.map { [Double($0.minX), Double($0.minY), Double($0.width)] }
            report.proposal = window.presentation.proposal.map(DragReport.describe)
            return report
        }
    }
#endif
