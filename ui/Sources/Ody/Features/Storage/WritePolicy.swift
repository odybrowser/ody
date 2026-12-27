package struct WritePolicy: Equatable, Sendable {
    package var delay: Duration = .milliseconds(500)
    package var maximumWait: Duration = .seconds(2)
    package var retryDelay: Duration = .seconds(1)
    package var maximumRetryDelay: Duration = .seconds(30)
    package var pendingLimit = 256
    package var sustainedFailures = 3

    package init() {}

    package func retryDelay(after failures: Int) -> Duration {
        let doubled = retryDelay * (1 << min(max(failures - 1, 0), 10))
        return min(doubled, maximumRetryDelay)
    }
}
