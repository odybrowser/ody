import Foundation
import OdyAnalytics

extension AnalyticsClient {
    static let endpointKey = "OdyAnalyticsEndpoint"
    static let releaseIdentifier = "org.odybrowser.Ody"

    static func live(directory: URL, bundle: Bundle = .main) -> AnalyticsClient {
        let value: (String) -> String = { bundle.object(forInfoDictionaryKey: $0) as? String ?? "" }
        return AnalyticsClient(
            directory: directory,
            release: AppRelease(version: value("CFBundleShortVersionString"), build: value("CFBundleVersion")),
            transport: endpoint(value(endpointKey), identifier: bundle.bundleIdentifier).map(transport),
            doNotTrack: ProcessInfo.processInfo.environment["DO_NOT_TRACK"] == "1")
    }

    static func endpoint(_ text: String, identifier: String?) -> URL? {
        guard let url = URL(string: text), let host = url.host(), url.user == nil else { return nil }
        let isLocal = url.scheme == "http" && ["127.0.0.1", "localhost"].contains(host)
        let isRelease = url.scheme == "https" && identifier == releaseIdentifier
        return isLocal || isRelease ? url : nil
    }

    static func transport(to endpoint: URL) -> AnalyticsTransport {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.urlCredentialStorage = nil
        configuration.timeoutIntervalForRequest = 15
        configuration.httpAdditionalHeaders = ["User-Agent": "Ody", "Accept-Language": "en", "Accept": "*/*"]
        let session = URLSession(configuration: configuration)
        return { body in
            var request = URLRequest(url: endpoint)
            request.httpMethod = "POST"
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            guard let response = try? await session.data(for: request).1 as? HTTPURLResponse else {
                return .retry(after: nil)
            }
            switch response.statusCode {
            case 200..<300: return .accepted
            case 408, 429, 500...:
                return .retry(after: response.value(forHTTPHeaderField: "Retry-After").flatMap(TimeInterval.init))
            default: return .rejected
            }
        }
    }
}
