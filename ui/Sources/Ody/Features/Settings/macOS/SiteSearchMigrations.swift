import Foundation
import ODK
import OdyApplication

@MainActor
enum SiteSearchMigrations {
    static func seedOnce(in engine: any BrowserApplication) {
        SiteSearchSeed.once(listsEveryProfile: engine.listsEveryProfile) {
            for profileID in engine.allProfiles() { seed(engine.browserContext(id: profileID)) }
        }
    }

    static func seed(_ context: any BrowserContext) {
        for site in SearchEngine.enginesToAutoActivate { context.preferences.addSearchEngine(site.engine) }
    }
}
