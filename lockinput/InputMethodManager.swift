import Combine
import Foundation

final class InputMethodManager: ObservableObject {
    static let shared = InputMethodManager()

    @Published private(set) var status = InputLockStatus.unlocked
    @Published private(set) var currentSource: KeyboardInputSource?
    @Published private(set) var availableInputSources: [KeyboardInputSource]
    @Published private(set) var isRestoreOnLaunchEnabled: Bool
    @Published private(set) var selectionFailure: KeyboardInputSource?
    @Published private(set) var foregroundApplication: ForegroundApplication?

    var canPause: Bool {
        switch status {
        case .locked, .temporaryASCII, .correcting, .paused:
            return true
        default:
            return false
        }
    }
    var isPaused: Bool { lockState.pause != nil }
    var lockedInputSource: KeyboardInputSource? { lockState.target }
    var lockedInputSourceID: String? { lockedInputSource?.id }
    var isLocked: Bool { lockState.isLocked }

    private let client: InputSourceClient
    private let scheduler: LockScheduler
    private let startupLockPreferences: StartupLockPreferences
    private var lockState = InputSourceLockState()
    private var startupRetries = StartupLockRestoreRetryState()
    private var scheduledCheck: AnyCancellable?
    private var pendingSelection: KeyboardInputSource?
    private var isSelecting = false
    private var isSessionActive = true

    init(
        startupLockPreferences: StartupLockPreferences = StartupLockPreferences(),
        client: InputSourceClient = SystemInputSourceClient(),
        scheduler: LockScheduler = MainRunLoopScheduler()
    ) {
        self.client = client
        self.scheduler = scheduler
        self.startupLockPreferences = startupLockPreferences
        isRestoreOnLaunchEnabled = startupLockPreferences.isRestoreOnLaunchEnabled
        availableInputSources = client.availableSources()
        currentSource = client.currentSource()
        if startupLockPreferences.restoreCandidateInputSourceID != nil {
            attemptStartupRestore()
        }
    }

    // MARK: - User actions

    func toggle() {
        if status == .selecting {
            // Cancel the unconfirmed change, keeping any earlier lock or pause intact.
            cancelPendingWork()
            refreshCurrentSource()
            reconcileLock()
        } else if isLocked || status == .restoring || status == .restoreUnavailable {
            unlock()
        } else if let source = client.currentSource() {
            lockInputSource(source)
        }
    }

    func lockInputSource(_ source: KeyboardInputSource) {
        guard isSessionActive else { return }
        cancelPendingWork()
        selectionFailure = nil
        refreshSources()
        refreshCurrentSource()
        guard !source.id.isEmpty, isEnabled(source) else {
            rejectSelection(source)
            return
        }

        if currentSource?.id == source.id {
            confirmLock(source)
        } else if !requestSelection(source) {
            rejectSelection(source)
        } else if currentSource?.id == source.id {
            confirmLock(source)
        } else {
            // A successful request may precede the input method's activation notification.
            pendingSelection = source
            status = .selecting
            schedule(after: 0.35) { manager in
                manager.refreshCurrentSource()
                manager.finishPendingSelection()
            }
        }
    }

    func unlock() {
        cancelPendingWork()
        lockState.unlock()
        startupLockPreferences.clearSavedLockedInputSource()
        selectionFailure = nil
        status = .unlocked
        refreshCurrentSource()
    }

    func setRestoreOnLaunchEnabled(_ enabled: Bool) {
        startupLockPreferences.isRestoreOnLaunchEnabled = enabled
        isRestoreOnLaunchEnabled = enabled
        if enabled, let lockedInputSourceID {
            startupLockPreferences.saveLockedInputSourceID(lockedInputSourceID)
        } else if !enabled, status == .restoring || status == .restoreUnavailable {
            cancelPendingWork()
            status = .unlocked
        }
    }

    func pause(_ reason: LockPause = .manual) {
        guard canPause else { return }
        selectionFailure = nil
        lockState.pause = reason
        handleInputSourceChange()
    }

    func pause(minutes: Int) {
        guard minutes > 0 else { return }
        pause(.until(scheduler.now.addingTimeInterval(TimeInterval(minutes) * 60)))
    }

    func pauseInCurrentApplication() {
        if let foregroundApplication {
            pause(.application(foregroundApplication))
        }
    }

    func resume() {
        guard isPaused else { return }
        lockState.pause = nil
        lockState.resetAttempts()
        refreshSources()
        handleInputSourceChange()
    }

    func togglePause() {
        if isPaused {
            resume()
        } else {
            pause()
        }
    }

    func retry() {
        if let selectionFailure {
            lockInputSource(selectionFailure)
        } else if let lockedInputSource {
            lockInputSource(lockedInputSource)
        } else if status == .restoreUnavailable {
            startupRetries = StartupLockRestoreRetryState()
            refreshSources()
            attemptStartupRestore()
        }
    }

    // MARK: - Input source changes

    func applicationDidActivate(_ application: ForegroundApplication) {
        // Opening our popover temporarily activates LockInput itself.
        guard application.processID != ProcessInfo.processInfo.processIdentifier else { return }
        if foregroundApplication?.processID != application.processID {
            foregroundApplication = application
            // A different document owner can legitimately choose another input source.
            lockState.resetAttempts()
        }
        handleInputSourceChange()
    }

    func setSessionActive(_ active: Bool) {
        isSessionActive = active
        scheduledCheck = nil
        guard active else { return }
        refreshSources()
        refreshCurrentSource()
        if status == .restoring {
            attemptStartupRestore()
        } else if pendingSelection != nil {
            finishPendingSelection()
        } else if isLocked {
            reconcileLock()
        }
    }

