import XCTest

@testable import lockinput

@MainActor
final class LockSchedulerTests: XCTestCase {
    func testRunLoopFiresOneShotAndIgnoresCancelledAction() {
        let scheduler = MainRunLoopScheduler()
        let fired = expectation(description: "One-shot lock check")
        let cancelled = scheduler.schedule(after: 0.01) { XCTFail("Cancelled action ran") }
        cancelled.cancel()

        let scheduled = scheduler.schedule(after: 0.04) { fired.fulfill() }
        withExtendedLifetime(scheduled) {
            wait(for: [fired], timeout: 2)
        }
    }
}
