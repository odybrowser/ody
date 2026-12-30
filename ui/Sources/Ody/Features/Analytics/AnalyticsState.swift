import Foundation

package struct AnalyticsState: Codable, Equatable, Sendable {
    package struct Day: Codable, Equatable, Sendable {
        package var date: String
        package var isActive = false
        package var features: Set<AnalyticsFeature> = []
        package var spacesCreated = 0
    }

    package struct Week: Codable, Equatable, Sendable {
        package var monday: String
        package var firstSpace: String?
        package var isCounted = false
    }

    package static let schema = 1
    package static let queueLimit = 100
    package static let keptDays = 7
    package static let dailySpaceLimit = 20

    package private(set) var schema = AnalyticsState.schema
    package let installation: UUID
    package private(set) var build: String
    package private(set) var day: Day?
    package private(set) var week: Week?
    package private(set) var queue: [AnalyticsEvent] = []
    package private(set) var failures = 0
    package private(set) var retryAt: Date?

    package init(enrolling evidence: EnrollmentEvidence, release: AppRelease, at now: Date) {
        installation = UUID()
        build = release.build
        add(evidence.fact(for: release.build), release, now)
    }

    package mutating func launched(_ release: AppRelease, at now: Date) {
        let earlier = build
        build = release.build
        roll(to: now)
        if AppRelease.isBuild(release.build, newerThan: earlier) {
            add(.updated(previousBuild: earlier), release, now)
        }
    }

    package mutating func activity(inSpace space: String, spaces: Int, release: AppRelease, at now: Date) {
        roll(to: now)
        if day?.isActive == false {
            day?.isActive = true
            add(.active(SpaceCountBucket(spaces)), release, now)
            for feature in (day?.features ?? []).sorted(by: { $0.rawValue < $1.rawValue }) {
                add(.featureUsed(feature), release, now)
            }
        }
        guard var counted = week, !counted.isCounted else { return }
        if let first = counted.firstSpace, first != space {
            counted.firstSpace = nil
            counted.isCounted = true
            add(.multipleSpacesUsed, release, now)
        } else {
            counted.firstSpace = space
        }
        week = counted
    }

    package mutating func feature(_ feature: AnalyticsFeature, release: AppRelease, at now: Date) {
        roll(to: now)
        guard day?.features.insert(feature).inserted == true, day?.isActive == true else { return }
        add(.featureUsed(feature), release, now)
    }

    package mutating func spaceCreated(_ source: SpaceCreationSource, release: AppRelease, at now: Date) {
        roll(to: now)
        guard let created = day?.spacesCreated, created < Self.dailySpaceLimit else { return }
        day?.spacesCreated = created + 1
        add(.spaceCreated(source), release, now)
    }

    package mutating func roll(to now: Date) {
        let today = AnalyticsCalendar.day(of: now)
        let monday = AnalyticsCalendar.monday(of: now)
        if day?.date != today { day = Day(date: today) }
        if week?.monday != monday { week = Week(monday: monday) }
        let oldest = AnalyticsCalendar.day(Self.keptDays, before: now)
        queue.removeAll { $0.day < oldest || $0.day > today }
    }

    package var batch: [AnalyticsEvent] { Array(queue.prefix(AnalyticsUpload.batchLimit)) }

    package mutating func settle(_ sent: [UUID], _ delivery: AnalyticsDelivery, at now: Date) {
        switch delivery {
        case .accepted, .rejected:
            queue.removeAll { sent.contains($0.id) }
            failures = 0
            retryAt = nil
        case .retry(let after):
            failures += 1
            retryAt = now.addingTimeInterval(Self.delay(afterFailures: failures, asked: after))
        }
    }

    package func wait(at now: Date) -> TimeInterval {
        min(max(0, retryAt?.timeIntervalSince(now) ?? 0), Self.longestDelay)
    }

    package static let longestDelay: TimeInterval = 6 * 60 * 60

    package static func delay(afterFailures failures: Int, asked: TimeInterval?) -> TimeInterval {
        let backoff = 60 * pow(2, Double(min(max(failures, 1), 10) - 1))
        return min(max(backoff, asked ?? 0), longestDelay)
    }

    private mutating func add(_ fact: AnalyticsFact, _ release: AppRelease, _ now: Date) {
        queue.append(AnalyticsEvent(fact, release: release, at: now))
        if queue.count > Self.queueLimit { queue.removeFirst(queue.count - Self.queueLimit) }
    }
}
