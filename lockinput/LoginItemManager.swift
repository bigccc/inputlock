import Combine
import ServiceManagement

enum LoginItemStatus {
    case unsupported
    case disabled
    case enabled
    case requiresApproval
    case unavailable
}

protocol LoginItemService {
    var status: LoginItemStatus { get }
    func setEnabled(_ enabled: Bool) throws
    func openSettings()
}

struct SystemLoginItemService: LoginItemService {
    var status: LoginItemStatus {
        guard #available(macOS 13, *) else { return .unsupported }
        switch SMAppService.mainApp.status {
        case .enabled: return .enabled
        case .notRegistered: return .disabled
        case .requiresApproval: return .requiresApproval
        case .notFound: return .unavailable
        @unknown default: return .unavailable
        }
    }

    func setEnabled(_ enabled: Bool) throws {
        guard #available(macOS 13, *) else { return }
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }

    func openSettings() {
        if #available(macOS 13, *) {
            SMAppService.openSystemSettingsLoginItems()
        }
    }
}

final class LoginItemManager: ObservableObject {
    @Published private(set) var status: LoginItemStatus
    @Published private(set) var didFail = false

    private let service: LoginItemService

    init(service: LoginItemService = SystemLoginItemService()) {
        self.service = service
        status = service.status
    }

    func refresh() {
        let actual = service.status
        if actual != status {
            status = actual
            didFail = false
        }
    }

    func setEnabled(_ enabled: Bool) {
        refresh()
        guard status == .disabled || status == .enabled else { return }
        guard (status == .enabled) != enabled else { return }

        do {
            try service.setEnabled(enabled)
            status = service.status
            didFail = status != .requiresApproval && (status == .enabled) != enabled
        } catch {
            status = service.status
            didFail = status != .requiresApproval
        }
    }

    func openSettings() {
        service.openSettings()
    }
}
