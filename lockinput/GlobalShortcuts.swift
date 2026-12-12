import Carbon
import Combine
import Foundation

enum GlobalShortcut: String, CaseIterable, Identifiable {
    case toggleLock
    case togglePause

    var id: String { rawValue }
    var displayKeys: String { self == .toggleLock ? "⌃⌥⌘L" : "⌃⌥⌘P" }
    var labelKey: String { self == .toggleLock ? "shortcut.lock" : "shortcut.pause" }
    fileprivate var preferenceKey: String { "shortcut.\(rawValue).enabled" }
    fileprivate var keyCode: UInt32 { UInt32(self == .toggleLock ? kVK_ANSI_L : kVK_ANSI_P) }
    fileprivate var eventID: UInt32 { self == .toggleLock ? 1 : 2 }
}

protocol ShortcutRegistering {
    func register(_ shortcut: GlobalShortcut, action: @escaping () -> Void) -> AnyCancellable?
}

final class GlobalShortcuts: ObservableObject {
    @Published private(set) var failures: Set<GlobalShortcut> = []
    @Published private var registrations: [GlobalShortcut: AnyCancellable] = [:]
    private let registrar: ShortcutRegistering
    private let defaults: UserDefaults
    private let perform: (GlobalShortcut) -> Void

    init(
        registrar: ShortcutRegistering = SystemShortcutRegistrar(),
        defaults: UserDefaults = .standard,
        perform: @escaping (GlobalShortcut) -> Void
    ) {
        self.registrar = registrar
        self.defaults = defaults
        self.perform = perform
        for shortcut in GlobalShortcut.allCases where defaults.bool(forKey: shortcut.preferenceKey) {
            setEnabled(true, for: shortcut)
        }
    }

    func isEnabled(_ shortcut: GlobalShortcut) -> Bool {
        registrations[shortcut] != nil
    }

    func setEnabled(_ enabled: Bool, for shortcut: GlobalShortcut) {
        failures.remove(shortcut)
        if enabled {
            guard !isEnabled(shortcut) else { return }
            guard
                let registration = registrar.register(
                    shortcut,
                    action: { [weak self] in
                        self?.perform(shortcut)
                    })
            else {
                failures.insert(shortcut)
                defaults.set(false, forKey: shortcut.preferenceKey)
                return
            }
            registrations[shortcut] = registration
        } else {
            registrations[shortcut] = nil
        }
        defaults.set(enabled, forKey: shortcut.preferenceKey)
    }
}

/// Requests only the two opted-in combinations. There is no general keyboard event monitor.
struct SystemShortcutRegistrar: ShortcutRegistering {
    func register(_ shortcut: GlobalShortcut, action: @escaping () -> Void) -> AnyCancellable? {
        guard let registration = HotKeyRegistration(shortcut, action: action) else { return nil }
        return AnyCancellable { registration.invalidate() }
    }
}

private final class HotKeyRegistration {
    private let eventID: EventHotKeyID
    private let action: () -> Void
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?

    init?(_ shortcut: GlobalShortcut, action: @escaping () -> Void) {
        eventID = EventHotKeyID(signature: 0x4C49_6E70, id: shortcut.eventID)  // LInp
        self.action = action
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let target = GetApplicationEventTarget()
        let installed = InstallEventHandler(
            target,
            { _, event, context in
                guard let event, let context else { return OSStatus(eventNotHandledErr) }
                let registration = Unmanaged<HotKeyRegistration>.fromOpaque(context).takeUnretainedValue()
                var key = EventHotKeyID()
                let result = GetEventParameter(
                    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                    nil, MemoryLayout<EventHotKeyID>.size, nil, &key
                )
                guard result == noErr, key.signature == registration.eventID.signature,
                    key.id == registration.eventID.id
                else { return OSStatus(eventNotHandledErr) }
                registration.action()
                return noErr
            }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard installed == noErr else { return nil }
        let modifiers = UInt32(controlKey | optionKey | cmdKey)
        let result = RegisterEventHotKey(
            shortcut.keyCode, modifiers, eventID, target, OptionBits(kEventHotKeyExclusive), &hotKey
        )
        guard result == noErr else {
            invalidate()
            return nil
        }
    }

    func invalidate() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let handler { RemoveEventHandler(handler) }
        hotKey = nil
        handler = nil
    }
}
