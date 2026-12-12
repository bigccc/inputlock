import Combine
import XCTest

@testable import lockinput

@MainActor
final class GlobalShortcutsTests: XCTestCase {
    func testBothShortcutsAreOptInAndReleaseTheirOwnRegistrations() {
        let suite = "Shortcuts.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let registrar = FakeRegistrar()
        var received: [GlobalShortcut] = []
        let shortcuts = GlobalShortcuts(registrar: registrar, defaults: defaults) { received.append($0) }
        XCTAssertTrue(registrar.handlers.isEmpty)
        shortcuts.setEnabled(true, for: .toggleLock)
        shortcuts.setEnabled(true, for: .togglePause)
        shortcuts.setEnabled(true, for: .togglePause)
        XCTAssertEqual(registrar.requests, [.toggleLock, .togglePause])
        registrar.handlers[.toggleLock]?()
        registrar.handlers[.togglePause]?()
        shortcuts.setEnabled(false, for: .togglePause)
        registrar.handlers[.togglePause]?()
        registrar.handlers[.toggleLock]?()
        XCTAssertEqual(received, [.toggleLock, .togglePause, .toggleLock])
        XCTAssertTrue(shortcuts.isEnabled(.toggleLock))
        XCTAssertFalse(shortcuts.isEnabled(.togglePause))
    }

    func testStartupReRegistersOnlySuccessfulPreferencesAndReportsConflicts() {
        let suite = "Shortcuts.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let registrar = FakeRegistrar()
        do {
            let shortcuts = GlobalShortcuts(registrar: registrar, defaults: defaults) { _ in }
            shortcuts.setEnabled(true, for: .toggleLock)
            shortcuts.setEnabled(true, for: .togglePause)
            shortcuts.setEnabled(false, for: .toggleLock)
        }
        XCTAssertTrue(registrar.handlers.isEmpty)
        registrar.conflicting = .togglePause
        let restored = GlobalShortcuts(registrar: registrar, defaults: defaults) { _ in }
        XCTAssertEqual(restored.failures, [.togglePause])
        XCTAssertFalse(restored.isEnabled(.togglePause))
        XCTAssertFalse(restored.isEnabled(.toggleLock))
        registrar.conflicting = nil
        restored.setEnabled(true, for: .togglePause)
        XCTAssertTrue(restored.failures.isEmpty)
        XCTAssertTrue(restored.isEnabled(.togglePause))
    }
}

@MainActor
final class FakeRegistrar: ShortcutRegistering {
    var handlers: [GlobalShortcut: () -> Void] = [:]
    var requests: [GlobalShortcut] = []
    var conflicting: GlobalShortcut?

    func register(_ shortcut: GlobalShortcut, action: @escaping () -> Void) -> AnyCancellable? {
        requests.append(shortcut)
        guard shortcut != conflicting else { return nil }
        handlers[shortcut] = action
        return AnyCancellable { [weak self] in self?.handlers[shortcut] = nil }
    }
}
