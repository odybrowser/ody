import Foundation
import OdyAnalytics

extension AnalyticsClient {
    static let endpointKey = "OdyAnalyticsEndpoint"
    static let releaseIdentifier = "org.odybrowser.Ody"
    static let releaseEndpoint = "https://metrics.odybrowser.com/v1/events"

    static func live(directory: URL, bundle: Bundle = .main) -> AnalyticsClient {
        let value: (String) -> String = { bundle.object(forInfoDictionaryKey: $0) as? String ?? "" }
        return AnalyticsClient(
            directory: directory,
            release: AppRelease(version: value("CFBundleShortVersionString"), build: value("CFBundleVersion")),
            transport: endpoint(value(endpointKey), identifier: bundle.bundleIdentifier).map(transport),
            doNotTrack: ProcessInfo.processInfo.environment["DO_NOT_TRACK"] == "1")
    }

    static func endpoint(_ text: String, identifier: String?) -> URL? {
        guard let url = URL(string: text) else { return nil }
        if identifier == releaseIdentifier { return text == releaseEndpoint ? url : nil }
        let isLocal = url.scheme == "http" && ["127.0.0.1", "localhost"].contains(url.host() ?? "")
        return isLocal && url.user == nil ? url : nil
    }

    static func transport(to endpoint: URL) -> AnalyticsTransport {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.urlCredentialStorage = nil
        configuration.timeoutIntervalForRequest = 15
        configuration.httpAdditionalHeaders = ["User-Agent": "Ody", "Accept-Language": "en", "Accept": "*/*"]
        let session = URLSession(configuration: configuration, delegate: SameEndpoint(), delegateQueue: nil)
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
            case 300..<400, 408, 429, 500...:
                return .retry(after: response.value(forHTTPHeaderField: "Retry-After").flatMap(TimeInterval.init))
            default: return .rejected
            }
        }
    }
}

private final class SameEndpoint: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? { nil }
}
