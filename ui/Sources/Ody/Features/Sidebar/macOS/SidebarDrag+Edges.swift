import AppKit
import OdyApplication
import OdyDomain

extension SidebarDrag {
    func showPrevious() {
        guard !showsPrevious, let space = originSpace, sidebar.shownSpace == space, grab != nil, let previous,
            !leadContents.contains(previous), let current = sidebar.current(in: space),
            leadContents.contains(current)
        else { return }
        sidebar.perform(.select(previous))
        showsPrevious = true
    }

    func pagingOffset(at point: CGPoint) -> Int? {
        guard sidebarArea.width > 0, point.y >= sidebarArea.minY, point.y <= sidebarArea.maxY else { return nil }
        let x = point.x - sidebarArea.minX
        if x >= -80, x <= 20 { return -1 }
        if x >= sidebarArea.width - 20, x < sidebarArea.width + 30 { return 1 }
        return nil
    }

    func trackPagingEdge() {
        let offset = pagingOffset(at: location)
        if let edge = edgePaging, edge.offset == offset,
            hypot(location.x - edge.last.x, location.y - edge.last.y) <= 3
        {
            edgePaging?.last = location
            return
        }
        edgePaging?.timer.cancel()
        edgePaging = nil
        guard let offset else { return }
        let timer = Task { [weak self] in
            var dwell = 0.45
            while true {
                try? await Task.sleep(for: .seconds(dwell))
                guard !Task.isCancelled, let self, isActive, NSEvent.pressedMouseButtons != 0 else { return }
                page(by: offset)
                dwell = 1.06
            }
        }
        edgePaging = (offset, location, timer)
    }

    func trackDockHover() {
        let space = target?.dock
        if let hover = dockHover, hover.space == space,
            hypot(location.x - hover.last.x, location.y - hover.last.y) <= 2
        {
            dockHover?.last = location
            return
        }
        dockHover?.timer.cancel()
        dockHover = nil
        guard let space, space != sidebar.shownSpace else { return }
        let timer = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled, let self, isActive, NSEvent.pressedMouseButtons != 0 else { return }
            showPrevious()
            sidebar.perform(.showSpace(space))
        }
        dockHover = (space, location, timer)
    }

    func page(by offset: Int) {
        guard conditions().allowsPaging else { return }
        showPrevious()
        sidebar.perform(.pageSpace(by: offset))
        heldInsert = nil
        retarget()
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            if isActive { retarget() }
        }
    }
}
