import XCTest

@testable import lockinput

@MainActor
final class LockPauseTests: XCTestCase {
    private let editor = ForegroundApplication(processID: 101, name: "Editor")
    private let terminal = ForegroundApplication(processID: 102, name: "Terminal")

    func testPausingBeforeLockingDoesNothing() {
        let fixture = LockFixture()
        fixture.manager.applicationDidActivate(terminal)
        fixture.manager.togglePause()
        fixture.manager.pauseInCurrentApplication()
        fixture.manager.pause(minutes: 5)
        XCTAssertFalse(fixture.manager.isPaused)
        XCTAssertEqual(fixture.manager.status, .unlocked)
        XCTAssertEqual(fixture.clock.pendingCount, 0)
    }

    func testManualPauseRetainsTargetAndCancelsCorrection() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.change(to: .abc)
        fixture.manager.togglePause()
        fixture.manager.applicationDidActivate(terminal)
        fixture.clock.advance(900)
        XCTAssertEqual(fixture.manager.status, .paused(.manual))
        XCTAssertEqual(fixture.client.current, .abc)
        XCTAssertEqual(fixture.clock.pendingCount, 0)
        XCTAssertEqual(fixture.preferences.restoreCandidateInputSourceID, "pinyin")

        fixture.manager.togglePause()
        fixture.clock.advance(0.1)
        XCTAssertEqual(fixture.client.current, .pinyin)
        XCTAssertEqual(fixture.manager.status, .locked)
    }

    func testTimedPauseResumesOnceAtDeadlineDespiteNotifications() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.manager.pause(minutes: 5)
        fixture.change(to: .japanese)
        fixture.clock.advance(299)
        fixture.manager.applicationDidActivate(terminal)
        fixture.manager.availableInputSourcesDidChange()
        XCTAssertEqual(fixture.clock.pendingCount, 1)
        XCTAssertEqual(fixture.client.current, .japanese)
        fixture.clock.advance(1.1)
        XCTAssertEqual(fixture.client.current, .pinyin)
        XCTAssertEqual(fixture.client.selections, ["pinyin", "pinyin"])
    }

    func testReplacingTimedPauseCannotFireTheOriginalDeadline() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.manager.pause(minutes: 5)
        fixture.change(to: .abc)
        fixture.manager.pause(minutes: 15)
        fixture.clock.advance(301)
        XCTAssertTrue(fixture.manager.isPaused)
        XCTAssertEqual(fixture.client.current, .abc)
        fixture.manager.unlock()
        fixture.clock.advance(1000)
        XCTAssertEqual(fixture.client.current, .abc)
        XCTAssertNil(fixture.preferences.restoreCandidateInputSourceID)
    }

    func testTemporaryAppPauseIgnoresOurPopoverAndEndsOnAppChange() {
        let fixture = LockFixture()
        fixture.manager.applicationDidActivate(terminal)
        fixture.manager.lockInputSource(.pinyin)
        fixture.manager.pauseInCurrentApplication()
        fixture.change(to: .abc)
        fixture.manager.applicationDidActivate(
            ForegroundApplication(processID: ProcessInfo.processInfo.processIdentifier, name: "LockInput")
        )
        fixture.manager.applicationDidActivate(terminal)
        fixture.clock.advance(60)
        XCTAssertEqual(fixture.manager.foregroundApplication, terminal)
        XCTAssertEqual(fixture.manager.status, .paused(.application(terminal)))
        XCTAssertEqual(fixture.client.current, .abc)

        fixture.manager.applicationDidActivate(editor)
        fixture.clock.advance(0.1)
        XCTAssertEqual(fixture.client.current, .pinyin)
        XCTAssertEqual(fixture.manager.status, .locked)

        fixture.manager.applicationDidActivate(terminal)
        fixture.change(to: .abc)
        fixture.clock.advance(0.1)
        XCTAssertEqual(fixture.client.current, .pinyin)
    }

    func testUnlockDuringAppPausePreventsLaterRecovery() {
        let fixture = LockFixture()
        fixture.manager.applicationDidActivate(terminal)
        fixture.manager.lockInputSource(.pinyin)
        fixture.manager.pauseInCurrentApplication()
        fixture.change(to: .abc)
        fixture.manager.toggle()
        fixture.manager.applicationDidActivate(editor)
        fixture.clock.advance(30)
        XCTAssertEqual(fixture.manager.status, .unlocked)
        XCTAssertEqual(fixture.client.current, .abc)
        XCTAssertNil(fixture.preferences.restoreCandidateInputSourceID)
    }

    func testExplicitNewTargetEndsAnExistingPause() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.manager.pause(minutes: 15)
        fixture.manager.lockInputSource(.abc)
        fixture.clock.advance(950)
        XCTAssertFalse(fixture.manager.isPaused)
        XCTAssertEqual(fixture.manager.lockedInputSource, .abc)
        XCTAssertEqual(fixture.client.current, .abc)
        XCTAssertEqual(fixture.preferences.restoreCandidateInputSourceID, "abc")
    }

    func testResumeDoesNotForceAnUnavailableSource() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.manager.pause()
        fixture.client.sources = [.abc]
        fixture.change(to: .abc)
        fixture.manager.resume()
        fixture.clock.advance(10)
        XCTAssertEqual(fixture.manager.status, .unavailable)
        XCTAssertEqual(fixture.clock.pendingCount, 0)
        XCTAssertEqual(fixture.client.current, .abc)
    }

    func testSecureInputDuringDelayPreventsAutomaticCorrectionUntilItEnds() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.change(to: .abc)
        fixture.client.isSecureInputEnabled = true
        fixture.clock.advance(10)
        XCTAssertEqual(fixture.manager.status, .secureInput)
        XCTAssertFalse(fixture.manager.canPause)
        fixture.manager.togglePause()
        XCTAssertFalse(fixture.manager.isPaused)
        XCTAssertEqual(fixture.client.selections, ["pinyin"])
        fixture.client.isSecureInputEnabled = false
        fixture.clock.advance(1.2)
        XCTAssertEqual(fixture.manager.status, .locked)
        XCTAssertEqual(fixture.client.current, .pinyin)
    }

    func testSecureInputAtStartupDefersRestore() {
        let fixture = LockFixture(savedID: "pinyin") { $0.isSecureInputEnabled = true }
        fixture.clock.advance(5)
        XCTAssertEqual(fixture.client.selections, [])
        fixture.client.isSecureInputEnabled = false
        fixture.clock.advance(1)
        XCTAssertEqual(fixture.client.current, .pinyin)
    }

    func testSessionSuspensionCancelsQueuedSwitchAndRefreshesListWhenActive() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.change(to: .abc)
        fixture.manager.setSessionActive(false)
        fixture.clock.advance(10)
        XCTAssertEqual(fixture.client.current, .abc)
        XCTAssertEqual(fixture.clock.pendingCount, 0)
        fixture.client.sources = [.abc]
        fixture.manager.setSessionActive(true)
        fixture.clock.advance(1)
        XCTAssertEqual(fixture.manager.status, .unavailable)
        XCTAssertEqual(fixture.client.current, .abc)
    }

    func testPauseThatExpiresDuringSleepReconcilesOnWake() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.manager.pause(minutes: 5)
        fixture.change(to: .abc)
        fixture.manager.setSessionActive(false)
        fixture.clock.advance(3000)
        XCTAssertEqual(fixture.client.current, .abc)
        fixture.manager.setSessionActive(true)
        fixture.clock.advance(0.1)
        XCTAssertEqual(fixture.client.current, .pinyin)
    }
}
