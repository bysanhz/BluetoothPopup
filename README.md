# BluetoothPopup

`BluetoothPopup` 是一个 macOS 菜单栏蓝牙弹窗助手。

它的核心目标是：  
当蓝牙设备连接或断开时，在 macOS 右上角显示一个可高度自定义的弹窗提醒。

这个项目最初是为了个人日常使用开发的，例如监听：

- 蓝牙耳机
- 蓝牙键盘
- 蓝牙鼠标
- Xbox 手柄
- iPhone 等蓝牙设备

相比 macOS 原生蓝牙菜单，本项目更关注：

1. 蓝牙连接状态的实时可视化；
2. 连接和断开事件的弹窗提醒；
3. 用户可以自定义连接/断开时的图片、GIF、颜色、字体、标语和布局；
4. 代码结构尽量清晰，方便后续继续维护和扩展。

 ![bluetooth_masked_better_color](README.assets/bluetooth_masked_better_color.gif)

![image-20260430175017007](README.assets/image-2026043098175017007.png)

![sucaizitixuanze](README.assets/sucaizitixuanze.png)

![zitiyansexuanze](README.assets/zitiyansexuanze.png)

## 重点声明！！！

本项目纯新手**小白**开发，高度依赖**AI**，**仅作分享，禁止商用！！！**

---

## 当前项目状态

当前项目已经完成第一轮结构重构。

最开始代码几乎全部堆在：

```text
BluetoothPopupApp.swift
```

后来逐步拆成了：

```text
App
Models
Monitors
Managers
Views
Support
Resources
```

当前状态：

```text
Build: Succeeded
Run: 在关闭 App Sandbox 后可以正常启动
Git: 暂未提交本轮重构
README: 本文档用于记录当前项目结构和开发说明
```

当前开发阶段建议：

```text
先保持 App Sandbox 关闭
先保证项目结构、功能和运行稳定
后续如果要正式分发，再重新研究 App Sandbox / Entitlements / Signing
```

---

## 项目功能总览

### 基础功能

- macOS 菜单栏常驻
- 点击菜单栏图标后显示设置窗口
- 自动刷新蓝牙设备列表
- 手动刷新蓝牙设备列表
- 显示设备名称
- 显示设备地址
- 显示连接/未连接状态
- 已连接设备自动排在前面

### 蓝牙检测功能

当前蓝牙检测主要结合三类来源：

```text
IOBluetooth
GameController
system_profiler
```

其中：

```text
IOBluetooth
```

用于读取已配对的蓝牙设备和连接状态。

```text
GameController
```

用于补充手柄类设备，例如 Xbox Wireless Controller。

```text
system_profiler
```

用于深度扫描系统蓝牙信息，但它相对耗时，所以默认不适合高频调用。

因此当前策略是：

```text
高频刷新：主要依赖 IOBluetooth + GameController
低频深度扫描：可选调用 system_profiler
```

### 弹窗功能

当设备状态发生变化时：

```text
未连接 -> 已连接
已连接 -> 未连接
```

系统会触发一次右上角弹窗。

连接和断开分别支持不同的：

- 图片/GIF
- 素材宽度
- 素材高度
- 缩放因子
- 中心 X 偏移
- 中心 Y 偏移
- 标题颜色
- 标语
- 字体
- 字号

### 自定义素材功能

连接素材和断开素材分开管理。

每个状态都有一组独立参数：

```text
连接素材:
    图片/GIF
    宽度
    高度
    缩放
    中心X
    中心Y
    标语
    颜色
    字体
    字号

断开素材:
    图片/GIF
    宽度
    高度
    缩放
    中心X
    中心Y
    标语
    颜色
    字体
    字号
```

### 字体选择功能

字体选择已经从菜单栏主窗口中拆成独立窗口，原因是：

```text
系统字体数量较多
如果直接在菜单窗口中扫描和渲染全部字体，会明显卡顿
```

现在策略是：

```text
未搜索时：只显示常用字体
搜索时：搜索系统全部 PostScript 字体名
```

字体窗口支持：

- 搜索字体
- 预览字体
- 系统默认
- 取消
- 恢复系统默认
- 应用

### 颜色选择功能

颜色选择也改成了独立窗口。

之前直接使用 SwiftUI `ColorPicker` 时，它会实时写入绑定值，不适合“取消/应用”的交互逻辑。

现在颜色窗口的逻辑是：

```text
打开颜色窗口
↓
临时选择颜色
↓
点击取消：不保存
点击恢复系统默认：临时恢复默认值
点击应用：真正写入设置
```

### “应用上次”逻辑

字体和颜色都支持“应用上次”。

这里的“上次”不是“最近一次用户选择过的值”，而是：

```text
当前值切换之前的旧值
```

例如颜色：

```text
当前颜色 A
用户应用颜色 B
此时：
    currentColor = B
    lastColor = A

点击应用上次：
    currentColor = A
    lastColor = B
```

这样可以在 A/B 两个状态之间来回切换。

字体同理。

并且：

```text
连接区字体历史 和 断开区字体历史 是分开的
连接区颜色历史 和 断开区颜色历史 是分开的
```

---

## 当前目录结构

当前推荐结构如下：

