import Foundation
import ODK
import OdyLiveFolders

enum GitHubPage {
    static let github = URL(string: "https://github.com")!

    static func document(_ response: ProfileDocument, path: String, missingMeansSignedOut: Bool = false) throws
        -> XMLDocument
    {
        guard response.url.scheme == "https", response.url.host == "github.com" else {
            throw LiveFolderError.unavailable
        }
        if response.status == 401 || (response.status == 200 && response.url.path == "/login")
            || (missingMeansSignedOut && response.status == 404)
        {
            throw LiveFolderError.signedOut
        }
        if let sso = ssoURL(response.url.absoluteString) { throw LiveFolderError.singleSignOn(sso) }
        guard response.status == 200, response.url.path == path, !response.body.isEmpty else {
            throw LiveFolderError.unavailable
        }
        let document = try XMLDocument(
            data: response.body, options: [.documentTidyHTML, .nodeLoadExternalEntitiesNever])
        if let node = try document.nodes(
            forXPath:
                "//*[@data-testid='global-sso-banner' or contains(concat(' ',normalize-space(@class),' '),' flash ')]//a/@href | //a[starts-with(@href,'/orgs/') and contains(@href,'/sso')]/@href"
        )
        .compactMap({ $0.stringValue.flatMap(ssoURL) }).first {
            throw LiveFolderError.singleSignOn(node)
        }
        return document
    }

    static func login(in document: XMLDocument) throws -> String {
        let login = try document.nodes(forXPath: "//meta[@name='octolytics-actor-login']/@content").first?.stringValue
        guard let login, !login.isEmpty else {
            let signedOut = try document.nodes(
                forXPath: "//body[contains(concat(' ',normalize-space(@class),' '),' logged-out ')]")
            throw signedOut.isEmpty ? LiveFolderError.unavailable : LiveFolderError.signedOut
        }
        return login
    }

    static func embedded(in document: XMLDocument, naming keys: [String]) throws -> [Data] {
        try document.nodes(forXPath: "//script[@type='application/json']").compactMap { script in
            guard let json = script.stringValue, keys.contains(where: { json.contains("\"\($0)\"") }) else {
                return nil
            }
            return Data(json.utf8)
        }
    }

    static func ssoURL(_ href: String) -> URL? {
        guard let url = URL(string: href, relativeTo: github)?.absoluteURL, url.scheme == "https",
            url.host == "github.com",
            url.user == nil, url.password == nil, url.port == nil
        else { return nil }
        let parts = url.path.split(separator: "/")
        return parts.count == 3 && parts.first == "orgs" && parts.last == "sso" ? url : nil
    }
}
