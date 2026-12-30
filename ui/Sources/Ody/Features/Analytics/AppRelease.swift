import Foundation

package struct AppRelease: Equatable, Sendable {
    package let version: String
    package let build: String

    package init(version: String, build: String) {
        self.version = version
        self.build = build
    }

    package static func isBuild(_ build: String, newerThan earlier: String) -> Bool {
        isNumber(build) && isNumber(earlier) && earlier.compare(build, options: .numeric) == .orderedAscending
    }

    private static func isNumber(_ build: String) -> Bool {
        !build.isEmpty && build.count <= 10 && build.allSatisfy { $0.isASCII && $0.isNumber }
    }
}

package struct EnrollmentEvidence: Equatable, Sendable {
    package enum Storage: Sendable { case fresh, existing, migrated, unknown }

    package var storage: Storage
    package var previousBuild: String?

    package init(storage: Storage, previousBuild: String?) {
        self.storage = storage
        self.previousBuild = previousBuild
    }

    package static let unknown = EnrollmentEvidence(storage: .unknown, previousBuild: nil)

    package func fact(for build: String) -> AnalyticsFact {
        let earlier = previousBuild.flatMap { AppRelease.isBuild(build, newerThan: $0) ? $0 : nil }
        switch storage {
        case .fresh: return .enrolled(previousBuild == nil ? .new : .unknown, previousBuild: nil)
        case .migrated: return .enrolled(.existing, previousBuild: earlier)
        case .existing: return .enrolled(earlier == nil ? .unknown : .existing, previousBuild: earlier)
        case .unknown: return .enrolled(.unknown, previousBuild: nil)
        }
    }
}
