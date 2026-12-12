# LockInput

[简体中文](README.md) | English | [Français](README.fr.md) | [Deutsch](README.de.md) | [日本語](README.ja.md)

LockInput is a lightweight macOS menu bar app that brings you back to a chosen input source when another app changes it. Pause the lock when you need to type in a different language.

The screenshots use sample input sources. The lock marks your saved target. The checkmark shows what you are typing with right now.

<img src="docs/screenshots/en-temporary.png" width="320" alt="Pinyin remains locked while ABC is active"> <img src="docs/screenshots/en-settings.png" width="320" alt="Language, login, restore and shortcut preferences">

## Installation

Requires macOS 12 Monterey or later. Launch at login requires macOS 13 or later.

1. Choose a version on [GitHub Releases](https://github.com/bigccc/inputlock/releases). Check the release notes and download the corresponding DMG.
2. Open the DMG and drag `lockinput.app` to Applications.
3. Launch LockInput from Applications. Look for the lock in your menu bar. The app has no Dock icon.

This guide describes the source in this repository. Check the notes for your release for feature availability, signing and notarization. Local builds do not run Apple notarization automatically.

## Usage

- **Lock a source** by clicking the menu bar icon and choosing a source from the list. The Lock button keeps your current source. Right-click or Control-click the icon for quick actions.
- **Type temporarily with an ASCII layout** by using Caps Lock when you have locked an input method such as Pinyin. Enable the corresponding Caps Lock option in macOS Input Sources first. Switching to ABC this way keeps the original lock.
- **Pause** until you resume manually, for 5 or 15 minutes, or until you leave the current app. For example, pause while in Terminal, choose ABC, then switch to your document to restore Pinyin. Returning to Terminal later will not automatically pause the lock.
- **Unlock** to stop automatic correction, cancel pending recovery and forget the saved target. The active source stays as it is.
- If switching fails, LockInput keeps your previously confirmed target. Re-enable a removed input source to restore its lock. If another tool repeatedly changes the source, automatic correction pauses so you can resolve the conflict and retry.

## Settings and shortcuts

Open Settings at the bottom of the panel to change the interface language, show the current input source in the menu bar or manage startup. Restore Lock at Launch is on by default. Launch at Login is a separate system setting. If approval is pending, use the link to Login Items.

Both global shortcuts are off by default. Enable them independently in Settings.

| Shortcut | Action |
| --- | --- |
| ⌃⌥⌘L | Lock the current source or unlock |
| ⌃⌥⌘P | Pause or resume an existing lock |

A shortcut that cannot be registered stays off and displays a warning. Temporary pauses last only for the current run of the app.

## Privacy and compatibility

LockInput reads the system input sources, Caps Lock state, secure input state and foreground app. It does not read or transmit typed text. Settings and the saved source identifier stay on your Mac. The foreground app name and process ID stay in memory. Only enabled shortcut combinations are registered.

Automatic switching pauses while macOS reports secure input. This signal does not cover every password field. LockInput can distinguish only the sources reported by macOS. Some third-party input methods use the same source for several internal language modes.

## Build and test

```bash
git clone https://github.com/bigccc/inputlock.git
cd inputlock
open lockinput.xcodeproj
```

Use the `lockinput` scheme in Xcode. To build from Terminal, select full Xcode for the current shell and run the following commands.

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild -project lockinput.xcodeproj -scheme lockinput \
  -destination 'platform=macOS' -derivedDataPath build-test test
xcodebuild -project lockinput.xcodeproj -scheme lockinput \
  -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath build clean build
./scripts/create-dmg.sh --no-finder
app=build/Build/Products/Release/lockinput.app
version=$(plutil -extract CFBundleShortVersionString raw -o - "$app/Contents/Info.plist")
./scripts/verify-dmg.sh "LockInput-$version.dmg" "$app"
```

The script reads the app version and produces `LockInput-<version>.dmg`. Omit `--no-finder` to arrange the installer window with Finder. Rebuild all macOS app icon sizes with `swift scripts/generate-app-icon.swift`.

## Project structure

- `lockinputApp.swift`, `ContentView.swift`, `SettingsView.swift` and `QuickMenuController.swift` manage the menu bar, panel, preferences and context menu.
- `InputMethodManager.swift` coordinates locking, pausing and recovery. `InputSourceLockState.swift` determines the lock status.
- `KeyboardInputSource.swift` wraps the Carbon input source APIs. `InputSourceMonitor.swift` observes input source, app and session changes.
- `GlobalShortcuts.swift`, `LoginItemManager.swift` and `LanguageManager.swift` manage keyboard shortcuts, login items and the interface language.
- `Tests/` contains XCTest cases. `scripts/` contains the DMG and icon tools.

To add a language, create a matching `.lproj` folder in `lockinput/Resources/` and translate `Localizable.strings`, preserving placeholders. Add the language to the project's `knownRegions` and to `AppLanguage` in `LanguageManager.swift`. Add the language name to each translation.

## License

The repository does not currently include a separate `LICENSE` file.
