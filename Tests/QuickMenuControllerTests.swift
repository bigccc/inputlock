import AppKit
import XCTest

@testable import lockinput

@MainActor
final class QuickMenuControllerTests: XCTestCase {
    func testLockPauseResumeAndUnlockThroughNativeMenu() throws {
        let fixture = LockFixture()
        let language = LanguageManager.shared
        let controller = QuickMenuController(manager: fixture.manager, language: language)
        func press(_ key: String) throws {
            let menu = controller.makeMenu()
            let title = key.localized(with: language)
            let item = try XCTUnwrap(menu.item(withTitle: title), title)
            XCTAssertTrue(item.isEnabled)
            menu.performActionForItem(at: menu.index(of: item))
        }

        try press("menu.lockCurrent")
        XCTAssertEqual(fixture.manager.lockedInputSource, .abc)
        try press("pause.five")
        fixture.change(to: .pinyin)
        fixture.clock.advance(5)
        XCTAssertTrue(fixture.manager.isPaused)
        XCTAssertEqual(fixture.client.current, .pinyin)
        try press("pause.resume")
        fixture.clock.advance(0.1)
        XCTAssertEqual(fixture.client.current, .abc)
        try press("menu.unlock")
        XCTAssertEqual(fixture.manager.status, .unlocked)
    }

    func testAppChoiceCannotPauseAnUnrelatedAppAfterTheMenuWasOpened() throws {
        let fixture = LockFixture()
        let language = LanguageManager.shared
        let controller = QuickMenuController(manager: fixture.manager, language: language)
        let terminal = ForegroundApplication(processID: 111, name: "Terminal")
        let editor = ForegroundApplication(processID: 112, name: "Editor")
        fixture.manager.lockInputSource(.pinyin)
        fixture.manager.applicationDidActivate(terminal)
        let menu = controller.makeMenu()
        let option = try XCTUnwrap(menu.item(withTitle: "pause.application".localized(with: language, "Terminal")))
        fixture.manager.applicationDidActivate(editor)
        menu.performActionForItem(at: menu.index(of: option))
        XCTAssertEqual(fixture.manager.status, .locked)

        let updated = controller.makeMenu()
        let current = try XCTUnwrap(
            updated.item(withTitle: "pause.application".localized(with: language, "Editor")))
        updated.performActionForItem(at: updated.index(of: current))
        XCTAssertEqual(fixture.manager.status, .paused(.application(editor)))
    }

    func testFailedSwitchHasARetryAndNoPauseItem() throws {
        let fixture = LockFixture()
        let language = LanguageManager.shared
        let controller = QuickMenuController(manager: fixture.manager, language: language)
        fixture.client.selection = .reject
        fixture.manager.lockInputSource(.pinyin)
        let menu = controller.makeMenu()
        XCTAssertNil(menu.item(withTitle: "pause.manual".localized(with: language)))
        let retry = try XCTUnwrap(menu.item(withTitle: "button.retry".localized(with: language)))
        fixture.client.selection = .accept
        menu.performActionForItem(at: menu.index(of: retry))
        XCTAssertEqual(fixture.manager.lockedInputSource, .pinyin)
        XCTAssertNil(controller.makeMenu().item(withTitle: "button.retry".localized(with: language)))
    }

    func testCancelInAnOpenMenuCannotUnlockAnAlreadyRestoredSource() throws {
        let fixture = LockFixture(savedID: "pinyin") { $0.sources = [.abc] }
        let language = LanguageManager.shared
        let controller = QuickMenuController(manager: fixture.manager, language: language)
        let menu = controller.makeMenu()
        let cancel = try XCTUnwrap(menu.item(withTitle: "button.cancel".localized(with: language)))

        fixture.client.sources.append(.pinyin)
        fixture.clock.advance(1)
        XCTAssertEqual(fixture.manager.status, .locked)
        menu.performActionForItem(at: menu.index(of: cancel))
        XCTAssertEqual(fixture.manager.status, .locked)
        XCTAssertEqual(fixture.preferences.restoreCandidateInputSourceID, "pinyin")
    }

    func testUnlockInAnOpenMenuDoesNotRelockAfterKeyboardShortcut() throws {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        let language = LanguageManager.shared
        let controller = QuickMenuController(manager: fixture.manager, language: language)
        let menu = controller.makeMenu()
        let unlock = try XCTUnwrap(menu.item(withTitle: "menu.unlock".localized(with: language)))
        fixture.manager.toggle()
        menu.performActionForItem(at: menu.index(of: unlock))
        XCTAssertEqual(fixture.manager.status, .unlocked)
        XCTAssertNil(fixture.preferences.restoreCandidateInputSourceID)
    }

    func testManualLockFromAnOldMenuNeverUnlocksAConfirmedTarget() throws {
        let fixture = LockFixture()
        let language = LanguageManager.shared
        let controller = QuickMenuController(manager: fixture.manager, language: language)
        let menu = controller.makeMenu()
        let lock = try XCTUnwrap(menu.item(withTitle: "menu.lockCurrent".localized(with: language)))
        fixture.manager.lockInputSource(.pinyin)
        menu.performActionForItem(at: menu.index(of: lock))
        XCTAssertEqual(fixture.manager.lockedInputSource, .pinyin)
    }

    func testCancelAndForgetStillApplyToTheirOriginalRestore() throws {
        let language = LanguageManager.shared
        for (delay, key) in [(0.0, "button.cancel"), (20.0, "button.forget")] {
            let fixture = LockFixture(savedID: "pinyin") { $0.sources = [.abc] }
            fixture.clock.advance(delay)
            let controller = QuickMenuController(manager: fixture.manager, language: language)
            let menu = controller.makeMenu()
            let command = try XCTUnwrap(menu.item(withTitle: key.localized(with: language)))
            menu.performActionForItem(at: menu.index(of: command))
            fixture.client.sources.append(.pinyin)
            fixture.clock.advance(18)
            XCTAssertEqual(fixture.manager.status, .unlocked)
            XCTAssertNil(fixture.preferences.restoreCandidateInputSourceID)
            XCTAssertEqual(fixture.client.current, .abc)
        }
    }
}
