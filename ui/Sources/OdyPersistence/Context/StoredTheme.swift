import Foundation
import GRDB
import OdyDomain

enum StoredTheme {
    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    static func theme(in row: Row) throws -> WindowTheme? {
        guard row.hasColumn("theme"), let text: String = row["theme"] else { return nil }
        do {
            return try JSONDecoder().decode(WindowTheme.self, from: Data(text.utf8))
        } catch {
            throw StorageFault.invalid("space theme")
        }
    }
}

enum StoredChoices {
    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    static func choices(in row: Row) throws -> ManagedFolderChoices? {
        guard row.hasColumn("choices"), let text: String = row["choices"] else { return nil }
        do {
            return try JSONDecoder().decode(ManagedFolderChoices.self, from: Data(text.utf8))
        } catch {
            throw StorageFault.invalid("folder choices")
        }
    }
}