```text
BluetoothPopup
├── BluetoothPopup.xcodeproj
├── README.md
├── App
│   └── BluetoothPopupApp.swift
├── Resources
│   ├── Info.plist
│   └── Assets.xcassets
├── Models
│   ├── Models.swift
│   └── FloatingToastModel.swift
├── Monitors
│   └── BluetoothMonitor.swift
├── Managers
│   ├── MediaImageCache.swift
│   ├── MediaPickerCoordinator.swift
│   ├── FloatingToastWindowManager.swift
│   ├── ColorPickerWindowManager.swift
│   └── FontPickerWindowManager.swift
├── Views
│   ├── BluetoothMenuContentView.swift
│   ├── BluetoothDeviceRowView.swift
│   ├── AnimatedMediaView.swift
│   ├── ScaledMediaCanvasView.swift
│   └── ToastViews.swift
├── Support
│   ├── Color+Hex.swift
│   ├── FontHelper.swift
│   └── CommitTextFields.swift
└── Products
    └── BluetoothPopup.app
```

注意：

```text
Products/BluetoothPopup.app
```

是构建产物，不建议长期作为源码文件管理。

后续可以从 Xcode 左侧项目树中移除它的引用：

```text
右键 BluetoothPopup.app
Delete
Remove Reference
```

不要随便选择 `Move to Trash`，除非确定要删除磁盘上的 `.app`。

---

## 各目录职责说明

### App

```text
App
└── BluetoothPopupApp.swift
```

这里放 App 入口。

当前 `BluetoothPopupApp.swift` 应该保持非常简洁，主要负责：

1. 创建 `BluetoothMonitor`
2. 创建 `MenuBarExtra`
3. 挂载 `BluetoothMenuContentView`
4. 注册蓝牙事件回调
5. 在事件发生时调用 `FloatingToastWindowManager`

当前主入口结构大致是：

```swift
@main
struct BluetoothPopupApp: App {
    @StateObject private var monitor = BluetoothMonitor()

    var body: some Scene {
        MenuBarExtra("蓝牙弹窗", systemImage: "dot.radiowaves.left.and.right") {
            BluetoothMenuContentView(monitor: monitor)
                .onAppear {
                    monitor.onDeviceEvent = { event in
                        FloatingToastWindowManager.shared.show(event: event)
                    }
                }
        }
        .menuBarExtraStyle(.window)
    }
}
```

这个文件不应该再继续塞大量 View、Manager 或 Monitor 逻辑。

---

### Resources

```text
Resources
├── Info.plist
└── Assets.xcassets
```

这里放资源和配置。

#### Info.plist

当前 `Info.plist` 已经移动到：

```text
Resources/Info.plist
```

因此 Xcode 里必须配置：

```text
TARGETS -> BluetoothPopup -> Build Settings -> Info.plist File
```

值应为：

```text
Resources/Info.plist
```

如果错误地还是：

```text
BluetoothPopup/Info.plist
```

就会出现：

```text
Build input file cannot be found:
'/Users/bysan/Projects/BluetoothPopup/BluetoothPopup/Info.plist'
```

修复方式：

```text
Build Settings
↓
搜索 Info.plist File
↓
改成 Resources/Info.plist
```

#### Assets.xcassets

这里放 App 图标和资源。

当前 App 图标配置重点：

```text
Assets.xcassets
└── AppIcon
```

Target 里应确认：

```text
TARGETS -> BluetoothPopup -> General -> App Icons and Launch Screen -> App Icon
```

为：

```text
AppIcon
```

如果图标不更新，可能是：

1. AppIcon 没填好；
2. Target 没指向 AppIcon；
3. `/Applications` 里还是旧版本；
4. Finder 图标缓存未刷新；
5. 构建产物没有重新复制到 `/Applications`。

---

### Models

```text
Models
├── Models.swift
└── FloatingToastModel.swift
```

这里放数据模型和全局常量。

#### Models.swift

包含：

```text
BluetoothDeviceState
BluetoothDeviceEvent
ToastLayout
BluetoothThemeDefaults
```

##### BluetoothDeviceState

表示一个蓝牙设备当前状态。

核心字段：

```swift
let id: String
let name: String
let address: String
let isConnected: Bool
```

其中：

```swift
displayAddress
```

用于在 UI 中显示地址。

如果是 GameController 虚拟地址：

```text
gamecontroller:
```

则显示为：

```text
GameController 在线
```

##### BluetoothDeviceEvent

表示一次连接或断开事件。

核心字段：

```swift
deviceName
displayAddress
isConnected
timestamp
```

它用于触发右上角弹窗。

##### ToastLayout

统一管理弹窗尺寸和素材参数。

包括：

```text
默认素材宽度
默认素材高度
默认缩放
默认中心偏移
最小/最大宽度
最小/最大高度
最小/最大缩放
最小/最大偏移
默认字号
最小/最大字号
弹窗宽高计算
```

这个结构体的作用是：

```text
避免尺寸相关魔法数字散落在不同 View 中
```

##### BluetoothThemeDefaults

统一管理默认主题：

```text
连接颜色
断开颜色
连接标语
断开标语
默认字体
默认字号
```

#### FloatingToastModel.swift

包含：

```text
FloatingToastModel
```

