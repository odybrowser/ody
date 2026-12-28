import OdyIdentity

extension WindowCoordinator {
    func subscribe(_ page: Engine.Page) {
        let id = page.id
        guard subscriptions[id] == nil else { return }
        engine.began(page)
        let events = engine.events(of: page)
        subscriptions[id] = Task { [weak self] in
            for await event in events { self?.route(event, from: page) }
            self?.finished(id)
        }
    }

    private func route(_ event: Engine.PageEvent, from page: Engine.Page) {
        let id = page.id
        let signal = engine.signal(of: event, from: page)
        if case .closed = signal, isShuttingDown { return }
        if signal == .closeCancelled, let key = index.key(of: id), index.contents[key]?.phase == .closing {
            index.setPhase(.live, of: key)
        }
        if case .closed(let handle) = signal {
            noteOutcome(.closed(handle), of: id)
            reclosed(id, with: handle)
        }
        if signal == .input { noteInputForQuit(on: id) }
        if case .moved(let window) = signal { moved(id, to: window) }
        delivering = id
        if !engine.intercepts(event, from: page) {
            if let binding = index.pages[id], let host = runtimes[binding.window]?.host {
                host.received(event, from: page, as: binding.role)
            } else {
                engine.unclaimed(event, from: page)
            }
        }
        delivering = nil
        switch signal {
        case .closed:
            if index.pages[id] != nil { unbind(id) }
            resolveClose(of: id, as: .released)
        case .closeCancelled:
            recloseCancelled(id)
            resolveClose(of: id, as: .kept)
            if let key = index.key(of: id) { resumeHandoff(of: key) }
        case .moved, .input, .other: break
        }
    }

    private func finished(_ page: PageID) {
        subscriptions[page] = nil
        reclosing.removeValue(forKey: page)?.lost()
        engine.ended(page)
        if index.pages[page] != nil { unbind(page) }
    }
}
