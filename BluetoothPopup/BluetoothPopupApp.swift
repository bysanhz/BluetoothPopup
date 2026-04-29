//
//  BluetoothPopupApp.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 用 Xcode 打开本项目。
//  2. 确认 TARGETS -> BluetoothPopup -> Info 中已经添加：
//     Privacy - Bluetooth Always Usage Description
//  3. 确认 TARGETS -> BluetoothPopup -> Signing & Capabilities -> App Sandbox -> Hardware 中 Bluetooth 已勾选。
//  4. 点击左上角运行按钮，或者按 Command + R。
//  5. 运行后，在 macOS 顶部菜单栏右侧查看蓝牙图标。
//  6. 菜单中可开启/关闭自动刷新，并设置刷新间隔，单位为 ms。
//  7. 菜单中可选择自定义图片/GIF 作为连接/断开弹窗素材。
//  8. 菜单中可分别调节弹窗素材区域宽度和高度。
//  9. 检测到设备连接时，弹窗用绿色标识；检测到设备断开时，弹窗用红色标识。
//

import SwiftUI
import Foundation
import AppKit
import Combine
import IOBluetooth
import GameController
import UniformTypeIdentifiers


// ======== newADD start======
/// 表示一个蓝牙设备当前状态的数据结构。
///
/// 详细说明：
/// 这个结构体用于把系统蓝牙设备转换成 SwiftUI 容易显示的数据。
/// 每一个蓝牙设备包含名称、地址、是否连接等信息。
/// 对于 Xbox 手柄这类设备，GameController 可能没有真实蓝牙地址，
/// 因此 address 可能是 `gamecontroller:xxx` 这种虚拟标识。
///
/// Args:
/// - id: SwiftUI 列表识别用的唯一 ID。
/// - name: 蓝牙设备名称，例如 HUAWEI FreeBuds、Keyboard、Xbox Wireless Controller。
/// - address: 蓝牙设备地址或虚拟来源标识。
/// - isConnected: 当前设备是否处于连接状态。
///
/// Returns:
/// - 这是一个数据结构，不直接返回值。
///
/// Raises:
/// - 不抛出异常。
struct BluetoothDeviceState: Identifiable, Equatable {
    let id: String
    let name: String
    let address: String
    let isConnected: Bool

