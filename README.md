# LockInput

简体中文 | [English](README.en.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [日本語](README.ja.md)

LockInput 是一款 macOS 菜单栏工具。锁定常用输入法后，即使在写作、聊天和编程之间切换，也能自动切回原来的输入法。需要临时使用其他输入法时，可以暂停锁定。

下图用模拟输入源展示当前源码的界面。**锁标记**指向要保留的输入法，**对勾**指向正在使用的输入法。

<img src="docs/screenshots/zh-Hans-temporary.png" width="320" alt="拼音保持锁定，当前临时使用 ABC"> <img src="docs/screenshots/zh-Hans-settings.png" width="320" alt="语言、启动行为和可选全局快捷键">

## 安装

支持 macOS 12 Monterey 及以上版本。登录时启动需要 macOS 13 或更高版本。

1. 从 [GitHub Releases](https://github.com/bigccc/inputlock/releases) 选择版本，查看发布说明并下载对应的 DMG。
2. 打开 DMG，把 `lockinput.app` 拖到「应用程序」文件夹。
3. 从「应用程序」启动 LockInput。它只显示菜单栏图标，Dock 中没有图标。

本文介绍仓库当前源码。已发布版本的功能和签名、公证情况以各自的发布说明为准。本地构建不会自动进行 Apple 公证。

## 日常使用

- 左键点击菜单栏图标，选择任一输入法即可**切换并锁定**。点击「锁定」会使用当前输入法。右键或按住 Control 点击图标可打开快捷菜单。
- 如果已在 macOS [输入法设置](https://support.apple.com/zh-sg/guide/mac-help/mchl84525d76/mac)中启用大写锁定键切换输入法，锁定拼音等输入法后可以用 **Caps Lock** 临时使用 ABC 等 ASCII 键盘布局。锁定目标保持不变。
- 点击**暂停锁定**，可选择手动恢复、暂停 5 分钟、暂停 15 分钟，或暂停至离开当前应用。例如在终端里暂停后可以自行切到 ABC，回到文稿时自动恢复拼音。应用暂停只对这一次有效，下次进入终端时不会自动暂停。
- 点击**解锁**后，应用停止自动切回，取消待执行的恢复任务并清除上次锁定记录。正在用的输入法不变。
- 系统未确认切换成功时，新目标不会覆盖原锁定。目标被移除时，重新启用该输入法即可恢复。若多个工具持续争抢输入法，LockInput 会暂停自动切回，可处理冲突后重试。

## 设置与快捷键

在面板下方点击「设置」，可以切换语言、在菜单栏显示当前输入法名称，以及分别控制「启动时恢复上次锁定」与「登录时启动」。前者默认开启，后者由 macOS 管理。需要批准时可从面板打开系统登录项设置。

以下两个快捷键默认关闭，可以分别启用。

| 快捷键 | 操作 |
| --- | --- |
| ⌃⌥⌘L | 锁定当前输入法或解锁 |
| ⌃⌥⌘P | 暂停或恢复已有锁定 |

如果组合键无法注册，对应开关会保持关闭并显示提示。临时暂停仅在本次运行中保留。

## 隐私与兼容性

LockInput 读取系统输入源、Caps Lock 状态、安全输入状态和当前应用信息，不读取或上传键入内容。用户设置和可恢复的输入源标识保存在本机。当前应用名称和进程标识仅在内存中使用。启用快捷键时只注册所选组合键。

系统报告安全输入时，自动切换会暂缓。这个信号无法覆盖所有密码框。部分第三方输入法的内部中英文模式共用同一系统输入源，LockInput 只能锁定 macOS 能区分的输入源。

## 开发与测试

在终端执行以下命令获取源码。

```bash
git clone https://github.com/bigccc/inputlock.git
cd inputlock
```

使用完整 Xcode 打开 `lockinput.xcodeproj`，选择 `lockinput` scheme 运行。也可以在项目根目录执行以下命令。若系统默认使用 Command Line Tools，第一行只对当前终端会话指定 Xcode。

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

默认输出为 `LockInput-<版本号>.dmg`，版本来自已构建的应用。省略 `--no-finder` 可以通过 Finder 调整安装窗口的图标布局。应用图标可用 `swift scripts/generate-app-icon.swift` 重新生成。更多检查步骤见[本地验收清单](docs/verification.zh-Hans.md)。

## 项目结构

- `lockinputApp.swift`、`ContentView.swift`、`SettingsView.swift` 和 `QuickMenuController.swift` 管理菜单栏、主面板、设置和右键菜单。
- `InputMethodManager.swift` 协调锁定、恢复与暂停，`InputSourceLockState.swift` 负责状态判断。
- `KeyboardInputSource.swift` 访问 Carbon 输入源，`InputSourceMonitor.swift` 监听输入法、应用和会话变化。
- `GlobalShortcuts.swift`、`LoginItemManager.swift`、`LanguageManager.swift` 分别管理快捷键、登录项和界面语言。
- `Tests/` 包含 Xcode 单元测试，`scripts/` 包含打包与图标生成脚本。

新增语言时，先在 `lockinput/Resources/` 创建语言对应的 `.lproj` 目录，翻译 `Localizable.strings` 并保留格式占位符。再更新 Xcode 工程的 `knownRegions`、`LanguageManager.swift` 的 `AppLanguage` 枚举和各语言文件中的语言名称。

## 许可证

当前仓库尚未包含单独的 `LICENSE` 文件。
