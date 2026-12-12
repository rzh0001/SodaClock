# SodaClock

**只解决一件事：macOS App 全屏时，也能随时看到时间。**

把时钟悬浮在所有全屏窗口之上——写代码、看文档、看视频时都不必切出去。

![全屏场景下的悬浮时钟](screenshot-fullscreen.png)

## 下载安装

从 [Releases](https://github.com/rzh0001/SodaClock/releases) 下载 `SodaClock.dmg`，双击挂载后把 `SodaClock.app` 拖进「应用程序」文件夹即可。（也提供 `SodaClock.zip`，解压即用。）

由于应用未使用 Apple 开发者证书签名，首次打开可能被系统拦截。解压后在终端执行：

```bash
xattr -cr SodaClock.app
```

再双击打开即可。也可右键点击 app → 「打开」→ 再次点「打开」来绕过拦截。

## 使用

双击 `SodaClock.app` 即可。窗口置顶、可拖动；菜单栏图标可显示/隐藏、打开设置、退出。

设置面板可调整时钟样式（经典 / 翻页）、文字颜色（纯色 / 渐变 / 彩虹）、字号等，改动自动保存。
