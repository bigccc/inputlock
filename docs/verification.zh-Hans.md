# LockInput 本地验收

## 自动化检查

在项目根目录用完整 Xcode 运行以下命令。测试宿主不会启动真实的锁定恢复，涉及系统切换、快捷键注册和登录项写入的用例使用隔离的替代实现。

```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild -project lockinput.xcodeproj -scheme lockinput \
  -destination 'platform=macOS' -derivedDataPath build-test \
  -parallel-testing-enabled NO -enableCodeCoverage YES test
plutil -lint lockinput/Info.plist lockinput/Resources/*/*.strings
git diff --check
```

从测试输出中找到本次的 `.xcresult` 路径。在 Xcode 的测试报告中选择 Coverage，查看 `lockinput.app` 目标的覆盖率。需要复现单个场景时，可以在命令中加上 `-only-testing:lockinputTests/InputMethodManagerTests` 之类的筛选项。

| 测试文件 | 验证内容 |
| --- | --- |
| `InputMethodManagerTests.swift` | 延迟确认、失败回滚、去重、重试上限、启动恢复、停用和重新启用输入源 |
| `KeyboardInputSourceTests.swift` | 只读检查系统输入源快照和标识，模拟 Caps Lock 策略的边界 |
| `InputSourceMonitorTests.swift` | 输入源通知、用户会话与睡眠事件的先后顺序、观察者释放 |
| `InputSourceLockStateTests.swift`、`LockSchedulerTests.swift` | 锁定目标、偏好设置、临时英文策略、定时任务取消 |
| `LockPauseTests.swift` | 手动、定时、按应用暂停，安全输入，睡眠期间到期 |
| `QuickMenuControllerTests.swift`、`LockPresentationTests.swift` | 原生菜单操作、状态图标、菜单栏名称、悬停提示和辅助功能标签 |
| `ContentViewTests.swift`、`LanguageManagerTests.swift` | 五种语言的界面尺寸、长列表、语言匹配和占位符 |
| `LoginItemManagerTests.swift`、`GlobalShortcutsTests.swift` | 登录项真实状态的映射、快捷键冲突、启用和取消注册 |

## 实机检查

用测试账户准备 ABC、系统拼音和至少一种第三方输入法，记录 macOS 版本、键盘型号和输入法版本。先退出其他输入法切换工具，避免影响基本流程。完成测试后恢复原有系统设置。以下项目需要实际操作，模拟测试通过不能代替这部分验收。

| 场景 | 操作 | 预期 |
| --- | --- | --- |
| 启动与菜单 | 从「应用程序」启动一次，左击、右击和 Control 点击图标 | 菜单栏有图标，Dock 没有图标，主面板与快捷菜单均能打开和关闭 |
| 目标与当前输入 | 选拼音，切到 ABC，再选择日本语等其他输入源 | 系统确认后才记录新目标。对勾始终表示当前输入，锁始终表示目标 |
| 临时英文 | 开启系统的 Caps Lock 切换设置，短按切到 ABC，再切回。另测长按、快速连按与外接键盘 | 符合临时英文条件时显示 ABC，保留拼音目标。结束临时输入后恢复。记录任何被强制切回的情形 |
| 跨应用输入 | 在文稿、浏览器和聊天应用之间快速来回，切回后立即键入测试文字。分别打开和关闭系统按文稿切换输入法的选项 | 记录第一字符是否正确、有无反复切换。遇到持续争抢时显示暂停及重试入口 |
| 当前应用暂停 | 在终端选择暂停至离开，自行切到 ABC，重新打开 LockInput 面板，最后返回文稿 | 打开面板不会结束暂停。返回文稿时恢复拼音，再进入终端不会自动暂停 |
| 定时与解锁 | 分别暂停 5 分钟和 15 分钟，期间切换输入法。再试一次到期前解锁 | 未解锁时到期恢复。手动解锁后保留当前输入，不再恢复 |
| 睡眠与会话 | 暂停期间让电脑睡眠并在到期后唤醒。另测快速切换用户 | 非活动时不主动切换，唤醒且会话重新激活后再检查目标和期限 |
| 输入源移除 | 在测试账户暂时移除已锁定的输入源，再加回 | 不可用时显示暂停，无持续重试。加回后恢复，若此前已解锁则保持解锁 |
| 安全输入 | 在测试窗口用虚构内容检查系统报告安全输入时的行为，不使用真实密码 | 系统报告安全输入时暂缓自动切换。不能据此推断所有应用的密码框均会触发该信号 |
| 启动恢复 | 锁定拼音，关闭再开启启动恢复，退出并重新打开。再解锁后重启 | 前一次恢复拼音，后一次保持解锁。关闭启动恢复不影响正在生效的锁定 |
| 登录项 | macOS 13 及以上开启登录时启动，在系统设置里撤销并再次打开面板。登录测试账户验证 | 开关与系统状态一致，待批准时显示入口。macOS 12 不显示登录项控制 |
| 全局快捷键 | 独立启用 ⌃⌥⌘L、⌃⌥⌘P，在其他应用中尝试。关闭后复测，另测组合键已被占用 | L 控制锁定，P 暂停或恢复已有锁定。关闭后释放注册，不可用时提示冲突 |
| 语言与辅助功能 | 逐个切换五种语言、浅色和深色，开启当前名称显示，使用 VoiceOver 浏览列表 | 状态、快捷菜单、按钮、提示和读屏标签匹配，长名称不挤占菜单栏 |
| 第三方与远程环境 | 分别使用第三方输入法内部中英文开关和远程桌面，检查系统输入源是否真的发生变化 | 按系统输入源标识判定，不把输入法内部模式当成独立输入源。远程应用内可使用一次性暂停 |

## 本地打包

```bash
xcodebuild -project lockinput.xcodeproj -scheme lockinput \
  -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath build clean build
app=build/Build/Products/Release/lockinput.app
codesign --verify --strict --all-architectures --deep "$app"
lipo -archs "$app/Contents/MacOS/lockinput"
./scripts/create-dmg.sh --no-finder
version=$(plutil -extract CFBundleShortVersionString raw -o - "$app/Contents/Info.plist")
./scripts/verify-dmg.sh "LockInput-$version.dmg" "$app"
```

验收脚本会只读挂载镜像，检查 `arm64` 和 `x86_64` 两种架构、签名完整性、Applications 链接、应用图标、五种本地化资源和代码覆盖率插桩。传入第二个参数时还会比较包内应用与本地构建目录。结束时自动卸载并输出 SHA-256。若需要 Finder 自动排列图标，省略 `--no-finder` 后另测窗口布局。

本地签名验证仅确认构建产物完整。面向其他用户发布前，另行核实 Developer ID 签名、Apple 公证、公证票据和全新下载环境的首次启动。不要把本地测试镜像当作公证发布包。
