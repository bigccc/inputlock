import XCTest

@testable import lockinput

@MainActor
final class InputMethodManagerTests: XCTestCase {
    func testRejectedSourceNeverBecomesTheSavedLock() {
        let fixture = LockFixture()
        fixture.client.selection = .reject

        fixture.manager.lockInputSource(.pinyin)

        XCTAssertFalse(fixture.manager.isLocked)
        XCTAssertNil(fixture.preferences.restoreCandidateInputSourceID)
        XCTAssertEqual(fixture.client.selections, ["pinyin"])
    }

    func testReEnablingRestoreSavesTheExistingLock() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.manager.setRestoreOnLaunchEnabled(false)
        XCTAssertNil(fixture.preferences.restoreCandidateInputSourceID)

        fixture.manager.setRestoreOnLaunchEnabled(true)

        XCTAssertEqual(fixture.preferences.restoreCandidateInputSourceID, "pinyin")
    }

    func testDelayedEnforcementRespectsCapsLockEvenWithoutAnotherNotification() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.change(to: .abc)
        fixture.client.isCapsLockEnabled = true
        fixture.clock.advance(0.15)

        XCTAssertEqual(fixture.client.current, .abc)
        XCTAssertEqual(fixture.client.selections, ["pinyin"])
    }

    func testRemovalStopsQueryingAndKeepsTheTargetForRecovery() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.client.sources = [.abc]
        fixture.client.current = .abc
        fixture.manager.availableInputSourcesDidChange()
        let queries = fixture.client.listQueries
        for _ in 0..<10 { fixture.manager.handleInputSourceChange() }

        XCTAssertEqual(fixture.client.listQueries, queries)
        XCTAssertEqual(fixture.preferences.restoreCandidateInputSourceID, "pinyin")
        XCTAssertEqual(fixture.client.selections, ["pinyin"])
    }

    func testAcceptedRequestWaitsForConfirmationBeforeSaving() {
        let fixture = LockFixture()
        fixture.client.selection = .delay
        fixture.manager.lockInputSource(.pinyin)
        XCTAssertEqual(fixture.manager.status, .selecting)
        XCTAssertNil(fixture.preferences.restoreCandidateInputSourceID)

        fixture.clock.advance(0.1)
        fixture.change(to: .pinyin)
        fixture.clock.advance(1)

        XCTAssertEqual(fixture.manager.status, .locked)
        XCTAssertEqual(fixture.preferences.restoreCandidateInputSourceID, "pinyin")
        XCTAssertEqual(fixture.client.selections, ["pinyin"])
    }

    func testTimedOutChangePreservesPreviousLockAndCanBeRetried() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.client.selection = .delay
        fixture.manager.lockInputSource(.japanese)
        fixture.clock.advance(1)

        XCTAssertEqual(fixture.manager.selectionFailure, .japanese)
        XCTAssertEqual(fixture.manager.lockedInputSource, .pinyin)
        XCTAssertEqual(fixture.preferences.restoreCandidateInputSourceID, "pinyin")

        fixture.client.selection = .accept
        fixture.manager.retry()
        XCTAssertNil(fixture.manager.selectionFailure)
        XCTAssertEqual(fixture.manager.lockedInputSource, .japanese)
        XCTAssertEqual(fixture.preferences.restoreCandidateInputSourceID, "jp")
    }

    func testUnlockCancelsBothPendingSelectionAndAutomaticCorrection() {
        let fixture = LockFixture()
        fixture.client.selection = .delay
        fixture.manager.lockInputSource(.pinyin)
        fixture.manager.unlock()
        fixture.change(to: .pinyin)
        fixture.clock.advance(1)
        XCTAssertNil(fixture.manager.lockedInputSource)
        XCTAssertNil(fixture.preferences.restoreCandidateInputSourceID)

        fixture.client.selection = .accept
        fixture.manager.lockInputSource(.pinyin)
        fixture.change(to: .abc)
        fixture.manager.unlock()
        fixture.clock.advance(5)

        XCTAssertEqual(fixture.manager.status, .unlocked)
        XCTAssertEqual(fixture.client.current, .abc)
        XCTAssertEqual(fixture.client.selections, ["pinyin"])
        XCTAssertEqual(fixture.clock.pendingCount, 0)
    }

    func testChangingTargetCancelsStaleCorrection() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.change(to: .abc)
        fixture.manager.lockInputSource(.japanese)
        fixture.clock.advance(10)
        XCTAssertEqual(fixture.client.current, .japanese)
        XCTAssertEqual(fixture.client.selections, ["pinyin", "jp"])
    }

    func testTemporaryEnglishEndsEvenWhenCapsOffHasNoNotification() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.client.isCapsLockEnabled = true
        fixture.change(to: .abc)
        fixture.clock.advance(1)
        XCTAssertEqual(fixture.manager.status, .temporaryASCII)
        XCTAssertEqual(fixture.client.current, .abc)

        fixture.client.isCapsLockEnabled = false
        fixture.clock.advance(0.5)
        XCTAssertEqual(fixture.client.current, .pinyin)
        XCTAssertEqual(fixture.manager.status, .locked)
    }

    func testRemovalCancelsQueuedWorkAndReEnablingTheSourceRestoresLock() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.change(to: .abc)
        fixture.client.sources = [.abc]
        fixture.manager.availableInputSourcesDidChange()
        fixture.clock.advance(120)
        XCTAssertEqual(fixture.manager.status, .unavailable)
        XCTAssertEqual(fixture.clock.pendingCount, 0)
        XCTAssertEqual(fixture.client.selections, ["pinyin"])

        fixture.client.sources.append(.pinyin)
        fixture.manager.availableInputSourcesDidChange()
        fixture.clock.advance(0.1)
        XCTAssertEqual(fixture.manager.status, .locked)
        XCTAssertEqual(fixture.client.current, .pinyin)
    }

    func testRejectedAutomaticSwitchStopsAfterThreeRequests() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.client.selection = .reject
        fixture.change(to: .abc)
        fixture.clock.advance(60)

        XCTAssertEqual(fixture.manager.status, .blocked)
        XCTAssertEqual(fixture.client.selections.count, 4)
        XCTAssertEqual(fixture.clock.pendingCount, 0)
        fixture.client.selection = .accept
        fixture.manager.retry()
        XCTAssertEqual(fixture.manager.status, .locked)
        XCTAssertEqual(fixture.client.current, .pinyin)
    }

    func testRepeatedExternalSwitchesCannotStartAnEndlessLoop() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        for _ in 0..<50 {
            fixture.change(to: .abc)
            fixture.clock.advance(0.1)
        }
        XCTAssertEqual(fixture.manager.status, .blocked)
        XCTAssertEqual(fixture.client.selections.count, 4)
        XCTAssertEqual(fixture.clock.pendingCount, 0)
    }

    func testStableLockUsesSparseChecksAndRecoversMissedNotifications() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        let initial = fixture.client.currentQueries
        fixture.clock.advance(60)
        XCTAssertLessThanOrEqual(fixture.client.currentQueries - initial, 20)
        fixture.client.current = .abc
        fixture.clock.advance(3.2)
        XCTAssertEqual(fixture.client.current, .pinyin)
    }

    func testLostSourceAtStartupEventuallyAppears() {
        let fixture = LockFixture(savedID: "pinyin") { $0.sources = [.abc] }
        fixture.clock.advance(10)
        XCTAssertEqual(fixture.manager.status, .restoring)
        fixture.client.sources.append(.pinyin)
        fixture.clock.advance(1)
        XCTAssertEqual(fixture.manager.status, .locked)
        XCTAssertEqual(fixture.client.current, .pinyin)
        XCTAssertEqual(fixture.client.selections, ["pinyin"])
    }

    func testStartupDoesNotOverwriteManualChoice() {
        let fixture = LockFixture(savedID: "pinyin") { $0.sources = [.abc, .japanese] }
        fixture.manager.lockInputSource(.japanese)
        fixture.client.sources.append(.pinyin)
        fixture.clock.advance(30)
        XCTAssertEqual(fixture.manager.lockedInputSource, .japanese)
        XCTAssertEqual(fixture.preferences.restoreCandidateInputSourceID, "jp")
    }

    func testUnconfirmedStartupRestoreIsBoundedAndCanBeCancelled() {
        let fixture = LockFixture(savedID: "pinyin") { $0.selection = .delay }
        fixture.clock.advance(30)
        XCTAssertEqual(fixture.manager.status, .restoreUnavailable)
        XCTAssertFalse(fixture.manager.isLocked)
        XCTAssertEqual(fixture.client.selections.count, 3)
        XCTAssertEqual(fixture.clock.pendingCount, 0)
        fixture.manager.retry()
        fixture.manager.setRestoreOnLaunchEnabled(false)
        fixture.clock.advance(30)
        XCTAssertEqual(fixture.manager.status, .unlocked)
        XCTAssertNil(fixture.preferences.restoreCandidateInputSourceID)
        XCTAssertEqual(fixture.clock.pendingCount, 0)
    }

    func testRejectsAtStartupDoNotForceTheFullFifteenSecondRetryLoop() {
        let fixture = LockFixture(savedID: "pinyin") { $0.selection = .reject }
        fixture.clock.advance(30)
        XCTAssertLessThanOrEqual(fixture.client.selections.count, 3)
        XCTAssertEqual(fixture.manager.status, .restoreUnavailable)
        XCTAssertEqual(fixture.clock.pendingCount, 0)
        fixture.manager.toggle()
        XCTAssertEqual(fixture.manager.status, .unlocked)
        XCTAssertNil(fixture.preferences.restoreCandidateInputSourceID)
    }

    func testRapidSwitchesAcrossDifferentAppsDoNotTripTheConflictLimit() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        for i in 0..<8 {
            fixture.client.current = .abc
            fixture.manager.applicationDidActivate(.init(processID: Int32(700 + i), name: "Editor"))
            fixture.clock.advance(0.12)
            XCTAssertEqual(fixture.manager.status, .locked)
            XCTAssertEqual(fixture.client.current, .pinyin)
        }
    }

    func testReturningToTheTargetAfterConflictRearmsTheLock() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.client.selection = .reject
        fixture.change(to: .abc)
        fixture.clock.advance(5)
        XCTAssertEqual(fixture.manager.status, .blocked)

        fixture.client.selection = .accept
        fixture.change(to: .pinyin)
        fixture.clock.advance(5)
        fixture.change(to: .abc)
        fixture.clock.advance(0.2)
        XCTAssertEqual(fixture.manager.status, .locked)
        XCTAssertEqual(fixture.client.current, .pinyin)
    }

    func testRetryWhileMissingClearsItsWarningOnceTheSourceComesBack() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.client.current = .abc
        fixture.client.sources = [.abc]
        fixture.manager.availableInputSourcesDidChange()
        fixture.manager.retry()
        fixture.client.sources.append(.pinyin)
        fixture.manager.availableInputSourcesDidChange()
        fixture.clock.advance(0.2)
        XCTAssertEqual(fixture.manager.status, .locked)
        XCTAssertNil(fixture.manager.selectionFailure)
    }

    func testUnavailableStartupTargetDoesNotOverwriteManualChangeAfterTimeout() {
        let fixture = LockFixture(savedID: "pinyin") { $0.sources = [.abc, .japanese] }
        fixture.clock.advance(16)
        XCTAssertEqual(fixture.manager.status, .restoreUnavailable)
        fixture.manager.toggle()
        fixture.client.sources.append(.pinyin)
        fixture.manager.availableInputSourcesDidChange()
        fixture.clock.advance(30)
        XCTAssertEqual(fixture.manager.status, .unlocked)
        XCTAssertEqual(fixture.client.current, .abc)
    }

    func testLastDelayedStartupSelectionCanBeConfirmedWithoutAdditionalRequests() {
        let fixture = LockFixture(savedID: "pinyin") { $0.selection = .delay }
        fixture.clock.advance(2.2)
        XCTAssertEqual(fixture.client.selections.count, 3)
        fixture.change(to: .pinyin)
        fixture.clock.advance(16)
        XCTAssertEqual(fixture.manager.status, .locked)
        XCTAssertEqual(fixture.client.selections.count, 3)
    }

    func testCurrentSourceDisappearingDuringStartupIsNotAReasonToSelectBlindly() {
        let fixture = LockFixture(savedID: "pinyin") { $0.current = nil }
        fixture.clock.advance(3)
        XCTAssertTrue(fixture.client.selections.isEmpty)
        fixture.client.current = .abc
        fixture.clock.advance(2)
        XCTAssertEqual(fixture.manager.status, .locked)
    }
}
