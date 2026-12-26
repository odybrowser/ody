import Foundation
import ODK

@MainActor
public enum StubControls {
    static var counts: [String: Int] = [:]
    private static var holdsCreations = false
    private static var failsCreations = false
    private static var held: [CheckedContinuation<Void, Never>] = []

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
        case "askPermission":
            guard let page else { return nil }
            page.askPermission([.notifications])
        case "alert":
            guard let page else { return nil }
            page.alert()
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
        state["moves"] = "\(StubPage.moves.accepted)"
        state["refusedMoves"] = "\(StubPage.moves.refused)"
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
