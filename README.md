# SodaClock

一个轻量的 macOS 桌面时钟小工具：把**时钟**和**番茄钟**以独立悬浮窗口钉在桌面上，可分别拖动、显隐，支持渐变/彩虹文字与多种时钟样式。

> 前身为 ClocksWidget，后改名 SodaClock。纯 AppKit + SwiftUI 实现，无第三方依赖。

## 预览

| 桌面时钟 | 设置面板 |
| --- | --- |
| ![桌面时钟预览](ClocksWidget_preview.png) | ![设置面板预览](clocks_settings_preview.png) |

## 功能特性

- **两个独立窗口**：数字/模拟时钟 + 番茄钟，可分别拖动到任意位置、单独显示或隐藏。
- **窗口置顶**：窗口始终浮在其他应用之上，并可在所有桌面（Space）间显示，切换 App 不消失。
- **三种时钟样式**：经典单行 `classic`、静态翻页卡片 `flipCard`、翻页动画 `flip`。
- **三种着色效果**：纯色 `solid`、双色渐变 `gradient`（文字色 → 圆环色）、流动彩虹 `rainbow`；文字、圆环、日期可分别设置。
- **高度可定制**：文字/圆环颜色（支持 `#RRGGBB` 或颜色名）、时钟/日期/番茄钟字号、圆环大小与线宽、倒计时时长均可调。
- **菜单栏控制**：通过菜单栏图标显示/隐藏各窗口、打开设置、退出；不在 Dock 中显示图标（LSUIElement）。
- **自动保存**：位置、配色、字号等设置实时写入配置文件，重启后自动恢复。

## 使用

1. 双击 `SodaClock.app` 启动。首次运行会在菜单栏出现图标。
2. 点击菜单栏图标：
   - 切换时钟 / 番茄钟的显示与隐藏
   - 显示全部窗口
   - **设置…**（快捷键 `⌘,`）
   - 退出（快捷键 `⌘Q`）
3. 直接拖动窗口可改变位置；点击番茄钟数字可启动/暂停倒计时。
4. 在设置面板调整样式与配色，改动会立即生效并自动保存。

## 配置文件

程序会在 `SodaClock.app` 同级目录读取/写入 `ClocksWidget.config.json`：

```json
{
  "clockStyle": "classic",
  "textEffect": "rainbow",
  "ringEffect": "rainbow",
  "dateEffect": "rainbow",
  "textColor": "#FFDADA",
  "progressColor": "#FFEBE8",
  "clockFontSize": 54,
  "dateFontSize": 12,
  "pomoNumberFontSize": 38,
  "pomoRingSize": 130,
  "pomoRingWidth": 5,
  "durationMinutes": 45,
  "clockFrame": "1230,778,260,76",
  "pomodoroFrame": "1313,646,130,130"
}
```

- `clockStyle`：`classic` / `flipCard` / `flip`
- `textEffect` / `ringEffect` / `dateEffect`：`solid` / `gradient` / `rainbow`
- `textColor` / `progressColor`：十六进制颜色或 `white` / `red` / `blue` 等颜色名
- `clockFrame` / `pomodoroFrame`：`"x,y,宽,高"`，程序自动维护，一般无需手改

## 构建

需要 macOS + Xcode 命令行工具（提供 `swiftc`）：

```bash
swiftc -swift-version 5 -O ClocksWidget.swift \
  -o SodaClock.app/Contents/MacOS/SodaClock
codesign --force --deep --sign - SodaClock.app
```

`gen_icon.swift` 用于重新生成应用图标 `AppIcon.icns`。

## 自测

源码内置自测块，设置环境变量 `CLOCKS_SELFTEST` 触发，正常运行不执行：

| 值 | 用途 |
| --- | --- |
| `2` | 设置面板截图 |
| `3` | 窗口显隐开关 |
| `4` | 拖动 / 点击 / 层级 |
| `5` | 持续记录窗口真实状态 |
| `6` | 置顶属性检查 |

```bash
CLOCKS_SELFTEST=6 ./SodaClock.app/Contents/MacOS/SodaClock
```
