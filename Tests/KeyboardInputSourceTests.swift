import XCTest

@testable import lockinput

@MainActor
final class KeyboardInputSourceTests: XCTestCase {
    func testSystemSourceSnapshotsHaveUniqueIdentifiersAndReadableNames() throws {
        let system = SystemInputSourceClient()
        let sources = system.availableSources()
        try XCTSkipIf(sources.isEmpty, "No keyboard sources in the current GUI session")
        XCTAssertEqual(Set(sources.map(\.id)).count, sources.count)
        XCTAssertTrue(sources.allSatisfy { !$0.id.isEmpty && !$0.name.isEmpty })
        if let current = system.currentSource() {
            XCTAssertFalse(current.id.isEmpty)
            XCTAssertFalse(current.name.isEmpty)
        }
    }

    func testCapsLockNeverExemptsAnotherInputMethodOrNonASCIILayout() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        let layout = KeyboardInputSource(
            id: "non-ascii", name: "Layout", isKeyboardLayout: true, isASCIICapable: false)
        fixture.client.sources.append(layout)
        fixture.client.isCapsLockEnabled = true
        for source in [KeyboardInputSource.japanese, layout] {
            fixture.change(to: source)
            fixture.clock.advance(0.1)
            XCTAssertEqual(fixture.client.current, .pinyin)
        }
    }

    func testCapsLockDoesNotBypassALockedKeyboardLayout() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.abc)
        fixture.client.isCapsLockEnabled = true
        fixture.change(
            to: KeyboardInputSource(id: "other", name: "Other", isKeyboardLayout: true, isASCIICapable: true))
        fixture.clock.advance(0.1)
        XCTAssertEqual(fixture.client.current, .abc)
    }
}
