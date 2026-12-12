# LockInput

[简体中文](README.md) | [English](README.en.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | 日本語

LockInput は macOS のメニューバーから使える軽量アプリです。アプリの切り替えなどで入力ソースが変わると、指定した入力ソースに自動で戻します。別の言語で入力したいときはロックを一時停止できます。

画面例にはテスト用の入力ソースを使っています。鍵のマークはロック対象、チェックマークは現在使用中の入力ソースを示します。

<img src="docs/screenshots/ja-temporary.png" width="320" alt="拼音をロックしたまま一時的に ABC で入力する画面"> <img src="docs/screenshots/ja-settings.png" width="320" alt="言語、起動時の動作、ショートカットの設定画面">

## インストール

macOS 12 Monterey 以降に対応しています。ログイン時の自動起動には macOS 13 以降が必要です。

1. [GitHub Releases](https://github.com/bigccc/inputlock/releases) でバージョンを選び、リリースノートを確認して該当する DMG をダウンロードします。
2. DMG を開き、`lockinput.app` を「アプリケーション」フォルダにドラッグします。
3. 「アプリケーション」から LockInput を起動します。鍵のアイコンはメニューバーに表示され、Dock には表示されません。

この説明はリポジトリ内のソースコードに対応しています。配布版の機能、署名、公証の状況は各リリースノートをご確認ください。ローカルビルドでは Apple の公証は自動実行されません。

## 使い方

- **入力ソースをロックする**にはメニューバーの鍵をクリックし、一覧から入力ソースを選びます。「ロック」を押すと現在の入力ソースを固定します。右クリックまたは Control キーを押しながらクリックするとクイックメニューが開きます。
- ABC などの ASCII キーボード配列を一時的に使うには、macOS の入力ソース設定で Caps Lock キーによる切り替えを有効にします。拼音などをロックしたまま、Caps Lock で一時的に ABC に切り替えられます。
- **一時停止**では、手動で再開するまで、5 分間、15 分間、または現在のアプリを離れるまでのいずれかを選べます。例えばターミナルで一時停止して ABC に切り替えると、書類に戻ったときに拼音が復元されます。次にターミナルを開いたときは自動で一時停止しません。
- **解除**すると自動切り替えと復元待ちの処理を取り消し、保存したロック対象を消去します。現在の入力ソースは変わりません。
- 切り替えに失敗した場合は、最後に確認できたロック対象を保持します。削除した入力ソースは再度有効にするとロックが再開します。別のアプリと切り替えが競合した場合は自動切り替えを一時停止します。競合の解消後に再試行してください。

## 設定とショートカット

パネル下部の「設定」で、表示言語、メニューバーへの入力ソース表示、起動時の動作を変更できます。「起動時に前回のロックを復元」は初期設定で有効です。「ログイン時に起動」は macOS が個別に管理します。承認が必要な場合はパネルからシステム設定のログイン項目を開けます。

以下のグローバルショートカットは初期設定では無効です。個別に有効にできます。

| ショートカット | 操作 |
| --- | --- |
| ⌃⌥⌘L | 現在の入力ソースをロック、またはロックを解除 |
| ⌃⌥⌘P | ロックを一時停止、または再開 |

登録できないショートカットは無効のままとなり、メッセージが表示されます。一時停止はアプリの終了時に解除されます。

## プライバシーと互換性

LockInput は入力ソース、Caps Lock とセキュア入力の状態、現在のアプリの情報を参照します。入力したテキストの読み取りや送信は行いません。設定とロック対象の識別子は Mac に保存されます。現在のアプリ名とプロセス ID はメモリ内でのみ使用します。有効にしたショートカットだけをシステムに登録します。

macOS がセキュア入力を通知している間は自動切り替えを一時停止します。この状態だけですべてのパスワード欄を判別することはできません。サードパーティ製の入力方式が複数のモードで同じ入力ソースを使う場合、LockInput ではそれらのモードを区別できません。

## ビルドとテスト

```bash
git clone https://github.com/bigccc/inputlock.git
cd inputlock
open lockinput.xcodeproj
```

Xcode では `lockinput` スキームを選択します。ターミナルでは次のコマンドで現在のシェルに Xcode を指定し、テストとビルドを実行できます。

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

スクリプトはアプリのバージョンを読み取り、`LockInput-<バージョン>.dmg` を生成します。`--no-finder` を省略すると Finder でインストール画面のアイコンを配置します。`swift scripts/generate-app-icon.swift` でアプリアイコンを再生成できます。

## プロジェクト構成

- `lockinputApp.swift`、`ContentView.swift`、`SettingsView.swift`、`QuickMenuController.swift` がメニューバー、メインパネル、設定、クイックメニューを管理します。
- `InputMethodManager.swift` と `InputSourceLockState.swift` がロック、一時停止、復元を制御します。
- `KeyboardInputSource.swift` は Carbon API を使用します。`InputSourceMonitor.swift` は入力ソース、アプリ、セッションの変更を監視します。
- `GlobalShortcuts.swift`、`LoginItemManager.swift`、`LanguageManager.swift` はそれぞれショートカット、ログイン項目、言語を管理します。
- テストは `Tests/`、ツールは `scripts/` にあります。

言語を追加する場合は `lockinput/Resources/` に対応する `.lproj` フォルダを作成し、書式指定子を維持して `Localizable.strings` を翻訳します。`knownRegions`、`LanguageManager.swift` の `AppLanguage` 列挙型、各翻訳の言語名も更新してください。

## ライセンス

現在、このリポジトリには独立した `LICENSE` ファイルはありません。
