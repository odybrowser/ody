import OdyIdentity

extension WindowCoordinator {

    package func failed(_ key: ContentKey) -> Bool { failures[key] != nil }

    @discardableResult
    package func ensure(_ key: ContentKey, for window: WindowID, keepingFrame: Bool = true) -> Ensured {
        guard let runtime = runtimes[window] else { return .unavailable }
        if let entry = index.contents[key] {
            if entry.holder == window {
                wanted(key)
                if entry.phase == .live { retrievePeek(anchoredAt: key, for: runtime) }
                return entry.phase == .creating ? .creating : .held
            }
            guard runtime.accepts(key.context) else { return .unavailable }
            guard entry.phase == .creating else {
                return handOff(key, to: window, keepingFrame: keepingFrame).ensured
            }
            return join(key, as: window)
        }
        guard runtime.accepts(key.context) else { return .unavailable }
        let generation = index.reserve(key, for: window)
        wanted(key)
        failures[key] = nil
        creations[key] = PendingCreation(generation: generation, maker: window, requesters: [window])
        openBrowser(for: window, in: key.context)
        let handle = reopenHandles.removeValue(forKey: key)
        if handle == nil, recovering.contains(key) {
            awaitingHandle[key] = generation
        } else {
            make(key, generation: generation, for: window, restoring: handle)
        }
        return .creating
    }

    func make(_ key: ContentKey, generation: UInt64, for window: WindowID, restoring handle: ClosedPageSessionID?) {
        if handle != nil { creations[key]?.restoring = true }
        let engine = engine
        Task { [weak self] in
            let made = await engine.makePage(for: window, in: key.context, restoring: handle)
            guard let self else {
                made?.page.release()
                return
            }
            finish(key, generation: generation, with: made, restoring: handle, for: window)
        }
    }

    package func cancelCreation(_ key: ContentKey) {
        guard let pending = creations.removeValue(forKey: key) else { return }
        if pending.restoring { recovering.insert(key) }
        let holder = index.contents[key]?.holder
        index.clear(key, generation: pending.generation)
        if let holder { notify(holder) }
    }

    func join(_ key: ContentKey, as window: WindowID) -> Ensured {
        guard var pending = creations[key], let previous = index.contents[key]?.holder else { return .unavailable }
        if !pending.requesters.contains(window) { pending.requesters.append(window) }
        creations[key] = pending
        wanted(key)
        index.setHolder(window, of: key)
        notify(previous)
        notify(window)
        return .joined
    }

    private func finish(
        _ key: ContentKey, generation: UInt64, with made: MadePage<Engine.Page>?,
        restoring handle: ClosedPageSessionID?, for maker: WindowID
    ) {
        guard let pending = creations[key], pending.generation == generation,
            let entry = index.contents[key], entry.generation == generation, entry.phase == .creating
        else { return abandon(made, for: key, restoring: handle, madeFor: maker) }
        creations[key] = nil
        guard let made else {
            index.clear(key, generation: generation)
            failures[key] = generation
            abandon(nil, for: key, restoring: handle, madeFor: maker)
            return notify(entry.holder)
        }
        guard index.pages[made.page.id] == nil else {
            index.clear(key, generation: generation)
            return notify(entry.holder)
        }
        guard let holder = destination(of: made.page, for: key, intended: entry.holder, maker: pending.maker) else {
            index.clear(key, generation: generation)
            abandon(made, for: key, restoring: handle, madeFor: maker)
            return notify(entry.holder)
        }
        index.setHolder(holder, of: key)
        attach(made.page, as: .content(key.content), in: key.context, to: holder)
        if holder != entry.holder { notify(entry.holder) }
        notify(holder)
        runtimes[holder]?.host?.created(
            made.page, for: key.content, restored: made.restored, requesters: pending.requesters)
        for window in windows where window != holder {
            guard let host = runtimes[window]?.host, host.presents(key.content) else { continue }
            host.missed(made.page, for: key.content)
        }
    }

    private func destination(
        of page: Engine.Page, for key: ContentKey, intended: WindowID, maker: WindowID
    ) -> WindowID? {
        let showing = windows.filter { runtimes[$0]?.host?.presents(key.content) == true }
        var candidates: [WindowID] = []
        for window in [intended] + showing + [maker] where !candidates.contains(window) { candidates.append(window) }
        for window in candidates {
            guard let runtime = runtimes[window], runtime.accepts(key.context), let host = runtime.host,
                host.wants(key.content, in: key.context)
            else { continue }
            if window == maker { return window }
            openBrowser(for: window, in: key.context)
            if page.move(to: window) { return window }
        }
        return nil
    }
}
