import Foundation

package struct AnalyticsEvent: Codable, Equatable, Sendable {
    package let id: UUID
    package let name: String
    package let day: String
    package let appVersion: String
    package let appBuild: String
    package let properties: [String: String]

    private enum CodingKeys: String, CodingKey {
        case id, name, day, properties
        case appVersion = "app_version"
        case appBuild = "app_build"
    }

    package init(_ fact: AnalyticsFact, release: AppRelease, at now: Date) {
        id = UUID()
        name = fact.name
        day = AnalyticsCalendar.day(of: now)
        appVersion = release.version
        appBuild = release.build
        properties = fact.properties
    }
}

package struct AnalyticsUpload: Encodable, Sendable {
    package static let schema = 1
    package static let batchLimit = 20

    package let schema = AnalyticsUpload.schema
    package let installation: UUID
    package let events: [AnalyticsEvent]
}

package enum AnalyticsDelivery: Equatable, Sendable {
    case accepted
    case rejected
    case retry(after: TimeInterval?)
}

package typealias AnalyticsTransport = @Sendable (Data) async -> AnalyticsDelivery