    /// 用于界面显示的地址文本。
    ///
    /// 详细说明：
    /// 如果是真实蓝牙地址，例如 `70-40-ff-2b-e7-68`，则直接显示。
    /// 如果是 GameController 生成的虚拟地址，则显示更容易理解的来源说明。
    ///
    /// Args:
    /// - 无。
    ///
    /// Returns:
    /// - 返回适合显示在界面上的地址或来源说明。
    ///
    /// Raises:
    /// - 不抛出异常。
    var displayAddress: String {
        if address.hasPrefix("gamecontroller:") {
            return "GameController 在线"
        }

        return address
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 表示一次蓝牙连接状态变化事件。
///
/// 详细说明：
/// 当某个设备从未连接变为已连接，或者从已连接变为未连接时，
/// 程序会创建一个 BluetoothDeviceEvent，并把它交给浮动动画窗口显示。
///
/// Args:
/// - deviceName: 设备名称。
/// - displayAddress: 设备地址或来源说明。
/// - isConnected: 当前事件是否为“已连接”。
/// - timestamp: 事件发生时间。
///
/// Returns:
/// - 这是一个事件数据结构，不直接返回值。
///
/// Raises:
/// - 不抛出异常。
struct BluetoothDeviceEvent: Identifiable, Equatable {
    let id = UUID()
    let deviceName: String
    let displayAddress: String
    let isConnected: Bool
    let timestamp: Date

    var symbolName: String {
        isConnected ? "checkmark.circle.fill" : "xmark.circle.fill"
    }

    /// 弹窗状态颜色。
    ///
    /// 详细说明：
    /// 连接事件使用绿色，断开事件使用红色。
    var tintColor: Color {
        isConnected ? .green : .red
    }

    var stateText: String {
        isConnected ? "已连接" : "已断开"
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 浮动动画弹窗的数据模型。
///
/// 详细说明：
/// 该模型被 SwiftUI 浮动弹窗 View 观察。
/// 当 `isVisible` 改变时，SwiftUI 会执行滑入、淡入、缩放等动画。
///
/// Args:
/// - event: 当前要显示的蓝牙事件。
///
/// Returns:
/// - 这是一个 ObservableObject，不直接返回值。
///
/// Raises:
/// - 不抛出异常。
final class FloatingToastModel: ObservableObject {
    @Published var event: BluetoothDeviceEvent
    @Published var isVisible: Bool = false

    init(event: BluetoothDeviceEvent) {
        self.event = event
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 统一管理弹窗尺寸。
///
/// 详细说明：
/// 弹窗尺寸不再写死，而是根据用户设置的素材区域宽度和高度动态计算。
/// 素材区域越大，弹窗尺寸会随之增大；素材较小时，弹窗会变窄，减少右侧空白。
///
/// Args:
/// - 无。
///
/// Returns:
/// - 这是一个工具结构体，不直接返回实例。
///
/// Raises:
/// - 不抛出异常。
struct ToastLayout {
    static let defaultMediaWidth: Double = 132
    static let defaultMediaHeight: Double = 104

    static let minMediaWidth: Double = 56
    static let maxMediaWidth: Double = 220

    static let minMediaHeight: Double = 56
    static let maxMediaHeight: Double = 180

    static let textWidth: CGFloat = 188

    /// 计算素材区域宽度。
    ///
    /// 详细说明：
    /// 将用户设置限制在 56px 到 220px 之间。
    ///
    /// Args:
    /// - rawValue: 用户设置的原始宽度。
    ///
    /// Returns:
    /// - 返回合法的 CGFloat 宽度。
    ///
    /// Raises:
    /// - 不抛出异常。
    static func mediaWidth(from rawValue: Double) -> CGFloat {
        let value = rawValue == 0 ? defaultMediaWidth : rawValue
        return CGFloat(max(minMediaWidth, min(value, maxMediaWidth)))
    }

    /// 计算素材区域高度。
    ///
    /// 详细说明：
    /// 将用户设置限制在 56px 到 180px 之间。
    ///
    /// Args:
    /// - rawValue: 用户设置的原始高度。
    ///
    /// Returns:
    /// - 返回合法的 CGFloat 高度。
    ///
    /// Raises:
    /// - 不抛出异常。
    static func mediaHeight(from rawValue: Double) -> CGFloat {
        let value = rawValue == 0 ? defaultMediaHeight : rawValue
        return CGFloat(max(minMediaHeight, min(value, maxMediaHeight)))
    }

    /// 计算弹窗宽度。
    ///
    /// 详细说明：
    /// 弹窗宽度 = 左侧边距 + 素材宽度 + 间距 + 文本区宽度 + 右侧边距。
    /// 文本区使用较紧凑的固定宽度，避免右侧出现过多空白。
    ///
    /// Args:
    /// - rawMediaWidth: 用户设置的素材宽度。
    ///
    /// Returns:
    /// - 返回弹窗宽度。
    ///
    /// Raises:
    /// - 不抛出异常。
    static func toastWidth(from rawMediaWidth: Double) -> CGFloat {
        let mediaWidth = mediaWidth(from: rawMediaWidth)
        return min(460, max(292, 8 + mediaWidth + 10 + textWidth + 10))
    }

    /// 计算弹窗高度。
    ///
    /// 详细说明：
    /// 弹窗高度会跟随素材高度变化，确保素材完整显示。
    ///
    /// Args:
    /// - rawMediaHeight: 用户设置的素材高度。
    ///
    /// Returns:
    /// - 返回弹窗高度。
    ///
    /// Raises:
    /// - 不抛出异常。
    static func toastHeight(from rawMediaHeight: Double) -> CGFloat {
        let mediaHeight = mediaHeight(from: rawMediaHeight)
        return max(82, mediaHeight + 16)
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 管理右上角浮动动画弹窗。
///
/// 详细说明：
/// 这个类使用 NSPanel 创建一个不抢焦点的浮动小窗，
/// 再用 NSHostingView 承载 SwiftUI 写的动画卡片。
/// 弹窗尺寸会根据用户设置的素材区域宽度和高度动态计算。
///
/// Args:
/// - 无。
///
/// Returns:
/// - 这是一个单例管理器，不直接返回值。
///
/// Raises:
/// - 不抛出异常。
final class FloatingToastWindowManager {
    static let shared = FloatingToastWindowManager()

    private var panel: NSPanel?
    private var model: FloatingToastModel?
    private var hideWorkItem: DispatchWorkItem?

    private init() {}

    private var toastMediaWidthRaw: Double {
        let value = UserDefaults.standard.double(forKey: "toastMediaWidth")
        return value == 0 ? ToastLayout.defaultMediaWidth : value
    }

    private var toastMediaHeightRaw: Double {
        let value = UserDefaults.standard.double(forKey: "toastMediaHeight")
        return value == 0 ? ToastLayout.defaultMediaHeight : value
    }

    private var toastWidth: CGFloat {
        ToastLayout.toastWidth(from: toastMediaWidthRaw)
    }

    private var toastHeight: CGFloat {
        ToastLayout.toastHeight(from: toastMediaHeightRaw)
    }

    /// 显示蓝牙状态变化动画弹窗。
    ///
    /// 详细说明：
    /// 如果当前已经有弹窗，则更新弹窗内容并重新计时。
    /// 如果当前没有弹窗，则新建一个 NSPanel 并放置到屏幕右上角。
    ///
    /// Args:
    /// - event: 要显示的蓝牙连接/断开事件。
    ///
    /// Returns:
    /// - 无。
    ///
    /// Raises:
    /// - 不抛出异常。
    func show(event: BluetoothDeviceEvent) {
        DispatchQueue.main.async {
            self.hideWorkItem?.cancel()

            if let model = self.model, let panel = self.panel {
                model.event = event

                panel.setContentSize(
                    NSSize(width: self.toastWidth, height: self.toastHeight)
                )

                self.position(panel: panel)
                panel.orderFrontRegardless()

                withAnimation(.spring(response: 0.30, dampingFraction: 0.88, blendDuration: 0.08)) {
                    model.isVisible = true
                }

                self.scheduleHide(for: model)
                return
            }

            let model = FloatingToastModel(event: event)

            let panel = NSPanel(
                contentRect: NSRect(
                    x: 0,
                    y: 0,
                    width: self.toastWidth,
                    height: self.toastHeight
                ),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )

            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.level = .floating
            panel.hidesOnDeactivate = false
            panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
            panel.contentView = NSHostingView(rootView: FloatingToastView(model: model))

            self.model = model
            self.panel = panel

            self.position(panel: panel)
            panel.orderFrontRegardless()

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
                withAnimation(.spring(response: 0.30, dampingFraction: 0.88, blendDuration: 0.08)) {
                    model.isVisible = true
                }
            }

            self.scheduleHide(for: model)
        }
    }

    /// 把浮动窗口放到屏幕右上角。
    ///
    /// 详细说明：
    /// 使用主屏幕的 visibleFrame，避开菜单栏和 Dock。
    ///
    /// Args:
    /// - panel: 要定位的 NSPanel。
    ///
    /// Returns:
    /// - 无。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func position(panel: NSPanel) {
        guard let screen = NSScreen.main else {
            return
        }

        let margin: CGFloat = 14
        let frame = screen.visibleFrame

        let x = frame.maxX - toastWidth - margin
        let y = frame.maxY - toastHeight - margin

        panel.setFrame(
            NSRect(x: x, y: y, width: toastWidth, height: toastHeight),
            display: true
        )
    }

    /// 安排弹窗自动隐藏。
    ///
    /// 详细说明：
    /// 弹窗显示约 2.4 秒，然后执行淡出/滑出动画，最后关闭 NSPanel。
    ///
    /// Args:
    /// - model: 当前弹窗模型。
    ///
    /// Returns:
    /// - 无。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func scheduleHide(for model: FloatingToastModel) {
        let workItem = DispatchWorkItem { [weak self, weak model] in
            guard let self, let model else {
                return
            }

            withAnimation(.easeInOut(duration: 0.20)) {
                model.isVisible = false
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) { [weak self, weak model] in
                guard let self, let model else {
                    return
                }

                if self.model === model {
                    self.panel?.orderOut(nil)
                    self.panel = nil
                    self.model = nil
                }
            }
        }

        hideWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4, execute: workItem)
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 支持 GIF 动画的 NSImageView 包装。
///
/// 详细说明：
/// SwiftUI 的普通 Image 更适合静态图。
/// 这里用 NSImageView 并开启 `animates`，用于显示用户选择的 GIF 或图片。
/// 这一版通过容器 + Auto Layout 让 NSImageView 真正填满 SwiftUI 给它的 frame，
/// 并使用 `.scaleProportionallyUpOrDown` 保证图片/GIF完整显示、不裁切。
///
/// Args:
/// - filePath: 图片或 GIF 文件路径。
///
/// Returns:
/// - 返回 NSViewRepresentable 包装后的图片视图。
///
/// Raises:
/// - 不抛出异常。
struct AnimatedMediaView: NSViewRepresentable {
    let filePath: String

    final class Coordinator {
        var lastFilePath: String = ""
        weak var imageView: NSImageView?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        let container = NSView()
        container.wantsLayer = true
        container.layer?.masksToBounds = true

        let imageView = NSImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.imageAlignment = .alignCenter
        imageView.animates = true
        imageView.wantsLayer = true
        imageView.layer?.masksToBounds = true

        container.addSubview(imageView)

        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            imageView.topAnchor.constraint(equalTo: container.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        context.coordinator.imageView = imageView

        return container
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard context.coordinator.lastFilePath != filePath else {
            return
        }

        context.coordinator.lastFilePath = filePath

        guard let imageView = context.coordinator.imageView else {
            return
        }

        if FileManager.default.fileExists(atPath: filePath) {
            imageView.image = NSImage(contentsOfFile: filePath)
            imageView.imageScaling = .scaleProportionallyUpOrDown
            imageView.imageAlignment = .alignCenter
            imageView.animates = true
        } else {
            imageView.image = nil
        }
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 默认动画图标。
///
/// 详细说明：
/// 当用户没有选择自定义图片/GIF 时，弹窗左侧显示一个会呼吸缩放的状态图标。
/// 连接时为绿色，断开时为红色。
///
/// Args:
/// - event: 当前蓝牙连接/断开事件。
///
/// Returns:
/// - 返回 SwiftUI 动画图标。
///
/// Raises:
/// - 不抛出异常。
struct DefaultToastAnimatedIconView: View {
    let event: BluetoothDeviceEvent

    @State private var isPulsing = false

    var body: some View {
        ZStack {
            Circle()
                .fill(event.tintColor.opacity(0.12))
                .frame(width: 48, height: 48)
                .scaleEffect(isPulsing ? 1.12 : 0.92)
                .opacity(isPulsing ? 0.65 : 1.0)

            Circle()
                .fill(event.tintColor.opacity(0.18))
                .frame(width: 38, height: 38)

            Image(systemName: event.symbolName)
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(event.tintColor)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        }
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 浮动动画弹窗根 View。
///
/// 详细说明：
/// 使用右上角轻量通知样式。
/// 弹窗大小会随着用户设置的素材区域宽度和高度变化。
///
/// Args:
/// - model: 浮动弹窗的数据模型。
///
/// Returns:
/// - 返回 SwiftUI View。
///
/// Raises:
/// - 不抛出异常。
struct FloatingToastView: View {
    @ObservedObject var model: FloatingToastModel

    @AppStorage("toastMediaWidth") private var toastMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastMediaHeight") private var toastMediaHeightRaw: Double = ToastLayout.defaultMediaHeight

    private var toastWidth: CGFloat {
        ToastLayout.toastWidth(from: toastMediaWidthRaw)
    }

    private var toastHeight: CGFloat {
        ToastLayout.toastHeight(from: toastMediaHeightRaw)
    }

    var body: some View {
        ZStack {
            FloatingToastCardView(event: model.event)
                .opacity(model.isVisible ? 1.0 : 0.0)
                .scaleEffect(model.isVisible ? 1.0 : 0.96, anchor: .topTrailing)
                .offset(x: model.isVisible ? 0 : 22, y: model.isVisible ? 0 : -5)
        }
        .frame(width: toastWidth, height: toastHeight)
        .animation(
            .spring(response: 0.30, dampingFraction: 0.88, blendDuration: 0.08),
            value: model.isVisible
        )
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 浮动动画卡片 View。
///
/// 详细说明：
/// 显示蓝牙连接/断开的状态、设备名和设备地址。
/// 如果用户选择了图片/GIF，则左侧显示用户素材；否则显示默认动画图标。
/// 连接状态使用绿色，断开状态使用红色。
/// 用户素材使用完整显示模式，不裁切。
///
/// Args:
/// - event: 当前蓝牙事件。
///
/// Returns:
/// - 返回 SwiftUI View。
///
/// Raises:
/// - 不抛出异常。
struct FloatingToastCardView: View {
    let event: BluetoothDeviceEvent

    @AppStorage("toastMediaPath") private var toastMediaPath: String = ""
    @AppStorage("toastMediaWidth") private var toastMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastMediaHeight") private var toastMediaHeightRaw: Double = ToastLayout.defaultMediaHeight

    private var mediaWidth: CGFloat {
        ToastLayout.mediaWidth(from: toastMediaWidthRaw)
    }

    private var mediaHeight: CGFloat {
        ToastLayout.mediaHeight(from: toastMediaHeightRaw)
    }

    private var toastWidth: CGFloat {
        ToastLayout.toastWidth(from: toastMediaWidthRaw)
    }

    private var toastHeight: CGFloat {
        ToastLayout.toastHeight(from: toastMediaHeightRaw)
    }

    private var hasCustomMedia: Bool {
        !toastMediaPath.isEmpty && FileManager.default.fileExists(atPath: toastMediaPath)
    }

    var body: some View {
        HStack(spacing: 10) {
            mediaView

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(event.tintColor)
                        .frame(width: 8, height: 8)

                    Text(event.stateText)
                        .font(.headline)
                        .foregroundStyle(event.tintColor)
                        .lineLimit(1)
                }

                Text(event.deviceName)
                    .font(.body)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Text(event.displayAddress)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(width: ToastLayout.textWidth, alignment: .leading)

            Spacer(minLength: 0)
        }
        .padding(.leading, 8)
        .padding(.trailing, 10)
        .padding(.vertical, 8)
        .frame(width: toastWidth, height: toastHeight)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(event.tintColor.opacity(0.28), lineWidth: 1.2)
        )
        .shadow(color: event.tintColor.opacity(0.18), radius: 16, x: 0, y: 7)
    }

    /// 左侧媒体区域。
    ///
    /// 详细说明：
    /// 优先显示用户选择的图片/GIF。
    /// 如果用户没有选择素材，则显示默认动画图标。
    ///
    /// Args:
    /// - 无。
    ///
    /// Returns:
    /// - 返回媒体 View。
    ///
    /// Raises:
    /// - 不抛出异常。
    private var mediaView: some View {
        Group {
            if hasCustomMedia {
                AnimatedMediaView(filePath: toastMediaPath)
                    .frame(width: mediaWidth, height: mediaHeight)
                    .clipShape(RoundedRectangle(cornerRadius: min(mediaWidth, mediaHeight) * 0.18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: min(mediaWidth, mediaHeight) * 0.18, style: .continuous)
                            .strokeBorder(event.tintColor.opacity(0.35), lineWidth: 1.2)
                    )
            } else {
                DefaultToastAnimatedIconView(event: event)
                    .frame(width: mediaWidth, height: mediaHeight)
            }
        }
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 负责读取蓝牙设备并更新连接状态。
///
/// 详细说明：
/// macOS 上不同类型蓝牙设备的状态来源并不完全一致：
/// 1. 华为耳机、AirPods 这类音频设备，在系统蓝牙菜单中显示准确，但 `IOBluetoothDevice.isConnected()` 可能不准；
/// 2. Xbox 手柄虽然通过蓝牙连接，但更适合用 `GameController` 框架判断是否真正在线；
/// 3. `system_profiler SPBluetoothDataType` 可以读取系统蓝牙报告，通常更接近 macOS 蓝牙菜单。
///
/// 因此本类采用多源合并策略：
/// - system_profiler 负责读取系统蓝牙报告；
/// - IOBluetooth 负责读取已配对设备列表；
/// - GameController 负责读取游戏手柄；
/// - 合并时只要任意来源认为设备已连接，就认为它已连接。
///
/// Args:
/// - 无初始化参数。
///
/// Returns:
/// - 不直接返回值，而是通过 `@Published var devices` 把设备列表发布给 SwiftUI 界面。
///
/// Raises:
/// - 不主动抛出异常；读取失败时会尽量回退到其他数据源。
final class BluetoothMonitor: ObservableObject {
    @Published var devices: [BluetoothDeviceState] = []
    @Published var lastUpdateText: String = "尚未刷新"
    @Published var isRefreshing: Bool = false
    @Published var autoRefreshDescription: String = "自动刷新未启动"

    var onDeviceEvent: ((BluetoothDeviceEvent) -> Void)?

    private var timer: Timer?
    private var currentAutoRefreshInterval: TimeInterval?
    private var hasLoadedInitialSnapshot = false
    private var previousConnectionStates: [String: Bool] = [:]
    private var previousDeviceInfo: [String: BluetoothDeviceState] = [:]

    /// 初始化蓝牙监听对象。
    ///
    /// 详细说明：
    /// 初始化时启动 GameController 的无线手柄发现功能。
    /// 这样 Xbox Wireless Controller 连接后，`GCController.controllers()` 更容易及时获取到它。
    ///
    /// Args:
    /// - 无。
    ///
    /// Returns:
    /// - 无。
    ///
    /// Raises:
    /// - 不抛出异常。
    init() {
        GCController.startWirelessControllerDiscovery(completionHandler: nil)
    }

    /// 析构时停止相关监听。
    ///
    /// 详细说明：
    /// 当 BluetoothMonitor 被释放时，停止自动刷新定时器，并停止 GameController 的无线手柄发现。
    ///
    /// Args:
    /// - 无。
    ///
    /// Returns:
    /// - 无。
    ///
    /// Raises:
    /// - 不抛出异常。
    deinit {
        stopAutoRefresh()
        GCController.stopWirelessControllerDiscovery()
    }

    /// 根据用户设置应用自动刷新策略。
    ///
    /// 详细说明：
    /// 这个函数用于响应菜单栏界面里的“自动刷新开关”和“刷新间隔 ms”设置。
    /// 如果用户关闭自动刷新，就停止定时器。
    /// 如果用户打开自动刷新，则按照用户输入的毫秒数启动定时器。
    /// 为了避免 system_profiler 被过于频繁调用，这里把刷新间隔限制在 100ms 到 600000ms。
    ///
    /// Args:
    /// - isEnabled: 是否开启自动刷新。
    /// - intervalMs: 用户设置的刷新间隔，单位为毫秒。
    ///
    /// Returns:
    /// - 无。
    ///
    /// Raises:
    /// - 不抛出异常。
    func applyAutoRefreshSettings(isEnabled: Bool, intervalMs: Int) {
        let clampedIntervalMs = max(100, min(intervalMs, 600000))
        let interval = TimeInterval(clampedIntervalMs) / 100.0

        if !isEnabled {
            stopAutoRefresh()
            autoRefreshDescription = "自动刷新已关闭"
            return
        }

        if timer != nil, currentAutoRefreshInterval == interval {
            autoRefreshDescription = "自动刷新：\(clampedIntervalMs) ms"
            return
        }

        stopAutoRefresh()
        startAutoRefresh(interval: interval, fireImmediately: devices.isEmpty)
        autoRefreshDescription = "自动刷新：\(clampedIntervalMs) ms"
    }

    /// 启动自动刷新。
    ///
    /// 详细说明：
    /// 每隔指定时间自动刷新一次蓝牙设备状态。
    /// 如果 fireImmediately 为 true，会立即刷新一次；否则只重置计时器，不立即刷新，减少界面闪动。
    ///
    /// Args:
    /// - interval: 自动刷新间隔，单位为秒。
    /// - fireImmediately: 是否立即刷新一次。
    ///
    /// Returns:
    /// - 无。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func startAutoRefresh(interval: TimeInterval, fireImmediately: Bool) {
        if fireImmediately {
            refreshDevices()
        }

        let newTimer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.refreshDevices()
        }

        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
        currentAutoRefreshInterval = interval
    }

    /// 停止自动刷新。
    ///
    /// 详细说明：
    /// 该函数用于取消当前自动刷新定时器，并清空当前自动刷新间隔记录。
    ///
    /// Args:
    /// - 无。
    ///
    /// Returns:
    /// - 无。
    ///
    /// Raises:
    /// - 不抛出异常。
    func stopAutoRefresh() {
        timer?.invalidate()
        timer = nil
        currentAutoRefreshInterval = nil
    }

    /// 手动刷新蓝牙设备状态。
    ///
    /// 详细说明：
    /// 该函数会在后台线程中同时读取多个数据源：
    /// - system_profiler
    /// - IOBluetooth
    /// - GameController
    ///
    /// 然后把多个来源的结果合并、去重、排序，最后更新到 SwiftUI 界面。
    /// 同时会比较本次状态和上一次状态，如果发现连接/断开变化，就触发动画弹窗。
    ///
    /// Args:
    /// - 无。
    ///
    /// Returns:
    /// - 无。结果通过 `@Published var devices` 发布。
    ///
    /// Raises:
    /// - 不主动抛出异常。
    func refreshDevices() {
        guard !isRefreshing else {
            return
        }

        isRefreshing = true

        DispatchQueue.global(qos: .utility).async {
            let profilerDevices = self.readDevicesFromSystemProfiler()
            let ioBluetoothDevices = self.readDevicesFromIOBluetooth()
            let gameControllerDevices = self.readDevicesFromGameController()

            let outputDevices = self.mergeDeviceSources([
                profilerDevices,
                ioBluetoothDevices,
                gameControllerDevices
            ])

            let cleanDevices = outputDevices
                .filter { self.isUsefulDeviceName($0.name) }
                .sorted { first, second in
                    if first.isConnected != second.isConnected {
                        return first.isConnected && !second.isConnected
                    }

                    return first.name.localizedCaseInsensitiveCompare(second.name) == .orderedAscending
                }

            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm:ss"
            let updateText = "上次刷新：\(formatter.string(from: Date()))"

            DispatchQueue.main.async {
                self.detectStateChangesAndEmitEvents(cleanDevices)

                if self.devices != cleanDevices {
                    self.devices = cleanDevices
                }

                self.lastUpdateText = updateText
                self.isRefreshing = false
            }
        }
    }

    /// 检测设备连接状态变化并触发事件。
    ///
    /// 详细说明：
    /// 第一次刷新只建立基准状态，不弹窗。
    /// 从第二次刷新开始，如果某个设备从未连接变为已连接，或者从已连接变为未连接，
    /// 就创建 BluetoothDeviceEvent 并通过 onDeviceEvent 回调出去。
    ///
    /// Args:
    /// - currentDevices: 当前刷新得到的设备列表。
    ///
    /// Returns:
    /// - 无。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func detectStateChangesAndEmitEvents(_ currentDevices: [BluetoothDeviceState]) {
        var currentStates: [String: Bool] = [:]
        var currentInfo: [String: BluetoothDeviceState] = [:]

        for device in currentDevices {
            let key = stableEventKey(for: device)
            currentStates[key] = device.isConnected
            currentInfo[key] = device
        }

        if !hasLoadedInitialSnapshot {
            previousConnectionStates = currentStates
            previousDeviceInfo = currentInfo
            hasLoadedInitialSnapshot = true
            return
        }

        for device in currentDevices {
            let key = stableEventKey(for: device)
            let oldConnected = previousConnectionStates[key]
            let newConnected = device.isConnected

            guard let oldConnected else {
                continue
            }

            if oldConnected != newConnected {
                let event = BluetoothDeviceEvent(
                    deviceName: device.name,
                    displayAddress: device.displayAddress,
                    isConnected: newConnected,
                    timestamp: Date()
                )

                onDeviceEvent?(event)
            }
        }

        for (key, oldConnected) in previousConnectionStates {
            if oldConnected && currentStates[key] == nil {
                let oldDevice = previousDeviceInfo[key]

                let event = BluetoothDeviceEvent(
                    deviceName: oldDevice?.name ?? "未知蓝牙设备",
                    displayAddress: oldDevice?.displayAddress ?? key,
                    isConnected: false,
                    timestamp: Date()
                )

                onDeviceEvent?(event)
            }
        }

        previousConnectionStates = currentStates
        previousDeviceInfo = currentInfo
    }

    /// 生成用于事件检测的稳定 key。
    ///
    /// 详细说明：
    /// 优先使用真实蓝牙地址。
    /// 如果没有真实地址，则使用归一化设备名。
    ///
    /// Args:
    /// - device: 蓝牙设备状态。
    ///
    /// Returns:
    /// - 返回稳定 key。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func stableEventKey(for device: BluetoothDeviceState) -> String {
        if looksLikeRealBluetoothAddress(device.address) {
            return device.address.lowercased()
        }

        return normalizedDeviceName(device.name)
    }

    /// 从 macOS 系统蓝牙报告中读取设备状态。
    ///
    /// 详细说明：
    /// 该函数调用 `/usr/sbin/system_profiler -json SPBluetoothDataType`。
    /// 相比直接使用 `IOBluetoothDevice.isConnected()`，这个结果通常更接近 macOS 蓝牙菜单显示。
    /// 对华为耳机、AirPods 等音频设备，此方法通常更可靠。
    ///
    /// Args:
    /// - 无。
    ///
    /// Returns:
    /// - 返回解析出的蓝牙设备状态数组。
    ///
    /// Raises:
    /// - 不主动抛出异常；命令执行失败或 JSON 解析失败时返回空数组。
    private func readDevicesFromSystemProfiler() -> [BluetoothDeviceState] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        process.arguments = ["-json", "SPBluetoothDataType"]

        let outputPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return []
        }

        guard process.terminationStatus == 0 else {
            return []
        }

        let data = outputPipe.fileHandleForReading.readDataToEndOfFile()

        guard !data.isEmpty else {
            return []
        }

        do {
            let json = try JSONSerialization.jsonObject(with: data, options: [])
            var devicesByID: [String: BluetoothDeviceState] = [:]
            visitJSON(json, parentKey: nil, devicesByID: &devicesByID)
            return Array(devicesByID.values)
        } catch {
            return []
        }
    }

    /// 递归遍历 system_profiler 返回的 JSON。
    ///
    /// 详细说明：
    /// 不同 macOS 版本的 `SPBluetoothDataType` JSON 层级可能略有差异。
    /// 因此这里不强依赖某一个固定路径，而是递归搜索可能的设备字段。
    ///
    /// Args:
    /// - object: 当前正在遍历的 JSON 节点。
    /// - parentKey: 当前节点在父级字典中的 key，用于辅助推断设备名。
    /// - devicesByID: 用地址或名称去重后的设备表。
    ///
    /// Returns:
    /// - 无。解析结果会写入 `devicesByID`。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func visitJSON(
        _ object: Any,
        parentKey: String?,
        devicesByID: inout [String: BluetoothDeviceState]
    ) {
        if let dict = object as? [String: Any] {
            captureDeviceIfPossible(dict, parentKey: parentKey, devicesByID: &devicesByID)

            for (key, value) in dict {
                visitJSON(value, parentKey: key, devicesByID: &devicesByID)
            }
        } else if let array = object as? [Any] {
            for item in array {
                visitJSON(item, parentKey: parentKey, devicesByID: &devicesByID)
            }
        }
    }

    /// 如果当前 JSON 字典看起来像蓝牙设备，就把它转成 BluetoothDeviceState。
    ///
    /// 详细说明：
    /// 蓝牙设备通常会带有名称、地址、连接状态等字段。
    /// 但字段名在不同系统版本里可能不同，所以这里使用多个候选 key。
    ///
    /// Args:
    /// - dict: 当前 JSON 字典。
    /// - parentKey: 当前字典对应的父级 key。
    /// - devicesByID: 用于保存设备状态的字典。
    ///
    /// Returns:
    /// - 无。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func captureDeviceIfPossible(
        _ dict: [String: Any],
        parentKey: String?,
        devicesByID: inout [String: BluetoothDeviceState]
    ) {
        let address = stringValue(
            for: [
                "device_address",
                "address",
                "Address",
                "device_addr"
            ],
            in: dict
        )

        let connectedRaw = stringValue(
            for: [
                "device_connected",
                "connected",
                "Connected",
                "is_connected",
                "device_isconnected"
            ],
            in: dict
        )

        let nameFromField = stringValue(
            for: [
                "_name",
                "device_title",
                "device_name",
                "name",
                "Name"
            ],
            in: dict
        )

        let nameFromParent = guessDeviceNameFromParent(parentKey, dict: dict)
        let name = nameFromField ?? nameFromParent

        guard let finalName = name else {
            return
        }

        let looksLikeDevice =
            address != nil ||
            connectedRaw != nil ||
            dict.keys.contains("device_paired") ||
            dict.keys.contains("device_majorType") ||
            dict.keys.contains("device_minorType")

        guard looksLikeDevice else {
            return
        }

        let finalAddress = address ?? finalName
        let connected = isBluetoothYesValue(connectedRaw)

        let newState = BluetoothDeviceState(
            id: finalAddress,
            name: finalName,
            address: finalAddress,
            isConnected: connected
        )

        if let oldState = devicesByID[finalAddress] {
            let mergedState = BluetoothDeviceState(
                id: finalAddress,
                name: chooseBetterDeviceName(oldState.name, newState.name),
                address: finalAddress,
                isConnected: oldState.isConnected || newState.isConnected
            )

            devicesByID[finalAddress] = mergedState
        } else {
            devicesByID[finalAddress] = newState
        }
    }

    /// 通过 IOBluetooth 读取已配对设备。
    ///
    /// 详细说明：
    /// 该方法可以读取 macOS 中已配对的蓝牙设备。
    /// 但是对部分耳机、手柄等设备，`isConnected()` 可能和系统蓝牙菜单显示不一致。
    /// 因此这里只把它作为多源合并中的一个来源。
    ///
    /// Args:
    /// - 无。
    ///
    /// Returns:
    /// - 返回 IOBluetooth 读取到的设备数组。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func readDevicesFromIOBluetooth() -> [BluetoothDeviceState] {
        guard let pairedDevices = IOBluetoothDevice.pairedDevices() else {
            return []
        }

        var currentDevices: [BluetoothDeviceState] = []

        for item in pairedDevices {
            guard let device = item as? IOBluetoothDevice else {
                continue
            }

            guard let rawName = device.name ?? device.addressString else {
                continue
            }

            let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)

            guard !name.isEmpty else {
                continue
            }

            let address = device.addressString ?? name
            let connected = device.isConnected()

            guard isUsefulDeviceName(name) else {
                continue
            }

            let state = BluetoothDeviceState(
                id: address,
                name: name,
                address: address,
                isConnected: connected
            )

            currentDevices.append(state)
        }

        return currentDevices
    }

    /// 从 GameController 框架读取当前已连接的游戏手柄。
    ///
    /// 详细说明：
    /// Xbox Wireless Controller 在 macOS 里虽然可以作为蓝牙设备显示，
    /// 但它的真实可用连接状态更适合通过 `GCController.controllers()` 获取。
    /// 只要能从这里读到控制器，就认为该手柄当前已连接。
    ///
    /// Args:
    /// - 无。
    ///
    /// Returns:
    /// - 返回当前 GameController 框架识别到的已连接手柄列表。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func readDevicesFromGameController() -> [BluetoothDeviceState] {
        let controllers = GCController.controllers()
        var result: [BluetoothDeviceState] = []

        for controller in controllers {
            let vendorName = controller.vendorName?
                .trimmingCharacters(in: .whitespacesAndNewlines)

            let productCategory = controller.productCategory
                .trimmingCharacters(in: .whitespacesAndNewlines)

            let name: String

            if let vendorName, !vendorName.isEmpty {
                name = vendorName
            } else if !productCategory.isEmpty {
                name = productCategory
            } else {
                name = "Game Controller"
            }

            let id = "gamecontroller:\(normalizedDeviceName(name))"

            let state = BluetoothDeviceState(
                id: id,
                name: name,
                address: id,
                isConnected: true
            )

            result.append(state)
        }

        return result
    }

    /// 合并多个蓝牙设备来源。
    ///
    /// 详细说明：
    /// 不同 API 对同一个设备的判断可能不一致：
    /// - system_profiler 可能能正确识别耳机连接；
    /// - IOBluetooth 可能能列出传统蓝牙设备；
    /// - GameController 能识别 Xbox 手柄。
    ///
    /// 这里采用“只要任意来源认为已连接，就认为已连接”的合并策略。
    ///
    /// Args:
    /// - sources: 多个设备数组，每个数组来自一个数据源。
    ///
    /// Returns:
    /// - 返回合并、去重后的设备数组。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func mergeDeviceSources(_ sources: [[BluetoothDeviceState]]) -> [BluetoothDeviceState] {
        var mergedDevices: [BluetoothDeviceState] = []

        for source in sources {
            for device in source {
                guard isUsefulDeviceName(device.name) else {
                    continue
                }

                let newNameKey = normalizedDeviceName(device.name)

                if let existingIndex = mergedDevices.firstIndex(where: { existing in
                    let existingNameKey = normalizedDeviceName(existing.name)

                    return existing.address == device.address ||
                        existingNameKey == newNameKey ||
                        namesLookLikeSameDevice(existing.name, device.name)
                }) {
                    let old = mergedDevices[existingIndex]

                    let mergedName = chooseBetterDeviceName(old.name, device.name)
                    let mergedAddress = chooseBetterAddress(old.address, device.address)
                    let mergedConnected = old.isConnected || device.isConnected

                    mergedDevices[existingIndex] = BluetoothDeviceState(
                        id: mergedAddress,
                        name: mergedName,
                        address: mergedAddress,
                        isConnected: mergedConnected
                    )
                } else {
                    mergedDevices.append(device)
                }
            }
        }

        return mergedDevices
    }

    /// 从字典里读取字符串值。
    ///
    /// 详细说明：
    /// JSON 里有些字段可能是 String，也可能是 NSNumber。
    /// 为了兼容不同情况，这里统一转成 String。
    ///
    /// Args:
    /// - keys: 候选 key 列表。
    /// - dict: 目标字典。
    ///
    /// Returns:
    /// - 如果找到对应字段，返回字符串；否则返回 nil。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func stringValue(for keys: [String], in dict: [String: Any]) -> String? {
        for key in keys {
            guard let value = dict[key] else {
                continue
            }

            if let stringValue = value as? String {
                let trimmed = stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    return trimmed
                }
            } else {
                let stringValue = String(describing: value)
                    .trimmingCharacters(in: .whitespacesAndNewlines)

                if !stringValue.isEmpty {
                    return stringValue
                }
            }
        }

