import Foundation

package struct LegacySourceFile: Codable, Hashable, Sendable {
    package let name: String
    package let bytes: Int?
    package let digest: String?

    package init(name: String, bytes: Int?, digest: String?) {
        self.name = name
        self.bytes = bytes
        self.digest = digest
    }
}

package struct LegacyImportRecord: Codable, Equatable, Sendable {
    package var importerVersion: Int
    package var importedAt: Date
    package var sources: [LegacySourceFile]
    package var accounting: [String: [String: Int]]
    package var issues: [String]

    package init(
        importerVersion: Int, importedAt: Date, sources: [LegacySourceFile], accounting: [String: [String: Int]],
        issues: [String]
    ) {
        self.importerVersion = importerVersion
        self.importedAt = importedAt
        self.sources = sources
        self.accounting = accounting
        self.issues = issues
    }
}

package struct LegacyMapping: Codable, Hashable, Sendable {
    package let sourceKind: String
    package let source: UUID
    package let scope: UUID?
    package let targetKind: String
    package let target: UUID
    package let profile: UUID?
    package let disposition: String

    package init(
        sourceKind: String, source: UUID, scope: UUID? = nil, targetKind: String, target: UUID, profile: UUID?,
        disposition: String
    ) {
        self.sourceKind = sourceKind
        self.source = source
        self.scope = scope
        self.targetKind = targetKind
        self.target = target
        self.profile = profile
        self.disposition = disposition
    }
}

package struct LegacyAttribute: Codable, Hashable, Sendable {
    package let source: UUID
    package let name: String
    package let value: String

    package init(source: UUID, name: String, value: String) {
        self.source = source
        self.name = name
        self.value = value
    }
}

package struct LegacyUnplaced: Codable, Hashable, Sendable {
    package let source: UUID
    package let kind: String
    package let reason: String
    package let payload: String

    package init(source: UUID, kind: String, reason: String, payload: String) {
        self.source = source
        self.kind = kind
        self.reason = reason
        self.payload = payload
    }
}

package struct LegacyImportContents: Equatable, Sendable {
    package var record: LegacyImportRecord
    package var mappings: [LegacyMapping]
    package var attributes: [LegacyAttribute]
    package var unplaced: [LegacyUnplaced]

    package init(
        record: LegacyImportRecord, mappings: [LegacyMapping], attributes: [LegacyAttribute],
        unplaced: [LegacyUnplaced]
    ) {
        self.record = record
        self.mappings = mappings
        self.attributes = attributes
        self.unplaced = unplaced
    }
}
