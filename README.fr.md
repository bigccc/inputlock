# LockInput

[简体中文](README.md) | [English](README.en.md) | Français | [Deutsch](README.de.md) | [日本語](README.ja.md)

LockInput est une application légère pour la barre des menus de macOS. Elle rétablit la source de saisie de votre choix lorsqu’une application en active une autre. Vous pouvez suspendre le verrouillage pour changer de langue.

Les captures utilisent des sources de démonstration. Le cadenas indique la source verrouillée et la coche indique celle que vous utilisez actuellement.

<img src="docs/screenshots/fr-temporary.png" width="320" alt="Le pinyin reste verrouillé pendant la saisie en ABC"> <img src="docs/screenshots/fr-settings.png" width="320" alt="Langue, démarrage et raccourcis">

## Installation

LockInput nécessite macOS 12 Monterey ou une version ultérieure. Le lancement à l’ouverture de session nécessite macOS 13 ou une version ultérieure.

1. Choisissez une version sur [GitHub Releases](https://github.com/bigccc/inputlock/releases). Consultez les notes de version et téléchargez le fichier DMG correspondant.
2. Ouvrez le fichier DMG et faites glisser `lockinput.app` dans Applications.
3. Lancez LockInput depuis Applications. Le cadenas apparaît dans la barre des menus. L’application n’a pas d’icône dans le Dock.

Ce guide décrit le code actuel du dépôt. Consultez les notes de la version téléchargée pour connaître ses fonctionnalités, sa signature et sa notarisation. La compilation locale ne lance pas automatiquement la notarisation Apple.

## Utilisation

- Pour **verrouiller une source**, cliquez sur le cadenas et sélectionnez une source. Le bouton Verrouiller conserve la source active. Un clic droit ou un clic avec la touche Contrôle ouvre les actions rapides.
- Pour utiliser temporairement une disposition ASCII telle qu’ABC, activez le changement de source par la touche Verr. maj dans les réglages de saisie de macOS. Avec une méthode comme le pinyin verrouillée, utilisez cette touche pour changer de disposition tout en conservant le verrouillage.
- La commande **Pause** permet de suspendre le verrouillage pendant 5 ou 15 minutes, jusqu’à une reprise manuelle ou jusqu’au passage à une autre application. Vous pouvez ainsi choisir ABC dans Terminal et retrouver le pinyin en revenant à votre document. La pause ne se répète pas automatiquement à la prochaine visite.
- **Déverrouiller** annule les rétablissements en attente et efface la source mémorisée sans changer la source active.
- En cas d’échec du changement, la dernière source confirmée est conservée. Si une source disparaît, réactivez-la pour reprendre le verrouillage. En cas de changements répétés par un autre outil, LockInput suspend ses tentatives. Résolvez le conflit puis réessayez.

## Réglages et raccourcis

Ouvrez Réglages au bas du panneau pour choisir la langue, afficher la source active dans la barre des menus et gérer le démarrage. La restauration du verrouillage au lancement est activée par défaut. L’ouverture à la connexion dépend de macOS. Si une autorisation est nécessaire, suivez le lien vers les réglages système.

Les deux raccourcis globaux sont désactivés par défaut et peuvent être activés séparément.

| Raccourci | Action |
| --- | --- |
| ⌃⌥⌘L | Verrouiller la source active ou la déverrouiller |
| ⌃⌥⌘P | Suspendre ou reprendre le verrouillage |

Si un raccourci est indisponible, il reste désactivé et un avertissement apparaît. Les pauses temporaires prennent fin à la fermeture de LockInput.

## Confidentialité et compatibilité

LockInput consulte les sources de saisie, l’état de Verr. maj, la saisie sécurisée et l’application active. Il ne lit ni ne transmet le texte saisi. Les réglages et l’identifiant de la source mémorisée restent sur votre Mac. Le nom de l’application active et l’identifiant de son processus restent en mémoire. Seuls les raccourcis activés sont enregistrés auprès du système.

Les changements automatiques sont suspendus lorsque macOS signale une saisie sécurisée. Ce signal ne couvre pas tous les champs de mot de passe. LockInput distingue les sources exposées par macOS. Certains logiciels de saisie tiers utilisent une source unique pour plusieurs modes internes.

## Compilation et tests

```bash
git clone https://github.com/bigccc/inputlock.git
cd inputlock
open lockinput.xcodeproj
```

Choisissez le schéma `lockinput` dans Xcode. Pour utiliser Terminal, sélectionnez Xcode pour la session en cours puis lancez les commandes suivantes.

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

Le script lit la version de l’application et crée `LockInput-<version>.dmg`. Omettez `--no-finder` pour configurer la fenêtre d’installation dans le Finder. La commande `swift scripts/generate-app-icon.swift` régénère les icônes.

## Structure du projet

- `lockinputApp.swift`, `ContentView.swift`, `SettingsView.swift` et `QuickMenuController.swift` gèrent la barre des menus, le panneau, les réglages et les actions rapides.
- `InputMethodManager.swift` et `InputSourceLockState.swift` gèrent le verrouillage, la pause et la restauration.
- `KeyboardInputSource.swift` utilise les API Carbon. `InputSourceMonitor.swift` observe les changements de source, d’application et de session.
- `GlobalShortcuts.swift`, `LoginItemManager.swift` et `LanguageManager.swift` gèrent les raccourcis, le lancement et la langue.
- Les tests se trouvent dans `Tests/` et les outils dans `scripts/`.

Pour ajouter une langue, créez son dossier `.lproj` dans `lockinput/Resources/`. Traduisez `Localizable.strings` en conservant les paramètres de format. Mettez à jour `knownRegions`, l’énumération `AppLanguage` dans `LanguageManager.swift` et les noms de langue dans les traductions.

## Licence

Ce dépôt ne contient pas encore de fichier `LICENSE` distinct.
