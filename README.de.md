# LockInput

[简体中文](README.md) | [English](README.en.md) | [Français](README.fr.md) | Deutsch | [日本語](README.ja.md)

LockInput ist eine kleine App für die macOS-Menüleiste. Sie stellt die gewählte Eingabequelle wieder her, wenn eine andere App die Quelle wechselt. Für einen vorübergehenden Sprachwechsel können Sie die Sperre pausieren.

Die Bildschirmfotos zeigen Beispiele. Das Schloss kennzeichnet die gesperrte Quelle, das Häkchen die aktuell verwendete Quelle.

<img src="docs/screenshots/de-temporary.png" width="320" alt="Pinyin bleibt gesperrt, während ABC vorübergehend aktiv ist"> <img src="docs/screenshots/de-settings.png" width="320" alt="Sprache, Startverhalten und Kurzbefehle">

## Installation

LockInput benötigt macOS 12 Monterey oder neuer. Der Start bei der Anmeldung ist ab macOS 13 verfügbar.

1. Wählen Sie unter [GitHub Releases](https://github.com/bigccc/inputlock/releases) eine Version aus, lesen Sie die Versionshinweise und laden Sie die zugehörige DMG-Datei herunter.
2. Öffnen Sie das Image und ziehen Sie `lockinput.app` in den Ordner „Programme“.
3. Starten Sie LockInput aus diesem Ordner. Das Schloss erscheint in der Menüleiste. Im Dock wird kein Symbol angezeigt.

Dieses Handbuch beschreibt den aktuellen Quellcode. Details zu Funktionen, Signatur und Notarisierung finden Sie in den jeweiligen Versionshinweisen. Lokale Builds durchlaufen keine automatische Notarisierung durch Apple.

## Verwendung

- Klicken Sie auf das Schloss und wählen Sie eine Eingabequelle, um sie **zu aktivieren und zu sperren**. „Sperren“ übernimmt die aktuelle Quelle. Ein Rechtsklick oder ein Klick bei gedrückter Control-Taste öffnet die Schnellaktionen.
- Für eine vorübergehende Eingabe mit einem ASCII-Layout wie ABC aktivieren Sie in den macOS-Einstellungen den Wechsel der Eingabequelle über die Feststelltaste. Bei gesperrtem Pinyin können Sie so kurzzeitig ABC nutzen, ohne die Sperre aufzuheben.
- Mit **Pause** setzen Sie die Sperre für 5 oder 15 Minuten, bis zur manuellen Fortsetzung oder bis zum Verlassen der aktuellen App aus. Wenn Sie beispielsweise in Terminal zu ABC wechseln, wird Pinyin bei der Rückkehr zum Dokument wiederhergestellt. Beim nächsten Wechsel zu Terminal wird die Sperre nicht erneut pausiert.
- **Entsperren** beendet die automatische Korrektur, verwirft ausstehende Wiederherstellungen und löscht die gespeicherte Auswahl. Die aktive Quelle bleibt unverändert.
- Schlägt ein Wechsel fehl, bleibt die zuletzt bestätigte Sperre erhalten. Wurde eine Quelle entfernt, aktivieren Sie sie erneut. Bei wiederholten Wechseln durch eine andere App pausiert LockInput die Korrektur. Beheben Sie den Konflikt und versuchen Sie es erneut.

## Einstellungen und Kurzbefehle

In den Einstellungen unten im Fenster können Sie die Sprache ändern, die aktive Quelle in der Menüleiste anzeigen und das Startverhalten festlegen. Die letzte Sperre wird beim Start standardmäßig wiederhergestellt. Der Start bei der Anmeldung wird separat von macOS verwaltet. Falls eine Genehmigung aussteht, führt ein Link zu den Anmeldeobjekten.

Die beiden globalen Kurzbefehle sind anfangs deaktiviert. Sie können jeden einzeln aktivieren.

| Kurzbefehl | Aktion |
| --- | --- |
| ⌃⌥⌘L | Aktuelle Eingabequelle sperren oder entsperren |
| ⌃⌥⌘P | Bestehende Sperre pausieren oder fortsetzen |

Ist eine Tastenkombination nicht verfügbar, bleibt sie deaktiviert und ein Hinweis erscheint. Pausen enden beim Beenden von LockInput.

## Datenschutz und Kompatibilität

LockInput fragt die Eingabequellen, den Zustand der Feststelltaste, den Status der sicheren Eingabe und die aktive App ab. Die App liest oder überträgt keinen eingegebenen Text. Einstellungen und die Kennung der gespeicherten Quelle bleiben auf dem Mac. App-Name und Prozesskennung der aktiven App bleiben im Arbeitsspeicher. Nur die aktivierten Kurzbefehle werden registriert.

Meldet macOS eine sichere Eingabe, pausiert der automatische Wechsel. Dieses Signal erfasst nicht jedes Passwortfeld. LockInput kann nur die von macOS gemeldeten Quellen unterscheiden. Manche Eingabemethoden verwenden für mehrere interne Sprachmodi dieselbe Quelle.

## Erstellen und testen

```bash
git clone https://github.com/bigccc/inputlock.git
cd inputlock
open lockinput.xcodeproj
```

Wählen Sie in Xcode das Schema `lockinput`. Im Terminal können Sie mit den folgenden Befehlen Xcode für die aktuelle Sitzung auswählen, testen und das Paket erstellen.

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

Das Skript liest die Versionsnummer aus der App und erstellt `LockInput-<Version>.dmg`. Ohne `--no-finder` richtet der Finder die Symbole im Installationsfenster aus. Mit `swift scripts/generate-app-icon.swift` erzeugen Sie die App-Symbole neu.

## Projektstruktur

- `lockinputApp.swift`, `ContentView.swift`, `SettingsView.swift` und `QuickMenuController.swift` verwalten Menüleiste, Hauptansicht, Einstellungen und Kontextmenü.
- `InputMethodManager.swift` und `InputSourceLockState.swift` steuern Sperre, Pause und Wiederherstellung.
- `KeyboardInputSource.swift` verwendet die Carbon-APIs. `InputSourceMonitor.swift` beobachtet Änderungen an Eingabequelle, App und Sitzung.
- `GlobalShortcuts.swift`, `LoginItemManager.swift` und `LanguageManager.swift` verwalten Kurzbefehle, Anmeldeobjekte und Sprache.
- Tests liegen in `Tests/`, Werkzeuge in `scripts/`.

Für eine weitere Sprache erstellen Sie einen passenden Ordner mit der Endung `.lproj` in `lockinput/Resources/`. Übersetzen Sie `Localizable.strings` und behalten Sie die Platzhalter bei. Ergänzen Sie `knownRegions`, die Enumeration `AppLanguage` in `LanguageManager.swift` und die Sprachnamen aller Übersetzungen.

## Lizenz

Dieses Repository enthält derzeit keine separate `LICENSE`-Datei.