它是右上角弹窗的状态模型。

字段：

```swift
@Published var event: BluetoothDeviceEvent
@Published var isVisible: Bool
```

用途：

```text
FloatingToastWindowManager 创建它
FloatingToastView 观察它
当 isVisible 变化时，SwiftUI 自动刷新弹窗动画
```

---

### Monitors

```text
Monitors
└── BluetoothMonitor.swift
```

这里放蓝牙检测逻辑。

#### BluetoothMonitor

职责：

1. 读取蓝牙设备
2. 合并不同来源的设备
3. 自动刷新
4. 深度扫描
5. 判断连接/断开事件
6. 触发弹窗事件回调

核心公开属性：

```swift
@Published var devices: [BluetoothDeviceState]
@Published var lastUpdateText: String
@Published var isRefreshing: Bool
@Published var autoRefreshDescription: String
```

核心回调：

```swift
var onDeviceEvent: ((BluetoothDeviceEvent) -> Void)?
```

当检测到设备连接或断开时，会调用：

```swift
onDeviceEvent?(event)
```

然后 App 入口里会调用：

```swift
FloatingToastWindowManager.shared.show(event: event)
```

#### 蓝牙数据来源

当前有三个读取函数：

```swift
readDevicesFromIOBluetooth()
readDevicesFromGameController()
readDevicesFromSystemProfiler()
```

##### IOBluetooth

优点：

```text
速度快
适合高频刷新
可以读取已配对设备
可以读取连接状态
```

缺点：

```text
某些设备名称或状态可能不完整
```

##### GameController

优点：

```text
可以捕获 Xbox 手柄等控制器设备
```

缺点：

```text
不是所有蓝牙设备都属于 GameController
```

##### system_profiler

优点：

```text
信息更完整
能补充系统蓝牙信息
```

缺点：

```text
调用较慢
高频调用会导致卡顿
```

因此当前设计：

```text
普通刷新：IOBluetooth + GameController
深度扫描：低频 system_profiler
```

#### 设备合并逻辑

多个来源可能返回同一个设备。

例如：

```text
IOBluetooth 返回 HUAWEI FreeBuds 7i
system_profiler 也返回 HUAWEI FreeBuds 7i
```

因此需要合并。

合并依据包括：

```text
真实蓝牙地址相同
标准化设备名相同
设备名看起来像同一个设备
```

相关函数：

```swift
mergeDeviceSources(_:)
normalizedDeviceName(_:)
namesLookLikeSameDevice(_:_:)
chooseBetterDeviceName(_:_:)
chooseBetterAddress(_:_:)
```

#### 状态变化检测

核心函数：

```swift
detectStateChangesAndEmitEvents(_:)
```

它会维护上一轮状态：

```swift
previousConnectionStates
previousDeviceInfo
```

然后与当前状态比较。

如果发现：

```text
false -> true
```

触发连接事件。

如果发现：

```text
true -> false
```

触发断开事件。

如果某个之前已连接的设备突然从列表中消失，也按断开处理。

---

### Managers

```text
Managers
├── MediaImageCache.swift
├── MediaPickerCoordinator.swift
├── FloatingToastWindowManager.swift
├── ColorPickerWindowManager.swift
└── FontPickerWindowManager.swift
```

这里放系统级管理逻辑。

---

#### MediaImageCache.swift

负责图片和 GIF 的加载与缓存。

核心方法：

```swift
staticPreviewImage(for:)
freshAnimatedImage(for:)
image(for:)
preload(path:)
remove(path:)
```

##### staticPreviewImage

用于菜单设置区静态预览。

特点：

```text
使用缓存
避免菜单界面反复从磁盘读取图片
```

##### freshAnimatedImage

用于真实弹窗 GIF 播放。

特点：

```text
每次创建新的 NSImage
避免菜单预览和真实弹窗共用同一个 GIF 动画状态
减少 GIF 跳帧
```

##### 为什么需要区分静态预览和真实弹窗

因为 GIF 的动画状态可能和 `NSImage` 实例有关。

如果菜单预览和右上角弹窗共享同一个 `NSImage`，可能出现：

```text
GIF 跳帧
GIF 从奇怪的帧开始播放
连接弹窗卡顿
菜单区影响弹窗区
```

所以当前策略是：

```text
菜单预览：缓存
真实弹窗：新建
```

---

#### MediaPickerCoordinator.swift

负责打开图片/GIF 文件选择器。

使用的是：

```swift
NSOpenPanel
```

而不是 SwiftUI 的 `.sheet`。

原因：

```text
MenuBarExtra 的窗口比较特殊
直接用 sheet 容易出现窗口不置顶、提前消失、被菜单窗口遮挡等问题
```

当前通过：

```swift
retainedPanel
```

强引用 `NSOpenPanel`，避免用户还没有点击 `Open` 或 `Cancel` 时面板被释放。

核心方法：

```swift
pickImageOrGIF(title:completion:)
```

返回：

```swift
URL?
```

如果用户选择文件：

```text
返回文件 URL
```

如果用户取消：

```text
返回 nil
```

---

#### FloatingToastWindowManager.swift

负责右上角弹窗窗口本身。

注意：