    func availableInputSourcesDidChange() {
        // The wake handler reloads both the list and any in-flight selection together.
        guard isSessionActive else { return }
        refreshSources()
        if let pendingSelection, !isEnabled(pendingSelection) {
            refreshCurrentSource()
            rejectSelection(pendingSelection)
            return
        }
        if status == .unavailable, let lockedInputSource, isEnabled(lockedInputSource) {
            lockState.resetAttempts()
        }
        handleInputSourceChange()
    }

    func handleInputSourceChange() {
        guard !isSelecting, isSessionActive else { return }
        refreshCurrentSource()
        if let pendingSelection {
            if currentSource?.id == pendingSelection.id { finishPendingSelection() }
            return
        }
        if status == .restoring {
            if let currentSource, currentSource.id == startupLockPreferences.restoreCandidateInputSourceID,
                isEnabled(currentSource)
            {
                confirmLock(currentSource)
            }
            return
        }
        if isLocked { reconcileLock() }
    }

    private func refreshCurrentSource() {
        let current = client.currentSource()
        if current != currentSource { currentSource = current }
    }

    private func refreshSources() {
        let sources = client.availableSources()
        if sources != availableInputSources { availableInputSources = sources }
    }

    private func isEnabled(_ source: KeyboardInputSource) -> Bool {
        availableInputSources.contains { $0.id == source.id }
    }

    private func requestSelection(_ source: KeyboardInputSource) -> Bool {
        // Ignore synchronous selection notifications. Read back once the request returns.
        isSelecting = true
        defer { isSelecting = false }
        let accepted = client.selectSource(id: source.id)
        refreshCurrentSource()
        return accepted
    }

    private func finishPendingSelection() {
        guard let pendingSelection else { return }
        if currentSource?.id == pendingSelection.id, isEnabled(pendingSelection) {
            confirmLock(pendingSelection)
        } else {
            rejectSelection(pendingSelection)
        }
    }

    private func rejectSelection(_ source: KeyboardInputSource) {
        cancelPendingWork()
        selectionFailure = source
        reconcileLock()
    }

    private func confirmLock(_ source: KeyboardInputSource) {
        cancelPendingWork()
        lockState.lock(source)
        startupLockPreferences.saveLockedInputSourceID(source.id)
        selectionFailure = nil
        reconcileLock()
    }

    // MARK: - Launch recovery

    private func attemptStartupRestore() {
        guard let id = startupLockPreferences.restoreCandidateInputSourceID else { return }
        refreshCurrentSource()
        let target = availableInputSources.first { $0.id == id }
        if let target, currentSource != nil, currentSource?.id != id, !client.isSecureInputEnabled {
            guard startupRetries.reserveSelectionRequest() else {
                status = .restoreUnavailable
                return
            }
            _ = requestSelection(target)
        }

        let confirmed = target != nil && currentSource?.id == id
        switch startupRetries.action(afterInputSourceSelectionSucceeded: confirmed) {
        case .restored:
            if let target { confirmLock(target) }
        case .retry:
            status = .restoring
            schedule(after: 1) { manager in
                manager.refreshSources()
                manager.attemptStartupRestore()
            }
        case .unavailable:
            status = .restoreUnavailable
        }
    }

    // MARK: - Automatic correction

    private func reconcileLock(canSwitch: Bool = false) {
        guard isSessionActive else { return }
        if lockState.pause?.hasEnded(now: scheduler.now, foreground: foregroundApplication) == true {
            lockState.pause = nil
            lockState.resetAttempts()
        }
        let next = lockState.status(
            current: currentSource,
            targetAvailable: lockedInputSource.map(isEnabled) ?? false,
            capsLock: client.isCapsLockEnabled,
            secureInput: client.isSecureInputEnabled
        )
        if next == .locked, let selectionFailure, selectionFailure.id == lockedInputSourceID {
            self.selectionFailure = nil
        }
        if next != status {
            scheduledCheck = nil
            status = next
        }
        // Coalesce notifications without postponing an already scheduled correction.
        guard scheduledCheck == nil else { return }
        switch next {
        case .correcting:
            if canSwitch, currentSource != nil {
                correctSource()
            } else {
                schedule(after: currentSource == nil ? 1 : 0.08) { manager in
                    manager.refreshCurrentSource()
                    manager.reconcileLock(canSwitch: true)
                }
            }
        case .paused(.until(let deadline)):
            schedule(after: max(0.01, deadline.timeIntervalSince(scheduler.now))) { manager in
                manager.handleInputSourceChange()
            }
        case .secureInput:
            schedule(after: 1) { manager in manager.handleInputSourceChange() }
        case .locked, .temporaryASCII:
            // Notifications are primary. Poll faster only while waiting for Caps Lock release.
            schedule(after: next == .temporaryASCII ? 0.35 : 3) { manager in
                manager.handleInputSourceChange()
            }
        default:
            break
        }
    }

    private func correctSource() {
        guard let target = lockedInputSource else { return }
        guard lockState.allowAutomaticSwitch(at: scheduler.now) else {
            status = .blocked
            return
        }
        let accepted = requestSelection(target)
        if !accepted { refreshSources() }
        if currentSource?.id != target.id, isEnabled(target) {
            schedule(after: 0.35) { manager in
                manager.refreshCurrentSource()
                manager.reconcileLock(canSwitch: true)
            }
        } else {
            reconcileLock()
        }
    }

    private func cancelPendingWork() {
        scheduledCheck = nil
        pendingSelection = nil
    }

    private func schedule(after delay: TimeInterval, _ work: @escaping (InputMethodManager) -> Void) {
        scheduledCheck = scheduler.schedule(after: delay) { [weak self] in
            guard let self else { return }
            self.scheduledCheck = nil
            work(self)
        }
    }
}
