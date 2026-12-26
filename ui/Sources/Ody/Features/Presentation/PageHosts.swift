@MainActor
package final class PageHosts {
    package let ledger = PageHostLedger()
    package let readiness = PageReadinessBook()

    package init() {}
}
