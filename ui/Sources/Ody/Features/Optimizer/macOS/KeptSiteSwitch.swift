import Foundation
import OdyApplication
import OdyIdentity

@MainActor
struct KeptSiteSwitch {
    let sites: KeptSites
    let context: ContextID
    let url: URL

    var isKept: Bool { sites.keeps(url, in: context) }
    var isSetByProfile: Bool { context.isPrivate && sites.isSaved(url, for: context.profile) }

    func toggle() { sites.setKept(!isKept, url, in: context) }

    func explanation(memorySaverIsOn: Bool) -> String {
        let site = sites.entry(for: url) ?? "this site"
        if !memorySaverIsOn { return "Memory Saver is off. You can change this in Settings." }
        if isSetByProfile { return "This profile’s settings keep tabs on \(site) running." }
        if !isKept {
            return "Memory Saver may pause or unload tabs on \(site) when you have not used them for a while."
        }
        return context.isPrivate
            ? "Memory Saver leaves tabs on \(site) running until you close your Incognito windows."
            : "Memory Saver leaves tabs on \(site) running in this profile."
    }
}
