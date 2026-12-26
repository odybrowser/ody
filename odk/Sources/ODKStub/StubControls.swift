import Foundation
import ODK

@MainActor
public enum StubControls {
    static var counts: [String: Int] = [:]
    private static var holdsCreations = false
    private static var failsCreations = false
    private static var held: [CheckedContinuation<Void, Never>] = []
    private static var holdsDocuments = false
    private static var heldDocuments: [CheckedContinuation<Void, Never>] = []

    static func admitsDocument() async {
        counts["documents", default: 0] += 1
        if holdsDocuments { await withCheckedContinuation { heldDocuments.append($0) } }
    }

    static func admitsCreation() async -> Bool {
        counts["creations", default: 0] += 1
        if holdsCreations { await withCheckedContinuation { held.append($0) } }
        return !failsCreations
    }

    public static func perform(_ name: String, _ arguments: [String: String]) -> [String: String]? {
        let page = arguments["page"].flatMap(UUID.init(uuidString:)).flatMap { StubPage.open[$0] }
        let isOn = arguments["value"] != "false"
        switch name {
        case "refuseMoves":
            StubPage.refusesEveryMove = arguments["pages"] == "all"
            StubPage.refusedMoves = Set(
                (arguments["pages"] ?? "").split(separator: ",").compactMap { UUID(uuidString: String($0)) })
        case "holdCreations":
            holdsCreations = isOn
            if !isOn { release(held.count) }
        case "releaseCreations": release(arguments["count"].flatMap(Int.init) ?? held.count)
        case "failCreations": failsCreations = isOn
        case "holdDocuments":
            holdsDocuments = isOn
            if !isOn {
                let waiting = heldDocuments
                heldDocuments = []
                waiting.forEach { $0.resume() }
            }
        case "askBeforeClosing":
            guard let page else { return nil }
            page.asksBeforeClosing = isOn
        case "download":
            guard let page else { return nil }
            page.download()
        case "openLink":
            guard let page else { return nil }
            page.open(
                arguments["disposition"] == "background" ? .backgroundTab : .foregroundTab,
                asking: arguments["asks"] == "true")
        case "popup":
            guard let page else { return nil }
            page.openPopup()
        case "askPermission":
            guard let page else { return nil }
            page.askPermission([.notifications])
        case "alert":
            guard let page else { return nil }
            page.alert()
        case "describe":
            guard let page else { return nil }
            page.describe(
                title: arguments["title"], playing: arguments["playing"].map { $0 == "true" },
                symbol: arguments["symbol"])
        case "video":
            guard let page else { return nil }
            if page.isPlayingVideo != isOn { page.toggleVideo() }
        case "fullscreen":
            guard let page else { return nil }
            page.setFullscreen(arguments["origin"])
        case "holdRestores": StubRestores.holdsNew = isOn
        case "deliverRestore":
            guard let window = arguments["window"].flatMap(UUID.init(uuidString:)),
                let profile = arguments["profile"].flatMap(UUID.init(uuidString:))
            else { return nil }
            let sessions = (arguments["sessions"] ?? "").split(separator: ",").compactMap { Int32($0) }
            guard StubRestores.deliver(window: window, profile: profile, sessions: sessions) else { return nil }
        case "state": break
        default: return nil
        }
        return state
    }

    private static func release(_ count: Int) {
        let released = held.prefix(count)
        held.removeFirst(released.count)
        released.forEach { $0.resume() }
    }

    private static var state: [String: String] {
        var state = counts.mapValues(String.init)
        state["heldCreations"] = "\(held.count)"
        state["heldDocuments"] = "\(heldDocuments.count)"
        state["heldRestores"] = "\(StubRestores.held)"
        state["deliveredRestores"] = "\(StubRestores.delivered)"
        state["moves"] = "\(StubPage.moves.accepted)"
        state["refusedMoves"] = "\(StubPage.moves.refused)"
        state["dialogReplies"] = "\(StubPage.replies.dialogs)"
        state["permissionReplies"] = "\(StubPage.replies.permissions)"
        state["leaving"] = StubPage.leavingWindowIDs.map(\.uuidString).sorted().joined(separator: ",")
        for (window, checks) in StubPage.leaveChecks { state["leaveChecks \(window.uuidString)"] = "\(checks)" }
        for (id, page) in StubPage.open {
            state["page \(id.uuidString)"] = page.windowID.uuidString
            if StubPage.active(in: page.windowID) === page {
                state["active \(page.windowID.uuidString)"] = id.uuidString
            }
        }
        return state
    }
}
