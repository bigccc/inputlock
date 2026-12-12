import AppKit
import Carbon
import XCTest

@testable import lockinput

@MainActor
final class InputSourceMonitorTests: XCTestCase {
    func testCarbonAndTextContextNotificationsCoalesceAndObserversAreRemoved() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        let distributed = NotificationCenter()
        let local = NotificationCenter()
        let selected = Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String)
        do {
            let monitor = InputSourceMonitor(
                manager: fixture.manager, distributed: distributed,
                workspace: NotificationCenter(), local: local)
            withExtendedLifetime(monitor) {
                fixture.client.current = .abc
                distributed.post(name: selected, object: nil)
                XCTAssertEqual(fixture.manager.status, .correcting)
                local.post(name: NSTextInputContext.keyboardSelectionDidChangeNotification, object: nil)
                fixture.clock.advance(0.12)
                XCTAssertEqual(fixture.client.selections, ["pinyin", "pinyin"])
                fixture.client.current = .japanese
                local.post(name: NSTextInputContext.keyboardSelectionDidChangeNotification, object: nil)
                XCTAssertEqual(fixture.manager.currentSource, .japanese)
            }
        }
        fixture.manager.unlock()
        fixture.client.current = .abc
        distributed.post(name: selected, object: nil)
        local.post(name: NSTextInputContext.keyboardSelectionDidChangeNotification, object: nil)
        XCTAssertEqual(fixture.manager.currentSource, .japanese)
    }

    func testSleepAndSessionNotificationsMustBothResumeBeforeSwitching() {
        let fixture = LockFixture()
        let workspace = NotificationCenter()
        let monitor = InputSourceMonitor(
            manager: fixture.manager, distributed: NotificationCenter(),
            workspace: workspace, local: NotificationCenter())
        withExtendedLifetime(monitor) {
            fixture.manager.lockInputSource(.pinyin)
            fixture.change(to: .abc)
            workspace.post(name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
            workspace.post(name: NSWorkspace.willSleepNotification, object: nil)
            workspace.post(name: NSWorkspace.didWakeNotification, object: nil)
            fixture.clock.advance(5)
            XCTAssertEqual(fixture.client.current, .abc)
            workspace.post(name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
            fixture.clock.advance(0.15)
            XCTAssertEqual(fixture.client.current, .pinyin)
        }
    }

    func testPendingTargetRemovedDuringSleepCannotLeavePanelStuckSwitching() {
        let fixture = LockFixture()
        let distributed = NotificationCenter()
        let workspace = NotificationCenter()
        let enabled = Notification.Name(kTISNotifyEnabledKeyboardInputSourcesChanged as String)
        let monitor = InputSourceMonitor(
            manager: fixture.manager, distributed: distributed,
            workspace: workspace, local: NotificationCenter())
        withExtendedLifetime(monitor) {
            fixture.client.selection = .delay
            fixture.manager.lockInputSource(.pinyin)
            XCTAssertEqual(fixture.manager.status, .selecting)
            workspace.post(name: NSWorkspace.willSleepNotification, object: nil)
            fixture.client.sources = [.abc]
            let count = fixture.client.listQueries
            distributed.post(name: enabled, object: nil)
            XCTAssertEqual(fixture.client.listQueries, count)
            workspace.post(name: NSWorkspace.didWakeNotification, object: nil)
            XCTAssertEqual(fixture.manager.status, .unlocked)
            XCTAssertEqual(fixture.manager.selectionFailure, .pinyin)
            XCTAssertEqual(fixture.clock.pendingCount, 0)
        }
    }
}