```text
ToastViews.swift 负责弹窗里面长什么样
FloatingToastWindowManager.swift 负责弹窗窗口如何创建、显示、定位、隐藏
```

它使用：

```swift
NSPanel
```

创建无边框浮动窗口。

核心方法：

```swift
show(event:)
```

主要流程：

```text
收到 BluetoothDeviceEvent
↓
计算当前连接/断开状态对应的弹窗宽高
↓
如果已有弹窗窗口，复用并更新内容
↓
如果没有弹窗窗口，创建 NSPanel
↓
把 FloatingToastView 放进 NSHostingView
↓
定位到主屏幕右上角
↓
显示
↓
定时隐藏
```

弹窗窗口特点：

```text
borderless
nonactivatingPanel
floating level
clear background
canJoinAllSpaces
transient
ignoresCycle
```

目的：

```text
右上角弹窗出现时不抢焦点
不打断用户当前操作
```

---

#### ColorPickerWindowManager.swift

包含三部分：

```text
ColorPickerWindowManager
ColorPickerPanelView
TopLevelColorPickerButton
```

##### ColorPickerWindowManager

负责创建颜色选择窗口。

使用：

```swift
NSPanel
```

原因：

```text
需要窗口置顶
需要取消/应用逻辑
需要独立于 MenuBarExtra
```

##### ColorPickerPanelView

颜色窗口内容。

内部有临时状态：

```swift
@State private var selectedHex: String
```

只有点击：

```text
应用
```

才写回外部。

点击：

```text
取消
```

不保存。

点击：

```text
恢复系统默认
```

只是把临时颜色切回默认值，仍需点击应用才生效。

##### TopLevelColorPickerButton

菜单设置区里的颜色按钮。

点击后打开颜色选择窗口。

---

#### FontPickerWindowManager.swift

包含三部分：

```text
FontCatalog
FontPickerWindowManager
FontPickerPanelView
```

##### FontCatalog

负责读取系统字体。

当前使用：

```swift
CTFontManagerCopyAvailablePostScriptNames()
```

读取系统所有可用 PostScript 字体名。

同时维护两组字体：

```swift
postScriptFontNames
commonFontNames
```

其中：

```text
postScriptFontNames：系统全部字体
commonFontNames：常用字体
```

这样可以避免未搜索时一次性渲染大量字体导致卡顿。

##### FontPickerWindowManager

负责创建字体选择窗口。

使用：

```swift
NSPanel
```

##### FontPickerPanelView

字体窗口内容。

功能：

```text
搜索字体
显示常用字体
可选显示全部字体
选择系统默认
预览字体效果
取消
恢复系统默认
应用
```

---

### Views

```text
Views
├── BluetoothMenuContentView.swift
├── BluetoothDeviceRowView.swift
├── AnimatedMediaView.swift
├── ScaledMediaCanvasView.swift
└── ToastViews.swift
```

这里放 SwiftUI 视图。

---

#### BluetoothMenuContentView.swift

这是菜单栏主窗口。

它是目前最大的 View。

职责：

```text
显示标题
显示刷新状态
显示设备列表
显示自动刷新设置
显示深度扫描设置
显示 GIF 播放设置
显示轻量渲染设置
显示连接素材设置
显示断开素材设置
显示说明书
显示刷新按钮
显示退出按钮
```

它持有：

```swift
@ObservedObject var monitor: BluetoothMonitor
```

并通过 `@AppStorage` 持久化大量用户设置。

##### 主界面布局

整体结构大致是：

```text
VStack
├── headerView
├── compactStatusView
├── Divider
├── deviceListView
├── Divider
├── settingsView
├── Divider
└── footerView
```

##### 自动刷新区域

包括：

```text
自动刷新开关
刷新间隔输入框
刷新间隔 Stepper
```

刷新间隔最低：

```text
100 ms
```

Stepper 每次变化：

```text
100 ms
```

##### 深度扫描区域

包括：

```text
深度扫描开关
深度扫描间隔输入框
深度扫描 Stepper
```

深度扫描最小：

```text
5 秒
```

它会低频调用 `system_profiler`。

##### GIF 设置

包括：

```text
设置区播放 GIF
轻量弹窗渲染
```

其中：

```text
设置区播放 GIF
```

只影响菜单设置区预览，不影响右上角真实弹窗。

##### 素材编辑区域

由：

```swift
mediaEditorBlock(...)
```

生成。

连接和断开各调用一次。

每个 block 包含：

```text
标题
更换图片/GIF
清除
颜色设置
标语输入
字体设置
字号设置
素材预览
宽度滑块与输入框
高度滑块与输入框
缩放滑块与输入框
中心X滑块与输入框
中心Y滑块与输入框
```

##### 数值输入逻辑

数值输入框使用：

```text
CommitDoubleTextField
CommitIntTextField
```

特点：

```text
用户输入时不立即生效
按 Enter 后才提交
输入非法则恢复原值
```

##### 颜色和字体历史

`BluetoothMenuContentView` 里维护：

```text
连接区上次字体
断开区上次字体
连接区上次颜色
断开区上次颜色
```

相关函数：

```swift
applyFontSelection
saveLastFontName
lastFontName
canApplyLastFont
applyLastFont

applyColorSelection
saveLastColorHex
lastColorHex
canApplyLastColor
applyLastColor
```

