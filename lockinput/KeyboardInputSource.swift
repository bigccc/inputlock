import AppKit
import Carbon

/// A snapshot of a selectable input source. Never keep Carbon handles across list changes.
struct KeyboardInputSource: Identifiable, Equatable {
    let id: String
    let name: String
    let isKeyboardLayout: Bool
    let isASCIICapable: Bool
}

protocol InputSourceClient {
    var isCapsLockEnabled: Bool { get }
    var isSecureInputEnabled: Bool { get }
    func availableSources() -> [KeyboardInputSource]
    func currentSource() -> KeyboardInputSource?
    func selectSource(id: String) -> Bool
}

struct SystemInputSourceClient: InputSourceClient {
    var isSecureInputEnabled: Bool { IsSecureEventInputEnabled() }

    var isCapsLockEnabled: Bool {
        NSEvent.modifierFlags.contains(.capsLock)
    }

    func availableSources() -> [KeyboardInputSource] {
        var seen = Set<String>()
        return enabledSources().compactMap { source in
            guard let item = snapshot(source), seen.insert(item.id).inserted else { return nil }
            return item
        }
    }

    func currentSource() -> KeyboardInputSource? {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return nil }
        return snapshot(source)
    }

    func selectSource(id: String) -> Bool {
        guard
            let source = enabledSources().first(where: {
                stringProperty($0, kTISPropertyInputSourceID) == id
            })
        else { return false }
        return TISSelectInputSource(source) == noErr
    }

    private func enabledSources() -> [TISInputSource] {
        let conditions =
            [
                kTISPropertyInputSourceCategory: kTISCategoryKeyboardInputSource as Any,
                kTISPropertyInputSourceIsSelectCapable: kCFBooleanTrue as Any,
                kTISPropertyInputSourceIsEnabled: kCFBooleanTrue as Any,
            ] as CFDictionary
        return TISCreateInputSourceList(conditions, false)?.takeRetainedValue() as? [TISInputSource] ?? []
    }

    private func snapshot(_ source: TISInputSource) -> KeyboardInputSource? {
        guard let id = stringProperty(source, kTISPropertyInputSourceID), !id.isEmpty else { return nil }
        let type = stringProperty(source, kTISPropertyInputSourceType)
        let ascii = TISGetInputSourceProperty(source, kTISPropertyInputSourceIsASCIICapable)
        return KeyboardInputSource(
            id: id,
            name: stringProperty(source, kTISPropertyLocalizedName) ?? id,
            isKeyboardLayout: type == (kTISTypeKeyboardLayout as String),
            isASCIICapable: ascii.map {
                Unmanaged<CFBoolean>.fromOpaque($0).takeUnretainedValue() == kCFBooleanTrue
            } ?? false
        )
    }

    private func stringProperty(_ source: TISInputSource, _ key: CFString) -> String? {
        guard let pointer = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(pointer).takeUnretainedValue() as String
    }
}
