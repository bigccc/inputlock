enum StartupLockRestoreAction: Equatable {
    case restored
    case retry
    case unavailable
}

struct StartupLockRestoreRetryState {
    private var retriesRemaining = 15
    private var selectionRequestsRemaining = 3

    // Waiting for login-time source discovery should not imply 16 switch requests.
    mutating func reserveSelectionRequest() -> Bool {
        guard selectionRequestsRemaining > 0 else { return false }
        selectionRequestsRemaining -= 1
        return true
    }

    mutating func action(afterInputSourceSelectionSucceeded succeeded: Bool) -> StartupLockRestoreAction {
        guard !succeeded else { return .restored }
        guard retriesRemaining > 0 else { return .unavailable }
        retriesRemaining -= 1
        return .retry
    }
}