这些函数负责“应用上次”的状态切换。

---

#### BluetoothDeviceRowView.swift

负责单个设备行。

显示：

```text
状态圆点
设备名称
设备地址
已连接/未连接标签
```

它只依赖：

```swift
BluetoothDeviceState
```

---

#### AnimatedMediaView.swift

负责把 AppKit 的：

```swift
NSImageView
```

包装成 SwiftUI View。

原因：

```text
SwiftUI 原生 Image 对 GIF 动画支持不够直接
NSImageView 可以更自然地处理 GIF
```

核心协议：

```swift
NSViewRepresentable
```

当前根据：

```swift
shouldAnimate
```

决定：

```text
true：使用 freshAnimatedImage
false：使用 staticPreviewImage
```

---

#### ScaledMediaCanvasView.swift

负责在固定画布里显示图片/GIF。

支持：

```text
画布宽度
画布高度
素材缩放
中心 X 偏移
中心 Y 偏移
```

它的设计逻辑是：

```text
外层画布固定宽高
素材在画布内部缩放和移动
超出画布部分裁剪
缩小时周围保留透明区域
```

这正是之前需求里提到的：

```text
如果缩放不满足宽高，就填充透明
```

当前通过：

```swift
ZStack {
    Color.clear
    AnimatedMediaView(...)
}
.frame(width: canvasWidth, height: canvasHeight)
.clipShape(...)
```

实现。

---

#### ToastViews.swift

包含：

```text
DefaultToastAnimatedIconView
FloatingToastView
FloatingToastCardView
```

##### DefaultToastAnimatedIconView

没有自定义图片/GIF 时使用。

显示一个系统图标。

##### FloatingToastView

弹窗根 View。

观察：

```swift
FloatingToastModel
```

根据：

```swift
model.isVisible
```

控制：

```text
opacity
scaleEffect
offset
animation
```

##### FloatingToastCardView

真正的弹窗卡片 UI。

根据连接/断开状态读取：

```text
连接素材或断开素材
连接颜色或断开颜色
连接标语或断开标语
连接字体或断开字体
连接字号或断开字号
```

弹窗中：

```text
标语
设备名
设备地址
```

统一使用用户自定义颜色和字体。

---

### Support

```text
Support
├── Color+Hex.swift
├── FontHelper.swift
└── CommitTextFields.swift
```

这里放通用工具和小组件。

---

#### Color+Hex.swift

给 `Color` 增加十六进制转换能力。

提供：

```swift
init(hexString:fallback:)
toHexString(defaultHex:)
```

用途：

```text
颜色设置使用 #RRGGBB 存储
SwiftUI 显示时转成 Color
用户选择颜色后再转回 #RRGGBB
```

---

#### FontHelper.swift

提供：

```swift
customSloganFont(fontName:fontSize:)
```

逻辑：

```text
如果 fontName 为空：使用系统默认半粗体
如果 fontName 不为空：使用 .custom(fontName, size:)
字号通过 ToastLayout.sloganFontSize 做范围限制
```

---

#### CommitTextFields.swift

包含：

```text
CommitDoubleTextField
CommitIntTextField
```

这两个输入框的共同特点：

```text
编辑时不实时写入外部 value
按 Enter 后才提交
输入非法则恢复原值
失焦时同步显示当前有效值
```

这用于解决：

```text
用户输入数值时，不希望每输入一个字符就触发 UI 变化
```

---

## 数据流说明

### 蓝牙状态检测数据流

```text
Timer 自动刷新
↓
BluetoothMonitor.refreshDevices()
↓
readDevicesFromIOBluetooth()
readDevicesFromGameController()
可选 readDevicesFromSystemProfiler()
↓
mergeDeviceSources()
↓
devices 更新
↓
BluetoothMenuContentView 设备列表刷新
```

### 连接/断开事件数据流

```text
BluetoothMonitor.refreshDevices()
↓
detectStateChangesAndEmitEvents()
↓
生成 BluetoothDeviceEvent
↓
onDeviceEvent?(event)
↓
BluetoothPopupApp.swift 中接收回调
↓
FloatingToastWindowManager.shared.show(event:)
↓
创建或更新 FloatingToastModel
↓
FloatingToastView / FloatingToastCardView 显示右上角弹窗
```

### 自定义素材数据流

```text
用户点击 更换图片/GIF
↓
MediaPickerCoordinator 打开 NSOpenPanel
↓
用户选择图片/GIF
↓
复制到 Application Support/BluetoothPopup
↓
保存路径到 @AppStorage
↓
菜单预览刷新
↓
真实弹窗读取对应路径显示素材
```

### 字体选择数据流

```text
用户点击 选择字体
↓
FontPickerWindowManager 打开 NSPanel
↓
FontPickerPanelView 搜索/选择字体
↓
用户点击 应用
↓
BluetoothMenuContentView.applyFontSelection()
↓
保存当前字体到 lastFont
↓
写入新字体到 @AppStorage
↓
菜单预览和真实弹窗更新
```

### 颜色选择数据流

