import SwiftUI
import XCTest

@testable import lockinput

@MainActor
final class ContentViewTests: XCTestCase {
    func testPopoverFitsWithTranslatedStatusAndActions() {
        let fixture = LockFixture()
        let language = LanguageManager(defaults: fixture.defaults)
        let login = LoginItemManager(service: FakeLoginService())
        let shortcuts = GlobalShortcuts(registrar: FakeRegistrar(), defaults: fixture.defaults) { _ in }
        let manager = fixture.manager
        let view = ContentView(
            inputManager: manager, languageManager: language, login: login, shortcuts: shortcuts
        )

        for option in AppLanguage.allCases where option != .system {
            language.currentLanguage = option
            fixture.client.selection = .accept
            manager.lockInputSource(.pinyin)
            fixture.client.isCapsLockEnabled = true
            fixture.change(to: .abc)
            let temporary = render(view)
            manager.applicationDidActivate(.init(processID: 88, name: "Terminal"))
            manager.pauseInCurrentApplication()
            let paused = render(view)
            XCTAssertGreaterThan(paused.height, temporary.height)
            manager.unlock()
            fixture.client.isCapsLockEnabled = false
            fixture.client.selection = .reject
            manager.lockInputSource(.pinyin)
            let failed = render(view)
            XCTAssertGreaterThan(failed.height, temporary.height)
            manager.unlock()
        }
    }

    func testSettingsFitEvenWithLoginApprovalAndShortcutErrors() {
        let fixture = LockFixture()
        let language = LanguageManager(defaults: fixture.defaults)
        let service = FakeLoginService()
        let login = LoginItemManager(service: service)
        let registrar = FakeRegistrar()
        let shortcuts = GlobalShortcuts(registrar: registrar, defaults: fixture.defaults) { _ in }
        let settings = SettingsView(
            manager: fixture.manager, language: language, login: login, shortcuts: shortcuts, close: {}
        ).frame(width: 336)

        language.currentLanguage = .chinese
        let normal = render(settings)
        service.status = .requiresApproval
        login.refresh()
        registrar.conflicting = .toggleLock
        shortcuts.setEnabled(true, for: .toggleLock)
        for option in AppLanguage.allCases where option != .system {
            language.currentLanguage = option
            XCTAssertGreaterThan(render(settings, dark: true).height, normal.height)
        }
        XCTAssertTrue(service.calls.isEmpty)
    }

    func testLargeSourceListsScrollAndEmptyListStillHasControls() {
        let fixture = LockFixture()
        let manager = fixture.manager
        let panel = ContentView(
            inputManager: manager, languageManager: .shared, login: LoginItemManager(service: FakeLoginService()),
            shortcuts: GlobalShortcuts(registrar: FakeRegistrar(), defaults: fixture.defaults) { _ in }
        )
        fixture.client.sources = (0..<60).map {
            KeyboardInputSource(
                id: "source-\($0)", name: "Test \($0)", isKeyboardLayout: true, isASCIICapable: true
            )
        }
        manager.availableInputSourcesDidChange()
        let many = render(panel)
        fixture.client.sources = []
        fixture.client.current = nil
        manager.availableInputSourcesDidChange()
        let empty = render(panel)
        XCTAssertLessThan(empty.height, many.height)
        XCTAssertFalse(LockPresentation(manager, language: .shared).actionEnabled)
    }

    @discardableResult
    private func render<Content: View>(_ view: Content, dark: Bool = false) -> CGSize {
        let host = NSHostingView(rootView: view)
        host.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        let size = host.fittingSize
        XCTAssertEqual(size.width, 336, accuracy: 1)
        XCTAssertGreaterThan(size.height, 100)
        XCTAssertLessThan(size.height, 550)
        return size
    }
}
