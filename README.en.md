<p align="center"><img src="Documentation/icon.png" width="96" height="96" alt="AutoSwitch"></p>

<h1 align="center">AutoSwitch</h1>

<p align="center"><strong>Remember the last Chinese or English input source for each Mac app.</strong></p>
<p align="center"><a href="README.md">简体中文</a> · English · <a href="LICENSE">MIT</a></p>

Chat in Mandarin using Pinyin, switch to VS Code and type with ABC, then return to your chat with Pinyin ready. To start an app in English every time, select English in the menu bar panel and click the lock.

<p align="center">
  <img src="Documentation/menu-light.png" width="46%" alt="Light panel with Safari active, VS Code locked to English, and WeChat locked to Chinese.">
  <img src="Documentation/menu-dark.png" width="46%" alt="The same app preferences in dark mode.">
</p>

## Build and run

AutoSwitch runs on macOS 13 or later on Apple silicon and Intel Macs. Building requires the full Xcode 16 or later. There are no third-party dependencies. The app interface is in Simplified Chinese.

1. Enable separate Chinese and English input sources, such as Pinyin – Simplified and ABC, under **System Settings → Keyboard → Text Input → Edit**.
2. Run these commands in Terminal.

```sh
git clone https://github.com/0AndyH0/AutoSwitch.git
cd AutoSwitch
make run
```

3. Click the **中 ⇄ A** icon in the menu bar. AutoSwitch has no Dock icon.

You can also open `AutoSwitch.xcodeproj` in Xcode, select the **AutoSwitch** scheme and press ⌘R. Quit any running copy from the menu bar first.

To build without launching, run `make build`. It produces a locally signed `build/AutoSwitch.app`. For daily use, quit the app, move it to Applications and reopen it before enabling launch at login.

## Using the panel

On your first visit to an app, AutoSwitch keeps the current input source. After that, it remembers manual changes. All windows of the same app share one preference.

| Control | What it does |
| --- | --- |
| 中文 / 英文 | Choose Chinese or English. The change applies immediately to the active app, or the next time you enter another app, even if it has quit. |
| Open lock | Pin the selected language. You can switch temporarily while typing. The pinned choice returns on the next visit. |
| Blue closed lock | Resume automatic learning. To change a pinned choice, unlock it, select a language and lock it again. |
| Right-click an unlocked row | Remove the record. AutoSwitch learns it again on the next visit. |
| 自动切换 | Turn this off to pause switching and learning. You can still edit the list. |
| 登录时启动 | Launch at login. This is off by default. If macOS requires approval, click 登录项设置 to open Login Items. |

The current app appears first, followed by the other apps in alphabetical order. With more than seven records, you can scroll or search by name or bundle identifier. Preferences and locks survive restarts.

## Privacy and compatibility

- Preferences stay on your Mac. AutoSwitch does not read typed text, monitor keystrokes, make network requests or require Accessibility access.
- The panel prefers Simplified Pinyin for Chinese and ABC or U.S. for English. If you manually choose another supported source, AutoSwitch remembers that specific source. When it is unavailable, the app tries another source in the same language and retains the original preference.
- Modes inside a third-party input method that share a single macOS input source identifier cannot be distinguished. AutoSwitch skips learning and switching at the login window and when macOS reports secure input.
- If the keyboard switches back unexpectedly, check whether **Automatically switch to a document’s input source** or another input-switching utility is active.

## Development

Run `make test` on macOS 14 or later. Tests use isolated preferences and simulated input sources, so they leave the system keyboard unchanged.

| Directory | Contents |
| --- | --- |
| [AutoSwitch](AutoSwitch/) | App entry point, menu bar item and SwiftUI panel |
| [Core](Core/) | Focus and input source notifications, switching, locking and storage |
| [Tests](Tests/) | Tests for per-app memory, rapid switching, session recovery and other behavior |
| [Tools](Tools/) | Swift script that generates the app icon |

[Issues](https://github.com/0AndyH0/AutoSwitch/issues) and pull requests are welcome. For switching problems, include your macOS version, input source names, the order in which you switched apps, and the expected and actual results. You can leave out anything you typed.

## License

[MIT](LICENSE) © 2026 0AndyH0