```text
用户点击 标题颜色
↓
ColorPickerWindowManager 打开 NSPanel
↓
ColorPickerPanelView 临时选择颜色
↓
用户点击 应用
↓
BluetoothMenuContentView.applyColorSelection()
↓
保存当前颜色到 lastColor
↓
写入新颜色到 @AppStorage
↓
菜单预览和真实弹窗更新
```

---

## 用户设置存储说明

当前大量设置使用：

```swift
@AppStorage
```

本质上会存到 App 的 UserDefaults 中。

### 自动刷新相关

```text
autoRefreshEnabled
refreshIntervalMs
deepScanEnabled
deepScanIntervalSec
```

### 性能相关

```text
menuPreviewGIFEnabled
lightweightRenderingEnabled
```

### 连接素材相关

```text
toastConnectMediaPath
toastConnectMediaWidth
toastConnectMediaHeight
toastConnectMediaScale
toastConnectMediaOffsetX
toastConnectMediaOffsetY
```

### 断开素材相关

```text
toastDisconnectMediaPath
toastDisconnectMediaWidth
toastDisconnectMediaHeight
toastDisconnectMediaScale
toastDisconnectMediaOffsetX
toastDisconnectMediaOffsetY
```

### 主题相关

```text
connectedColorHex
disconnectedColorHex
connectedSlogan
disconnectedSlogan
connectedFontName
disconnectedFontName
connectedFontSize
disconnectedFontSize
```

### 历史字体/颜色相关

```text
lastConnectedToastFontName
lastDisconnectedToastFontName
hasLastConnectedToastFontName
hasLastDisconnectedToastFontName

lastConnectedToastColorHex
lastDisconnectedToastColorHex
hasLastConnectedToastColorHex
hasLastDisconnectedToastColorHex
```

---

## Xcode 配置说明

### Target Membership

每次新增 Swift 文件后，都要确认：

```text
Target Membership -> BluetoothPopup
```

否则可能出现：

```text
Cannot find 'xxx' in scope
```

原因：

```text
文件虽然在左侧 Project Navigator 中可见
但没有加入当前 App Target
所以不会参与编译
```

### Info.plist File

当前必须配置：

```text
TARGETS -> BluetoothPopup -> Build Settings -> Info.plist File
```

为：

```text
Resources/Info.plist
```

### App Icon

当前 App 图标通过：

```text
Resources/Assets.xcassets/AppIcon
```

管理。

需要确认：

```text
TARGETS -> BluetoothPopup -> General -> App Icons and Launch Screen -> App Icon
```

为：

```text
AppIcon
```

### App Sandbox

当前开发阶段建议：

```text
关闭 App Sandbox
```

原因是当前打开 App Sandbox 后会在启动早期卡在：

```text
libsystem_secinit.dylib
_libsecinit_appsandbox.cold.6
Thread 1: EXC_BREAKPOINT
```

关闭后可以正常启动，说明问题与：

```text
Sandbox
Entitlements
Signing
```

有关，不是 Swift 代码本身。

后续正式分发时再重新配置。

如果后续重新启用 App Sandbox，至少要关注：

```text
Hardware -> Bluetooth
File Access -> User Selected File -> Read/Write
```

---

## 构建和运行

### 编译

```text
Command + B
```

如果成功：

```text
Build Succeeded
```

### 运行

```text
Command + R
```

运行后，菜单栏右侧应该出现蓝牙弹窗图标。

### 停止

```text
Xcode 左上角 Stop 按钮
```

或者如果出现：

```text
Replace "BluetoothPopup"?
```

建议选择：

```text
Replace
```

不要选择：

```text
Add
```

否则可能出现多个菜单栏实例。

---

## 构建产物说明

Xcode 默认会把构建产物放在 DerivedData 中。

可以用下面命令查找：

```bash
find ~/Library/Developer/Xcode/DerivedData -name "BluetoothPopup.app" -type d 2>/dev/null
```

项目中也曾经配置过 `Products` 文件夹，用来保存构建后的 `.app`。

但注意：

```text
Products/BluetoothPopup.app
```

是构建产物，不是源码。

建议：

```text
不要提交 Products/
不要提交 *.app
```

---

## 推荐 .gitignore

建议项目根目录创建：

```text
.gitignore
```

内容：

```gitignore
# macOS
.DS_Store

# Xcode user state
xcuserdata/
*.xcuserstate

# Build output
build/
DerivedData/
Products/
*.app

# Swift Package Manager
.swiftpm/

# Temporary files
*.tmp
*.log

# Xcode indexing
Index.noindex/
```

如果 `Products/` 只是本地测试构建产物，应该忽略。

---

## 常见问题和排错记录

### Build input file cannot be found: Info.plist

错误示例：

```text
Build input file cannot be found:
'/Users/bysan/Projects/BluetoothPopup/BluetoothPopup/Info.plist'
```

原因：

```text
Info.plist 被移动到了 Resources/Info.plist
但 Target 的 Info.plist File 仍指向旧路径
```

解决：

```text
TARGETS -> BluetoothPopup -> Build Settings -> Info.plist File
```

改为：

```text
Resources/Info.plist
```

---

### Cannot find xxx in scope

常见原因：

```text
新建的 Swift 文件没有加入 Target Membership
```

解决：

