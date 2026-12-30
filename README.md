<p align="center"><img src="Documentation/icon.png" width="96" height="96" alt="AutoSwitch"></p>

<h1 align="center">AutoSwitch</h1>

<p align="center"><strong>让每个 Mac 应用记住上次使用的中英文输入法。</strong></p>
<p align="center">简体中文 · <a href="README.en.md">English</a> · <a href="LICENSE">MIT</a></p>

在微信里用拼音聊天，切到 VS Code 写代码时自动换回 ABC，再切回微信就能继续打中文。想让某个应用每次都用英文？在菜单栏选中「英文」，点击旁边的锁即可。

<p align="center">
  <img src="Documentation/menu-light.png" width="46%" alt="浅色面板。Safari 是当前应用，VS Code 锁定英文，微信锁定中文。">
  <img src="Documentation/menu-dark.png" width="46%" alt="深色面板，显示相同的应用和输入法记录。">
</p>

## 从源码运行

AutoSwitch 支持 macOS 13 及以上版本，适用于 Apple 芯片和 Intel Mac。构建需要完整的 Xcode 16 或更新版本，无需安装第三方库。

1. 在「系统设置 → 键盘 → 文本输入 → 编辑」中启用中文和英文输入源，例如「简体拼音」和「ABC」。
2. 在终端运行以下命令。

```sh
git clone https://github.com/0AndyH0/AutoSwitch.git
cd AutoSwitch
make run
```

3. 点击顶部菜单栏的「中 ⇄ A」图标。AutoSwitch 没有 Dock 图标。

也可以直接用 Xcode 打开 `AutoSwitch.xcodeproj`，选择 **AutoSwitch** 方案，按 ⌘R 运行。若已有实例在运行，先从菜单栏退出。

`make build` 会在 `build/AutoSwitch.app` 生成本地签名的应用。长期使用时，可以退出应用，将它移到「应用程序」文件夹后重新打开，再按需开启「登录时启动」。

## 使用

首次进入一个应用时，AutoSwitch 沿用当前输入法并建立记录。之后在这个应用中手动切换输入法，记录就会自动更新。同一应用的所有窗口共用一条记录。

| 操作 | 效果 |
| --- | --- |
| 选择「中文」或「英文」 | 当前应用立即切换。其他应用下次进入时生效，即使它们已经退出。 |
| 点击打开的锁 | 固定当前选择。在应用内仍可临时换语言，再次进入时恢复锁定的输入法。 |
| 点击蓝色闭锁 | 恢复自动记忆。要更换固定语言，先解锁，选择语言后重新锁定。 |
| 右键点击未锁定的记录 | 移除记录。下次进入该应用时重新记忆。 |
| 关闭「自动切换」 | 暂停记忆和切换，仍可编辑已有记录。 |
| 开启「登录时启动」 | 登录后自动运行。默认关闭，若需要系统审批，可点击「登录项设置」。 |

当前应用排在首行，其余按名称排序。超过 7 条记录时可以滚动或按名称、应用标识搜索。退出或重启后，记录和锁定状态都会保留。

## 隐私与兼容性

- 记录仅保存在本机用户偏好设置中。AutoSwitch 不读取键入的文字，不监听按键，不联网，也不需要辅助功能权限。
- 面板中的中文优先使用简体拼音，英文优先使用 ABC 或美式键盘。手动选择其他中英文系统输入源时，AutoSwitch 会记住具体的输入源。若原输入源不可用，会尝试同语言的备选项并保留原记录。
- 如果第三方输入法内部的中英文模式共用同一个系统输入源标识，AutoSwitch 无法区分这两种模式。系统报告安全输入或显示登录窗口时会跳过学习和切换。
- 如果输入法切换后又跳回去，请检查 macOS 的「自动切换到文稿的输入法」或其他同类工具是否同时启用。

## 开发与反馈

运行 `make test` 执行测试，需要 macOS 14 或更新版本。测试使用独立的偏好设置和模拟输入源，不会更改你的系统输入法。

| 目录 | 内容 |
| --- | --- |
| [AutoSwitch](AutoSwitch/) | 应用入口、菜单栏图标和 SwiftUI 面板 |
| [Core](Core/) | 前台应用和输入源通知、切换逻辑、锁定规则及本地存储 |
| [Tests](Tests/) | 输入法记忆、快速切换、锁屏恢复及其他行为测试 |
| [Tools](Tools/) | 生成应用图标的 Swift 脚本 |

欢迎通过 [Issues](https://github.com/0AndyH0/AutoSwitch/issues) 反馈问题或提交 Pull Request。报告切换异常时，请提供 macOS 版本、输入源名称、应用切换顺序以及预期和实际结果。无需提供输入的文字。

## 许可证

[MIT](LICENSE) © 2026 0AndyH0
