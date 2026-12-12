import Foundation

enum InputLockStatus: Equatable {
    case unlocked
    case restoring
    case restoreUnavailable
    case selecting
    case locked
    case temporaryASCII
    case correcting
    case unavailable
    case blocked
    case paused(LockPause)
    case secureInput
}

/// The user's confirmed target survives a temporary layout or a disabled input source.
struct InputSourceLockState {
    private(set) var target: KeyboardInputSource?
    var pause: LockPause?
    private var automaticSwitches: [Date] = []
    private var isBlocked = false

    var isLocked: Bool { target != nil }

    mutating func lock(_ source: KeyboardInputSource) {
        target = source
        pause = nil
        resetAttempts()
    }

    mutating func unlock() {
        self = InputSourceLockState()
    }

    func matchesLockedInputSourceID(_ inputSourceID: String?) -> Bool {
        guard let target else { return false }
        return target.id == inputSourceID
    }

    mutating func status(
        current: KeyboardInputSource?,
        targetAvailable: Bool,
        capsLock: Bool,
        secureInput: Bool
    ) -> InputLockStatus {
        guard let target else { return .unlocked }
        if let pause { return .paused(pause) }
        guard targetAvailable else { return .unavailable }
        if secureInput { return .secureInput }
        if matchesLockedInputSourceID(current?.id) {
            isBlocked = false
            return .locked
        }
        if let current,
            TemporaryInputSourcePolicy.shouldAllowTemporaryASCIILayout(
                currentIsKeyboardLayout: current.isKeyboardLayout,
                currentIsASCIICapable: current.isASCIICapable,
                lockedIsKeyboardLayout: target.isKeyboardLayout,
                isCapsLockEnabled: capsLock
            )
        {
            return .temporaryASCII
        }
        return isBlocked ? .blocked : .correcting
    }

    // Count successful switches too. A competing app can immediately undo each one.
    mutating func allowAutomaticSwitch(at now: Date) -> Bool {
        automaticSwitches.removeAll { now.timeIntervalSince($0) >= 3 }
        guard automaticSwitches.count < 3 else {
            isBlocked = true
            return false
        }
        automaticSwitches.append(now)
        return true
    }

    mutating func resetAttempts() {
        isBlocked = false
        automaticSwitches.removeAll()
    }
}