```text
点对应 Swift 文件
右侧 File Inspector
Target Membership
勾选 BluetoothPopup
```

---

### Invalid redeclaration of xxx

常见原因：

```text
拆文件时用了复制
原文件里的旧定义没有删除
导致同一个 struct/class 在两个文件中都存在
```

解决：

```text
回到旧文件
删除重复定义
```

---

### App Sandbox 开启后启动崩溃

现象：

```text
libsystem_secinit.dylib
_libsecinit_appsandbox.cold.6
Thread 1: EXC_BREAKPOINT
```

当前验证结果：

```text
关闭 App Sandbox 后可以正常启动
```

结论：

```text
问题集中在 App Sandbox / entitlements / signing 配置
不是 SwiftUI 代码拆分问题
```

当前建议：

```text
开发阶段保持 App Sandbox 关闭
后续正式分发前再修
```

---

### Xcode 提示 Replace "BluetoothPopup"?

意思：

```text
当前已经有一个 BluetoothPopup 实例在运行或暂停
Xcode 询问是否停止旧实例并启动新实例
```

建议选择：

```text
Replace
```

不建议选择：

```text
Add
```

因为菜单栏 App 启动多个实例会混乱。

---

### 图标不更新

可能原因：

```text
AppIcon 没配置正确
Target 没指向 AppIcon
/Applications 中还是旧 App
Finder 图标缓存没刷新
```

建议：

```text
Clean Build Folder
重新 Build
删除 /Applications/BluetoothPopup.app
复制新的 .app
必要时重启 Finder
```

---

### GIF 卡顿

曾经排查过：

```text
字体扫描会导致菜单和弹窗卡顿
```

当前改进：

```text
字体选择移动到独立窗口
未搜索时只显示常用字体
真实弹窗使用 freshAnimatedImage
菜单预览可关闭 GIF 播放
轻量弹窗渲染可减少视觉效果开销
```

---

## 当前已完成重构步骤

已经完成：

```text
1. 拆 Models.swift
2. 拆 FloatingToastModel.swift
3. 拆 Color+Hex.swift
4. 拆 FontHelper.swift
5. 拆 CommitTextFields.swift
6. 拆 MediaImageCache.swift
7. 拆 MediaPickerCoordinator.swift
8. 拆 FloatingToastWindowManager.swift
9. 拆 ColorPickerWindowManager.swift
10. 拆 FontPickerWindowManager.swift
11. 拆 BluetoothMonitor.swift
12. 拆 BluetoothDeviceRowView.swift
13. 拆 AnimatedMediaView.swift
14. 拆 ScaledMediaCanvasView.swift
15. 拆 ToastViews.swift
16. 拆 BluetoothMenuContentView.swift
17. 删除 ContentView.swift
18. 修复 Info.plist 路径
19. 验证关闭 App Sandbox 后可运行
```

---

## 当前待办事项

### 近期优先级高

- 写 `.gitignore`
- 移除 Xcode 左侧 `Products/BluetoothPopup.app` 引用
- 确认 `Products/` 不被 Git 提交
- 确认 `README.md` 已保存
- 运行完整功能测试
- 再提交 Git

### 中期优化

- 进一步拆分 `BluetoothMenuContentView.swift`
- 把素材设置区拆成独立 View
- 把字体/颜色历史逻辑抽成独立 helper
- 增加配置导入/导出
- 增加恢复全部默认设置
- 增加开机自启动
- 增加 Release 构建说明
- 增加截图和演示 GIF

### 后期分发

- 重新研究 App Sandbox
- 修复 entitlements
- 配置 Developer ID 或正式签名
- 研究 notarization
- 添加 Release 页面
- 打包 DMG

---

## 推荐开发流程

每次修改建议按这个顺序：

```text
修改代码
↓
Command + B
↓
Command + R
↓
手动测试菜单栏
↓
测试图片/GIF 更换
↓
测试字体窗口
↓
测试颜色窗口
↓
测试连接/断开弹窗
↓
git status
↓
git add .
↓
git commit
↓
git push
```

不要在没有运行测试的情况下直接提交。

---

## 当前 Git 提交建议

等 README 和 `.gitignore` 都写完后，可以提交：

```bash
git status
git add .
git commit -m "Refactor project structure and add documentation"
git push
```

---

## 个人开发备注

当前这个项目虽然是小工具，但已经涉及：

```text
SwiftUI
AppKit
MenuBarExtra
NSPanel
NSOpenPanel
NSImageView
IOBluetooth
GameController
UserDefaults / AppStorage
Xcode Target
Info.plist
App Sandbox
GitHub
```

所以后续维护时，不要只把它当成简单 SwiftUI 页面。

如果出现问题，优先判断属于哪一类：

```text
编译问题
运行问题
Xcode 配置问题
Info.plist 路径问题
Target Membership 问题
Sandbox / Entitlements 问题
蓝牙检测问题
菜单栏窗口问题
弹窗窗口问题
GIF/图片渲染问题
用户设置持久化问题
```

这样排查会更快。

---

## License

当前暂未指定 License。

如果后续准备公开开源，建议添加明确 License，例如：

```text
MIT License
```

如果只是个人项目，也可以暂时不添加。

## 终端编译

核心流程是：

