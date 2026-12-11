# xBar

适用于 macOS 26 的中文菜单栏管理器，应用标识为 `local.foldbar.FoldBar`。Apple 芯片 Mac 可以下载 `xBar-macOS-arm64.zip`，解压后得到 `xBar.app`。[下载最新版本](https://github.com/wwyking123/xBar/releases/latest)

## 第一次使用

1. 退出正在运行的 iBar，然后双击 `xBar.app`。如果准备长期放在「应用程序」中，可以先把它拖到那里，再进行授权。
2. 在「使用权限」里开启**辅助功能**，允许 xBar 移动图标、打开图标菜单。**屏幕与系统音频录制**是可选权限，用于获取实际图标预览，例如网速或温度。若系统提示重新打开应用，请按提示操作。
3. 在「菜单栏布局」里给一个常用图标勾选**隐藏**，然后点菜单栏上 xBar 的小窗口图标。在浮动栏里单击图标即可触发原应用的点击操作，右键对应原图标的右键操作。部分应用需要真实的菜单栏位置，xBar 会临时移出图标并自动代点，原应用的菜单可能从系统菜单栏弹出。
4. 勾选**始终隐藏**会把项目移到另一组。按住 ⌥ 点击 xBar 图标可临时查看这一组。布局页下方的三条图标栏可用来拖动排序或换组，右侧可为单个项目录制全局快捷键。部分系统固定项目的复选框呈灰色。

右键点击菜单栏上的 xBar 图标可以重新进入设置。默认使用聚合模式，收起延迟为 15 秒，鼠标停在浮动栏或项目菜单打开时会推迟收起。普通模式支持在菜单栏空白处悬停 0.2 秒展开，空间不足时沿用引擎的浮动栏回退逻辑。间距设置会在相应应用下次启动时生效。

## 源码和构建

中文界面位于 `Engine/Thaw/Settings/XBarSettings.swift` 与 `Engine/Thaw/Settings/XBarLayout.swift`。菜单栏分组、预览、鼠标操作和快捷键使用 Thaw 的本地实现。两个 XPC 辅助服务随应用打包。此版本在本地签名，关闭了上游自动更新。

使用完整的 Xcode 和 macOS SDK，在项目目录执行以下命令。初次构建需要联网获取锁定版本的 Swift 依赖。本机打包使用 Xcode 27.2，部署目标是 macOS 26.0。

```sh
./build.sh
```

新产物位于 `build/Build/Products/Release/xBar.app`。发布目录里的 `xBar.app` 可独立于源码运行。

## 开源来源

xBar 在 Thaw 2.1.0 的 macOS 26 源码上修改，保留了 Ice 和 Thaw 的版权声明。修改包括中文设置与权限窗口、逐项勾选与快捷键界面、默认聚合模式、独立图标与应用标识。修改版沿用 GNU GPLv3，完整许可及上游贡献者名单随项目和应用提供。[Thaw 2.1.0](https://github.com/thaw-app/Thaw/releases/tag/2.1.0) · [Ice](https://github.com/jordanbaird/Ice) · [许可证](Engine/LICENSE) · [贡献者](Engine/CREDITS.md)