        return nil
    }

    /// 根据父级 key 猜测设备名。
    ///
    /// 详细说明：
    /// 某些 system_profiler JSON 结构可能把设备名作为字典 key，
    /// 而不是作为 `_name` 或 `device_title` 字段。
    /// 这个函数用于处理这种情况。
    ///
    /// Args:
    /// - parentKey: 父级字典 key。
    /// - dict: 当前字典。
    ///
    /// Returns:
    /// - 如果 parentKey 像设备名，返回它；否则返回 nil。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func guessDeviceNameFromParent(
        _ parentKey: String?,
        dict: [String: Any]
    ) -> String? {
        guard let parentKey else {
            return nil
        }

        let lower = parentKey.lowercased()

        let badKeywords = [
            "spbluetoothdatatype",
            "controller",
            "properties",
            "services",
            "devices",
            "title",
            "list"
        ]

        for keyword in badKeywords {
            if lower.contains(keyword) {
                return nil
            }
        }

        let hasDeviceLikeField =
            dict.keys.contains("device_address") ||
            dict.keys.contains("device_connected") ||
            dict.keys.contains("device_paired") ||
            dict.keys.contains("device_majorType") ||
            dict.keys.contains("device_minorType")

        return hasDeviceLikeField ? parentKey : nil
    }

    /// 判断蓝牙状态字段是否表示“是”。
    ///
    /// 详细说明：
    /// system_profiler 的 JSON 里可能出现 `attrib_Yes`、`Yes`、`true` 等形式。
    /// 这个函数把这些形式统一转换成 Bool。
    ///
    /// Args:
    /// - rawValue: 原始状态字符串。
    ///
    /// Returns:
    /// - 表示连接/启用时返回 true，否则返回 false。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func isBluetoothYesValue(_ rawValue: String?) -> Bool {
        guard let rawValue else {
            return false
        }

        let lower = rawValue.lowercased()

        return lower.contains("attrib_yes") ||
            lower == "yes" ||
            lower == "true" ||
            lower == "1" ||
            lower.contains("已连接") ||
            lower.contains("是")
    }

    /// 过滤掉明显不是用户蓝牙设备的名称。
    ///
    /// 详细说明：
    /// 某些系统字段可能被递归解析过程误识别为设备。
    /// 这里过滤掉空名称、系统标题、无名称设备等。
    ///
    /// Args:
    /// - name: 待检查的设备名。
    ///
    /// Returns:
    /// - 如果像真实设备名，返回 true；否则返回 false。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func isUsefulDeviceName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.isEmpty {
            return false
        }

        let lower = trimmed.lowercased()

        let badNames = [
            "unknown device",
            "no name",
            "no name or address",
            "bluetooth",
            "devices",
            "controller properties",
            "services",
            "file browsing",
            "object push",
            "internet sharing",
            "apple internal keyboard",
            "apple internal trackpad"
        ]

        for badName in badNames {
            if lower.contains(badName) {
                return false
            }
        }

        return true
    }

    /// 归一化设备名，便于判断两个来源是否指向同一个设备。
    ///
    /// 详细说明：
    /// 不同 API 返回的设备名可能大小写、空格、符号略有不同。
    /// 例如 `Xbox Wireless Controller` 和 `xbox wireless controller` 应该视作同一个设备。
    ///
    /// Args:
    /// - name: 原始设备名。
    ///
    /// Returns:
    /// - 返回归一化后的设备名。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func normalizedDeviceName(_ name: String) -> String {
        return name
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: "（", with: "")
            .replacingOccurrences(of: "）", with: "")
            .replacingOccurrences(of: "(", with: "")
            .replacingOccurrences(of: ")", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 判断两个设备名是否大概率是同一个设备。
    ///
    /// 详细说明：
    /// 用于处理不同数据源返回的设备名不完全一致的情况。
    ///
    /// Args:
    /// - first: 第一个设备名。
    /// - second: 第二个设备名。
    ///
    /// Returns:
    /// - 如果两个名字很可能是同一个设备，返回 true；否则返回 false。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func namesLookLikeSameDevice(_ first: String, _ second: String) -> Bool {
        let a = normalizedDeviceName(first)
        let b = normalizedDeviceName(second)

        if a == b {
            return true
        }

        if a.contains(b) || b.contains(a) {
            return true
        }

        let bothXbox = a.contains("xbox") && b.contains("xbox")
        let bothController = a.contains("controller") && b.contains("controller")

        if bothXbox && bothController {
            return true
        }

        let bothHuawei = a.contains("huawei") && b.contains("huawei")

        if bothHuawei {
            return true
        }

        return false
    }

    /// 选择更适合显示的设备名。
    ///
    /// 详细说明：
    /// 优先选择更具体、更长的名称。
    ///
    /// Args:
    /// - first: 第一个设备名。
    /// - second: 第二个设备名。
    ///
    /// Returns:
    /// - 返回更适合作为 UI 显示的设备名。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func chooseBetterDeviceName(_ first: String, _ second: String) -> String {
        let firstTrimmed = first.trimmingCharacters(in: .whitespacesAndNewlines)
        let secondTrimmed = second.trimmingCharacters(in: .whitespacesAndNewlines)

        if secondTrimmed.count > firstTrimmed.count {
            return secondTrimmed
        }

        return firstTrimmed
    }

    /// 选择更适合保存的设备地址。
    ///
    /// 详细说明：
    /// 优先保留真实蓝牙地址，例如 `70-40-ff-2b-e7-68`。
    /// 如果某个来源只提供了 `gamecontroller:xxx` 这种虚拟地址，
    /// 则优先保留真实蓝牙地址。
    ///
    /// Args:
    /// - first: 第一个地址。
    /// - second: 第二个地址。
    ///
    /// Returns:
    /// - 返回更适合作为设备 ID 的地址。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func chooseBetterAddress(_ first: String, _ second: String) -> String {
        if looksLikeRealBluetoothAddress(first) {
            return first
        }

        if looksLikeRealBluetoothAddress(second) {
            return second
        }

        if isVirtualAddress(first) && !isVirtualAddress(second) {
            return second
        }

        if isVirtualAddress(second) && !isVirtualAddress(first) {
            return first
        }

        return first.count >= second.count ? first : second
    }

    /// 判断字符串是否像真实蓝牙地址。
    ///
    /// 详细说明：
    /// 真实蓝牙地址一般类似 `70-40-ff-2b-e7-68`。
    ///
    /// Args:
    /// - value: 待判断字符串。
    ///
    /// Returns:
    /// - 如果像真实蓝牙地址，返回 true；否则返回 false。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func looksLikeRealBluetoothAddress(_ value: String) -> Bool {
        let lower = value.lowercased()

        if isVirtualAddress(lower) {
            return false
        }

        let parts = lower.split(separator: "-")

        if parts.count != 6 {
            return false
        }

        return parts.allSatisfy { part in
            part.count == 2 && part.allSatisfy { character in
                character.isHexDigit
            }
        }
    }

    /// 判断地址是否是程序生成的虚拟地址。
    ///
    /// 详细说明：
    /// GameController 有时没有真实蓝牙地址，
    /// 所以这里会生成 `gamecontroller:xxx` 作为虚拟地址。
    ///
    /// Args:
    /// - value: 待判断字符串。
    ///
    /// Returns:
    /// - 如果是虚拟地址，返回 true；否则返回 false。
    ///
    /// Raises:
    /// - 不抛出异常。
    private func isVirtualAddress(_ value: String) -> Bool {
        let lower = value.lowercased()

        return lower.hasPrefix("gamecontroller:")
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 菜单栏弹窗主界面。
///
/// 详细说明：
/// 这个 View 负责显示标题、刷新状态、用户设置、设备列表和底部按钮。
/// 用户可以在这里开启/关闭自动刷新，设置刷新间隔，并选择自定义图片/GIF。
///
/// Args:
/// - monitor: 蓝牙设备监听对象。
///
/// Returns:
/// - 返回 SwiftUI View。
///
/// Raises:
/// - 不抛出异常。
struct BluetoothMenuContentView: View {
    @ObservedObject var monitor: BluetoothMonitor

    @AppStorage("autoRefreshEnabled") private var autoRefreshEnabled: Bool = true
    @AppStorage("refreshIntervalMs") private var refreshIntervalMs: Int = 10000
    @AppStorage("toastMediaPath") private var toastMediaPath: String = ""
    @AppStorage("toastMediaWidth") private var toastMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastMediaHeight") private var toastMediaHeightRaw: Double = ToastLayout.defaultMediaHeight

    private var clampedRefreshIntervalMs: Int {
        max(100, min(refreshIntervalMs, 600000))
    }

    private var hasToastMedia: Bool {
        !toastMediaPath.isEmpty && FileManager.default.fileExists(atPath: toastMediaPath)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            headerView

            compactStatusView

            settingsView

            Divider()

            deviceListView

            Divider()

            footerView
        }
        .padding(12)
        .frame(width: 420, height: 550)
        .background(.regularMaterial)
        .onAppear {
            normalizeRefreshIntervalIfNeeded()
            normalizeToastMediaSizeIfNeeded()

            monitor.applyAutoRefreshSettings(
                isEnabled: autoRefreshEnabled,
                intervalMs: clampedRefreshIntervalMs
            )
        }
        .onChange(of: autoRefreshEnabled) { newValue in
            monitor.applyAutoRefreshSettings(
                isEnabled: newValue,
                intervalMs: clampedRefreshIntervalMs
            )
        }
        .onChange(of: refreshIntervalMs) { _ in
            normalizeRefreshIntervalIfNeeded()
            monitor.applyAutoRefreshSettings(
                isEnabled: autoRefreshEnabled,
                intervalMs: clampedRefreshIntervalMs
            )
        }
        .onChange(of: toastMediaWidthRaw) { _ in
            normalizeToastMediaSizeIfNeeded()
        }
        .onChange(of: toastMediaHeightRaw) { _ in
            normalizeToastMediaSizeIfNeeded()
        }
    }

    /// 顶部标题区域。
    private var headerView: some View {
        HStack(spacing: 8) {
            Image(systemName: "dot.radiowaves.left.and.right")
                .font(.title3)

            VStack(alignment: .leading, spacing: 1) {
                Text("蓝牙弹窗助手")
                    .font(.headline)

                Text("Bluetooth Popup")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if monitor.isRefreshing {
                Text("更新中")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// 紧凑状态区域。
    private var compactStatusView: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(monitor.lastUpdateText)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(monitor.autoRefreshDescription)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// 用户设置区域。
    private var settingsView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Toggle("自动刷新", isOn: $autoRefreshEnabled)

                Spacer()

                TextField("10000", value: $refreshIntervalMs, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 86)

                Text("ms")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Stepper("", value: $refreshIntervalMs, in: 100...600000, step: 100)
                    .labelsHidden()
            }

            HStack(spacing: 8) {
                Text("弹窗素材")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if hasToastMedia {
                    ToastMediaPreviewView(filePath: toastMediaPath)
                        .frame(width: 30, height: 30)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                } else {
                    Image(systemName: "sparkles")
                        .frame(width: 30, height: 30)
                        .foregroundStyle(.secondary)
                }

                Button(hasToastMedia ? "更换图片/GIF" : "选择图片/GIF") {
                    selectToastMedia()
                }

                if hasToastMedia {
                    Button("清除") {
                        clearToastMedia()
                    }
                }

                Spacer()
            }

            HStack(spacing: 8) {
                Text("素材宽度")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Slider(
                    value: $toastMediaWidthRaw,
                    in: ToastLayout.minMediaWidth...ToastLayout.maxMediaWidth,
                    step: 2
                )

                Text("\(Int(ToastLayout.mediaWidth(from: toastMediaWidthRaw))) px")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 54, alignment: .trailing)
            }

            HStack(spacing: 8) {
                Text("素材高度")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Slider(
                    value: $toastMediaHeightRaw,
                    in: ToastLayout.minMediaHeight...ToastLayout.maxMediaHeight,
                    step: 2
                )

                Text("\(Int(ToastLayout.mediaHeight(from: toastMediaHeightRaw))) px")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 54, alignment: .trailing)
            }

            Text("图片/GIF 会完整显示、不裁切；宽高都可以按素材比例手动调整。")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.thinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(.quaternary, lineWidth: 1)
        )
    }

    /// 设备列表区域。
    private var deviceListView: some View {
        Group {
            if monitor.devices.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "antenna.radiowaves.left.and.right.slash")
                        .font(.title)
                        .foregroundStyle(.secondary)

                    Text("暂无蓝牙设备")
                        .font(.body)
                        .foregroundStyle(.secondary)

                    Text("请确认设备已配对，并点击刷新设备。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(monitor.devices) { device in
                            BluetoothDeviceRowView(device: device)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .transaction { transaction in
                    transaction.animation = nil
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// 底部按钮区域。
    private var footerView: some View {
        HStack(spacing: 10) {
            Button {
                monitor.refreshDevices()
            } label: {
                Label("刷新设备", systemImage: "arrow.clockwise")
            }
            .keyboardShortcut("r")
            .disabled(monitor.isRefreshing)

            Spacer()

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Label("退出", systemImage: "power")
            }
        }
    }

    /// 选择自定义弹窗图片或 GIF。
    private func selectToastMedia() {
        let panel = NSOpenPanel()
        panel.title = "选择弹窗图片或 GIF"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image]

        let response = panel.runModal()

        guard response == .OK, let sourceURL = panel.url else {
            return
        }

        do {
            let fileManager = FileManager.default
            let appSupportURL = try appSupportDirectoryURL()
            let fileExtension = sourceURL.pathExtension.isEmpty ? "image" : sourceURL.pathExtension
            let destinationURL = appSupportURL.appendingPathComponent("toast_media.\(fileExtension)")

            if fileManager.fileExists(atPath: destinationURL.path) {
                try fileManager.removeItem(at: destinationURL)
            }

            try fileManager.copyItem(at: sourceURL, to: destinationURL)

            toastMediaPath = destinationURL.path
        } catch {
            print("选择弹窗素材失败：\(error)")
        }
    }

    /// 清除自定义弹窗图片或 GIF。
    private func clearToastMedia() {
        if !toastMediaPath.isEmpty {
            try? FileManager.default.removeItem(atPath: toastMediaPath)
        }

        toastMediaPath = ""
    }

    /// 获取 App 的 Application Support 目录。
    private func appSupportDirectoryURL() throws -> URL {
        let fileManager = FileManager.default

        let baseURL = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )

        let appURL = baseURL.appendingPathComponent("BluetoothPopup", isDirectory: true)

        if !fileManager.fileExists(atPath: appURL.path) {
            try fileManager.createDirectory(at: appURL, withIntermediateDirectories: true)
        }

        return appURL
    }

    /// 修正用户输入的刷新间隔。
    private func normalizeRefreshIntervalIfNeeded() {
        let normalizedValue = max(100, min(refreshIntervalMs, 600000))

        if refreshIntervalMs != normalizedValue {
            refreshIntervalMs = normalizedValue
        }
    }

    /// 修正用户输入的素材宽高。
    private func normalizeToastMediaSizeIfNeeded() {
        let normalizedWidth = Double(ToastLayout.mediaWidth(from: toastMediaWidthRaw))
        let normalizedHeight = Double(ToastLayout.mediaHeight(from: toastMediaHeightRaw))

        if toastMediaWidthRaw != normalizedWidth {
            toastMediaWidthRaw = normalizedWidth
        }

        if toastMediaHeightRaw != normalizedHeight {
            toastMediaHeightRaw = normalizedHeight
        }
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 菜单内素材预览。
///
/// 详细说明：
/// 用于在设置区域预览用户选择的图片或 GIF。
///
/// Args:
/// - filePath: 图片或 GIF 文件路径。
///
/// Returns:
/// - 返回预览 View。
///
/// Raises:
/// - 不抛出异常。
struct ToastMediaPreviewView: View {
    let filePath: String

    var body: some View {
        AnimatedMediaView(filePath: filePath)
            .background(.thinMaterial)
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 单个蓝牙设备行。
///
/// 详细说明：
/// 该 View 负责显示一个设备的名称、地址和连接状态。
/// 使用紧凑卡片式布局，减少列表留白。
///
/// Args:
/// - device: 要显示的蓝牙设备状态。
///
/// Returns:
/// - 返回单个设备行 View。
///
/// Raises:
/// - 不抛出异常。
struct BluetoothDeviceRowView: View {
    let device: BluetoothDeviceState

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            statusDot

            VStack(alignment: .leading, spacing: 3) {
                Text(device.name)
                    .font(.body)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Text(device.displayAddress)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 8)

            statusBadge
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.thinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(.quaternary, lineWidth: 1)
        )
    }

    /// 左侧状态点。
    private var statusDot: some View {
        Circle()
            .frame(width: 9, height: 9)
            .foregroundStyle(device.isConnected ? .green : .gray)
    }

    /// 右侧状态标签。
    private var statusBadge: some View {
        Text(device.isConnected ? "已连接" : "未连接")
            .font(.caption)
            .fontWeight(.medium)
            .foregroundStyle(device.isConnected ? .green : .secondary)
            .padding(.vertical, 3)
            .padding(.horizontal, 7)
            .background(
                Capsule()
                    .fill(device.isConnected ? Color.green.opacity(0.12) : Color.gray.opacity(0.12))
            )
    }
}
// =========== newADD end ========


@main
struct BluetoothPopupApp: App {
    // ======== newADD start======
    // 创建蓝牙监听对象。
    // @StateObject 表示这个对象由当前 App 持有，界面刷新时不会被反复重新创建。
    @StateObject private var monitor = BluetoothMonitor()
    // =========== newADD end ========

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