```text
修好 AppIcon.appiconset
↓
Release 构建
↓
检查 .app 资源是否正常
↓
复制到 /Applications
↓
刷新 Finder/Dock 图标缓存
↓
打开 App
```

`xcodebuild` 是 Apple 提供的命令行构建工具，可以对 Xcode project/workspace 执行 build、archive、test 等操作；App 图标推荐通过 Asset Catalog 配置。([Apple Developer](https://developer.apple.com/library/archive/technotes/tn2339/_index.html?utm_source=chatgpt.com))

------

### 只生成 Release 版 `.app`

在项目根目录执行：

```bash
cd ~/Projects/BluetoothPopup

rm -rf LocalBuild

xcodebuild \
  -project BluetoothPopup.xcodeproj \
  -scheme BluetoothPopup \
  -configuration Release \
  -derivedDataPath LocalBuild \
  build
```

生成结果在：

```bash
~/Projects/BluetoothPopup/LocalBuild/Build/Products/Release/BluetoothPopup.app
```

检查是否生成成功：

```bash
ls -la LocalBuild/Build/Products/Release/BluetoothPopup.app
```

------

### 检查 App 图标资源是否进包

构建完成后执行：

```bash
find LocalBuild/Build/Products/Release/BluetoothPopup.app/Contents/Resources \
  -maxdepth 2 \
  -type f \
  -print
```

正常情况下，不能是空的。应该能看到类似：

```text
Assets.car
```

或者图标相关资源。

如果这里是空的，说明资源没有正确打进 `.app`。

------

### 复制到系统“应用程序”

```bash
rm -rf /Applications/BluetoothPopup.app

cp -R LocalBuild/Build/Products/Release/BluetoothPopup.app /Applications/
```

确认复制成功：

```bash
ls -ld /Applications/BluetoothPopup.app
```

在 Finder 中定位：

```bash
open -R /Applications/BluetoothPopup.app
```

直接打开：

```bash
open /Applications/BluetoothPopup.app
```

------

### 刷新 Finder / Dock 图标缓存

如果 App 能打开，但图标还是旧的，执行：

```bash
touch /Applications/BluetoothPopup.app

killall Finder
killall Dock

open -R /Applications/BluetoothPopup.app
```

------

### 如果以后图标又不对，重新生成 macOS AppIcon 槽位

你这次真正的问题是：`AppIcon.appiconset/Contents.json` 里只有 iOS/universal 1024 图绑定了文件，macOS 的 16、32、128、256、512 槽位没有 `filename`，所以 Xcode 没有生成有效 macOS 图标资源。

以后如果换图标，可以用下面这套命令从一张 1024 PNG 重新生成 macOS 图标槽位：

```bash
cd ~/Projects/BluetoothPopup

ICON_SRC="Resources/bt_popup.png"
ICON_DIR="Resources/Assets.xcassets/AppIcon.appiconset"

sips -z 16 16       "$ICON_SRC" --out "$ICON_DIR/icon_16x16.png"
sips -z 32 32       "$ICON_SRC" --out "$ICON_DIR/icon_16x16@2x.png"
sips -z 32 32       "$ICON_SRC" --out "$ICON_DIR/icon_32x32.png"
sips -z 64 64       "$ICON_SRC" --out "$ICON_DIR/icon_32x32@2x.png"
sips -z 128 128     "$ICON_SRC" --out "$ICON_DIR/icon_128x128.png"
sips -z 256 256     "$ICON_SRC" --out "$ICON_DIR/icon_128x128@2x.png"
sips -z 256 256     "$ICON_SRC" --out "$ICON_DIR/icon_256x256.png"
sips -z 512 512     "$ICON_SRC" --out "$ICON_DIR/icon_256x256@2x.png"
sips -z 512 512     "$ICON_SRC" --out "$ICON_DIR/icon_512x512.png"
sips -z 1024 1024   "$ICON_SRC" --out "$ICON_DIR/icon_512x512@2x.png"
```

然后确认 `Contents.json` 中 macOS 槽位都绑定了对应 `filename`。如果不确定，执行：

```bash
cat Resources/Assets.xcassets/AppIcon.appiconset/Contents.json
```

------

### 最常用的一键构建 + 安装命令

以后你大多数时候只需要这一整段：

```bash
cd ~/Projects/BluetoothPopup

rm -rf LocalBuild

xcodebuild \
  -project BluetoothPopup.xcodeproj \
  -scheme BluetoothPopup \
  -configuration Release \
  -derivedDataPath LocalBuild \
  build

find LocalBuild/Build/Products/Release/BluetoothPopup.app/Contents/Resources \
  -maxdepth 2 \
  -type f \
  -print

rm -rf /Applications/BluetoothPopup.app

cp -R LocalBuild/Build/Products/Release/BluetoothPopup.app /Applications/

touch /Applications/BluetoothPopup.app

killall Finder
killall Dock

open -R /Applications/BluetoothPopup.app
```

如果要直接启动，再加：

```bash
open /Applications/BluetoothPopup.app
```

------

### 记得 `.gitignore` 里忽略本地构建产物

```gitignore
LocalBuild/
Products/
*.app
```

`LocalBuild` 和 `Products` 都是构建产物，不是源码，不建议提交到 Git。

