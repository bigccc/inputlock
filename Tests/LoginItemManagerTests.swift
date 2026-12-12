import XCTest

@testable import lockinput

@MainActor
final class LoginItemManagerTests: XCTestCase {
    func testDisplaysActualRegistrationAndPermissionChanges() {
        let service = FakeLoginService()
        let manager = LoginItemManager(service: service)
        manager.setEnabled(true)
        XCTAssertEqual(manager.status, .enabled)
        service.status = .requiresApproval
        manager.refresh()
        XCTAssertEqual(manager.status, .requiresApproval)
        manager.setEnabled(true)
        XCTAssertEqual(service.calls, [true])
        manager.openSettings()
        XCTAssertTrue(service.openedSettings)
        service.status = .enabled
        manager.refresh()
        manager.setEnabled(false)
        XCTAssertEqual(manager.status, .disabled)
        XCTAssertEqual(service.calls, [true, false])
    }

    func testFailureKeepsSystemStateAndSuccessfulRetryClearsError() {
        let service = FakeLoginService()
        service.failure = true
        let manager = LoginItemManager(service: service)
        manager.setEnabled(true)
        XCTAssertTrue(manager.didFail)
        XCTAssertEqual(manager.status, .disabled)
        service.failure = false
        manager.setEnabled(true)
        XCTAssertFalse(manager.didFail)
        XCTAssertEqual(manager.status, .enabled)
    }

    func testUnsupportedOrMissingServiceDoesNotAttemptRegistration() {
        let service = FakeLoginService()
        for status in [LoginItemStatus.unsupported, .unavailable] {
            service.status = status
            let manager = LoginItemManager(service: service)
            manager.setEnabled(true)
            XCTAssertEqual(manager.status, status)
            XCTAssertTrue(service.calls.isEmpty)
        }
    }
}

@MainActor
final class FakeLoginService: LoginItemService {
    var status = LoginItemStatus.disabled
    var calls: [Bool] = []
    var failure = false
    var openedSettings = false

    func setEnabled(_ enabled: Bool) throws {
        calls.append(enabled)
        if failure { throw CocoaError(.fileWriteNoPermission) }
        status = enabled ? .enabled : .disabled
    }

    func openSettings() {
        openedSettings = true
    }
}
