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
//  7. 刷新间隔最低 100ms，Stepper 每次加减 100ms。
//  8. 菜单中可分别选择“连接弹窗素材”和“断开弹窗素材”。
//  9. 连接素材和断开素材可分别调节宽度、高度和缩放因子。
//  10. 宽度、高度、缩放支持滑块调节，也支持数字输入。
//  11. 宽高表示素材画布大小；缩放因子表示素材在画布内部的显示倍率。
//  12. 缩放因子小于 1 时，素材缩小，周围保留透明区域。
//  13. 缩放因子大于 1 时，素材放大，超出画布部分会被裁切。
//  14. 检测到设备连接时，弹窗用绿色标识并显示连接素材；检测到设备断开时，弹窗用红色标识并显示断开素材。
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
struct BluetoothDeviceState: Identifiable, Equatable {
    let id: String
    let name: String
    let address: String
    let isConnected: Bool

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
struct BluetoothDeviceEvent: Identifiable, Equatable {
    let id = UUID()
    let deviceName: String
    let displayAddress: String
    let isConnected: Bool
    let timestamp: Date

    var symbolName: String {
        isConnected ? "checkmark.circle.fill" : "xmark.circle.fill"
    }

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
final class FloatingToastModel: ObservableObject {
    @Published var event: BluetoothDeviceEvent
    @Published var isVisible: Bool = false

    init(event: BluetoothDeviceEvent) {
        self.event = event
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 统一管理弹窗素材尺寸、缩放因子与弹窗尺寸。
struct ToastLayout {
    static let defaultMediaWidth: Double = 132
    static let defaultMediaHeight: Double = 104
    static let defaultMediaScale: Double = 1.0

    static let minMediaWidth: Double = 56
    static let maxMediaWidth: Double = 220

    static let minMediaHeight: Double = 56
    static let maxMediaHeight: Double = 180

    static let minMediaScale: Double = 0.2
    static let maxMediaScale: Double = 2.5

    static let textWidth: CGFloat = 188

    static func mediaWidth(from rawValue: Double) -> CGFloat {
        let value = rawValue == 0 ? defaultMediaWidth : rawValue
        return CGFloat(max(minMediaWidth, min(value, maxMediaWidth)))
    }

    static func mediaHeight(from rawValue: Double) -> CGFloat {
        let value = rawValue == 0 ? defaultMediaHeight : rawValue
        return CGFloat(max(minMediaHeight, min(value, maxMediaHeight)))
    }

    static func mediaScale(from rawValue: Double) -> CGFloat {
        let value = rawValue == 0 ? defaultMediaScale : rawValue
        return CGFloat(max(minMediaScale, min(value, maxMediaScale)))
    }

    static func toastWidth(from rawMediaWidth: Double) -> CGFloat {
        let mediaWidth = mediaWidth(from: rawMediaWidth)
        return min(460, max(292, 8 + mediaWidth + 10 + textWidth + 10))
    }

    static func toastHeight(from rawMediaHeight: Double) -> CGFloat {
        let mediaHeight = mediaHeight(from: rawMediaHeight)
        return max(82, mediaHeight + 16)
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 管理右上角浮动动画弹窗。
final class FloatingToastWindowManager {
    static let shared = FloatingToastWindowManager()

    private var panel: NSPanel?
    private var model: FloatingToastModel?
    private var hideWorkItem: DispatchWorkItem?

    private init() {}

    private func storedDouble(
        forKey key: String,
        fallbackKey: String? = nil,
        defaultValue: Double
    ) -> Double {
        let defaults = UserDefaults.standard

        if let number = defaults.object(forKey: key) as? NSNumber {
            return number.doubleValue
        }

        if let fallbackKey,
           let number = defaults.object(forKey: fallbackKey) as? NSNumber {
            return number.doubleValue
        }

        return defaultValue
    }

    private func mediaWidthRaw(for event: BluetoothDeviceEvent) -> Double {
        if event.isConnected {
            return storedDouble(
                forKey: "toastConnectMediaWidth",
                fallbackKey: "toastMediaWidth",
                defaultValue: ToastLayout.defaultMediaWidth
            )
        } else {
            return storedDouble(
                forKey: "toastDisconnectMediaWidth",
                fallbackKey: "toastMediaWidth",
                defaultValue: ToastLayout.defaultMediaWidth
            )
        }
    }

    private func mediaHeightRaw(for event: BluetoothDeviceEvent) -> Double {
        if event.isConnected {
            return storedDouble(
                forKey: "toastConnectMediaHeight",
                fallbackKey: "toastMediaHeight",
                defaultValue: ToastLayout.defaultMediaHeight
            )
        } else {
            return storedDouble(
                forKey: "toastDisconnectMediaHeight",
                fallbackKey: "toastMediaHeight",
                defaultValue: ToastLayout.defaultMediaHeight
            )
        }
    }

    private func toastWidth(for event: BluetoothDeviceEvent) -> CGFloat {
        ToastLayout.toastWidth(from: mediaWidthRaw(for: event))
    }

    private func toastHeight(for event: BluetoothDeviceEvent) -> CGFloat {
        ToastLayout.toastHeight(from: mediaHeightRaw(for: event))
    }

    func show(event: BluetoothDeviceEvent) {
        DispatchQueue.main.async {
            self.hideWorkItem?.cancel()

            let width = self.toastWidth(for: event)
            let height = self.toastHeight(for: event)

            if let model = self.model, let panel = self.panel {
                model.event = event

                panel.setContentSize(
                    NSSize(width: width, height: height)
                )

                self.position(panel: panel, event: event)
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
                    width: width,
                    height: height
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

            self.position(panel: panel, event: event)
            panel.orderFrontRegardless()

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
                withAnimation(.spring(response: 0.30, dampingFraction: 0.88, blendDuration: 0.08)) {
                    model.isVisible = true
                }
            }

            self.scheduleHide(for: model)
        }
    }

    private func position(panel: NSPanel, event: BluetoothDeviceEvent) {
        guard let screen = NSScreen.main else {
            return
        }

        let margin: CGFloat = 14
        let frame = screen.visibleFrame
        let width = toastWidth(for: event)
        let height = toastHeight(for: event)

        let x = frame.maxX - width - margin
        let y = frame.maxY - height - margin

        panel.setFrame(
            NSRect(x: x, y: y, width: width, height: height),
            display: true
        )
    }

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
/// 在固定素材画布中显示图片/GIF，并应用缩放因子。
struct ScaledMediaCanvasView: View {
    let filePath: String
    let hasMedia: Bool
    let tint: Color
    let widthRaw: Double
    let heightRaw: Double
    let scaleRaw: Double
    let placeholderSystemImage: String

    private var canvasWidth: CGFloat {
        ToastLayout.mediaWidth(from: widthRaw)
    }

    private var canvasHeight: CGFloat {
        ToastLayout.mediaHeight(from: heightRaw)
    }

    private var scale: CGFloat {
        ToastLayout.mediaScale(from: scaleRaw)
    }

    private var cornerRadius: CGFloat {
        min(canvasWidth, canvasHeight) * 0.18
    }

    var body: some View {
        ZStack {
            Color.clear

            if hasMedia {
                AnimatedMediaView(filePath: filePath)
                    .frame(width: canvasWidth, height: canvasHeight)
                    .scaleEffect(scale, anchor: .center)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: max(10, cornerRadius), style: .continuous)
                        .fill(tint.opacity(0.10))

                    Image(systemName: placeholderSystemImage)
                        .font(.system(size: max(16, min(canvasWidth, canvasHeight) * 0.32), weight: .medium))
                        .foregroundStyle(tint.opacity(0.75))
                }
                .frame(width: canvasWidth, height: canvasHeight)
                .scaleEffect(scale, anchor: .center)
            }
        }
        .frame(width: canvasWidth, height: canvasHeight)
        .clipShape(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(tint.opacity(0.35), lineWidth: 1.2)
        )
        .contentShape(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        )
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 默认动画图标。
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
struct FloatingToastView: View {
    @ObservedObject var model: FloatingToastModel

    @AppStorage("toastConnectMediaWidth") private var toastConnectMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastConnectMediaHeight") private var toastConnectMediaHeightRaw: Double = ToastLayout.defaultMediaHeight
    @AppStorage("toastDisconnectMediaWidth") private var toastDisconnectMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastDisconnectMediaHeight") private var toastDisconnectMediaHeightRaw: Double = ToastLayout.defaultMediaHeight

    private var currentMediaWidthRaw: Double {
        model.event.isConnected ? toastConnectMediaWidthRaw : toastDisconnectMediaWidthRaw
    }

    private var currentMediaHeightRaw: Double {
        model.event.isConnected ? toastConnectMediaHeightRaw : toastDisconnectMediaHeightRaw
    }

    private var toastWidth: CGFloat {
        ToastLayout.toastWidth(from: currentMediaWidthRaw)
    }

    private var toastHeight: CGFloat {
        ToastLayout.toastHeight(from: currentMediaHeightRaw)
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
struct FloatingToastCardView: View {
    let event: BluetoothDeviceEvent

    @AppStorage("toastConnectMediaPath") private var toastConnectMediaPath: String = ""
    @AppStorage("toastDisconnectMediaPath") private var toastDisconnectMediaPath: String = ""

    @AppStorage("toastConnectMediaWidth") private var toastConnectMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastConnectMediaHeight") private var toastConnectMediaHeightRaw: Double = ToastLayout.defaultMediaHeight
    @AppStorage("toastConnectMediaScale") private var toastConnectMediaScaleRaw: Double = ToastLayout.defaultMediaScale

    @AppStorage("toastDisconnectMediaWidth") private var toastDisconnectMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastDisconnectMediaHeight") private var toastDisconnectMediaHeightRaw: Double = ToastLayout.defaultMediaHeight
    @AppStorage("toastDisconnectMediaScale") private var toastDisconnectMediaScaleRaw: Double = ToastLayout.defaultMediaScale

    private var currentMediaPath: String {
        event.isConnected ? toastConnectMediaPath : toastDisconnectMediaPath
    }

    private var currentMediaWidthRaw: Double {
        event.isConnected ? toastConnectMediaWidthRaw : toastDisconnectMediaWidthRaw
    }

    private var currentMediaHeightRaw: Double {
        event.isConnected ? toastConnectMediaHeightRaw : toastDisconnectMediaHeightRaw
    }

    private var currentMediaScaleRaw: Double {
        event.isConnected ? toastConnectMediaScaleRaw : toastDisconnectMediaScaleRaw
    }

    private var toastWidth: CGFloat {
        ToastLayout.toastWidth(from: currentMediaWidthRaw)
    }

    private var toastHeight: CGFloat {
        ToastLayout.toastHeight(from: currentMediaHeightRaw)
    }

    private var hasCustomMedia: Bool {
        !currentMediaPath.isEmpty && FileManager.default.fileExists(atPath: currentMediaPath)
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

    private var mediaView: some View {
        Group {
            if hasCustomMedia {
                ScaledMediaCanvasView(
                    filePath: currentMediaPath,
                    hasMedia: true,
                    tint: event.tintColor,
                    widthRaw: currentMediaWidthRaw,
                    heightRaw: currentMediaHeightRaw,
                    scaleRaw: currentMediaScaleRaw,
                    placeholderSystemImage: "photo"
                )
            } else {
                DefaultToastAnimatedIconView(event: event)
                    .frame(
                        width: ToastLayout.mediaWidth(from: currentMediaWidthRaw),
                        height: ToastLayout.mediaHeight(from: currentMediaHeightRaw)
                    )
            }
        }
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 负责读取蓝牙设备并更新连接状态。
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

    init() {
        GCController.startWirelessControllerDiscovery(completionHandler: nil)
    }

    deinit {
        stopAutoRefresh()
        GCController.stopWirelessControllerDiscovery()
    }

    func applyAutoRefreshSettings(isEnabled: Bool, intervalMs: Int) {
        let clampedIntervalMs = max(100, min(intervalMs, 600000))
        let interval = TimeInterval(clampedIntervalMs) / 1000.0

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

    func stopAutoRefresh() {
        timer?.invalidate()
        timer = nil
        currentAutoRefreshInterval = nil
    }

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

    private func stableEventKey(for device: BluetoothDeviceState) -> String {
        if looksLikeRealBluetoothAddress(device.address) {
            return device.address.lowercased()
        }

        return normalizedDeviceName(device.name)
    }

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

    private func chooseBetterDeviceName(_ first: String, _ second: String) -> String {
        let firstTrimmed = first.trimmingCharacters(in: .whitespacesAndNewlines)
        let secondTrimmed = second.trimmingCharacters(in: .whitespacesAndNewlines)

        if secondTrimmed.count > firstTrimmed.count {
            return secondTrimmed
        }

        return firstTrimmed
    }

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

    private func isVirtualAddress(_ value: String) -> Bool {
        let lower = value.lowercased()

        return lower.hasPrefix("gamecontroller:")
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 菜单栏弹窗主界面。
struct BluetoothMenuContentView: View {
    @ObservedObject var monitor: BluetoothMonitor

    @AppStorage("autoRefreshEnabled") private var autoRefreshEnabled: Bool = true
    @AppStorage("refreshIntervalMs") private var refreshIntervalMs: Int = 1000

    @AppStorage("toastMediaPath") private var legacyToastMediaPath: String = ""
    @AppStorage("toastMediaWidth") private var legacyToastMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastMediaHeight") private var legacyToastMediaHeightRaw: Double = ToastLayout.defaultMediaHeight

    @AppStorage("toastConnectMediaPath") private var toastConnectMediaPath: String = ""
    @AppStorage("toastDisconnectMediaPath") private var toastDisconnectMediaPath: String = ""

    @AppStorage("toastConnectMediaWidth") private var toastConnectMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastConnectMediaHeight") private var toastConnectMediaHeightRaw: Double = ToastLayout.defaultMediaHeight
    @AppStorage("toastConnectMediaScale") private var toastConnectMediaScaleRaw: Double = ToastLayout.defaultMediaScale

    @AppStorage("toastDisconnectMediaWidth") private var toastDisconnectMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastDisconnectMediaHeight") private var toastDisconnectMediaHeightRaw: Double = ToastLayout.defaultMediaHeight
    @AppStorage("toastDisconnectMediaScale") private var toastDisconnectMediaScaleRaw: Double = ToastLayout.defaultMediaScale

    private var clampedRefreshIntervalMs: Int {
        max(100, min(refreshIntervalMs, 600000))
    }

    private var hasConnectMedia: Bool {
        !toastConnectMediaPath.isEmpty && FileManager.default.fileExists(atPath: toastConnectMediaPath)
    }

    private var hasDisconnectMedia: Bool {
        !toastDisconnectMediaPath.isEmpty && FileManager.default.fileExists(atPath: toastDisconnectMediaPath)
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
        .frame(width: 500, height: 760)
        .background(.regularMaterial)
        .onAppear {
            migrateLegacyToastMediaIfNeeded()
            migrateLegacyMediaSizeIfNeeded()
            normalizeRefreshIntervalIfNeeded()
            normalizeToastMediaSettingsIfNeeded()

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
    }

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

    private var settingsView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Toggle("自动刷新", isOn: $autoRefreshEnabled)

                Spacer()

                TextField("1000", value: $refreshIntervalMs, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 86)

                Text("ms")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Stepper("", value: $refreshIntervalMs, in: 100...600000, step: 100)
                    .labelsHidden()
            }

            mediaEditorBlock(
                title: "连接素材",
                kind: .connect,
                path: toastConnectMediaPath,
                hasMedia: hasConnectMedia,
                tint: .green,
                width: $toastConnectMediaWidthRaw,
                height: $toastConnectMediaHeightRaw,
                scale: $toastConnectMediaScaleRaw
            )

            mediaEditorBlock(
                title: "断开素材",
                kind: .disconnect,
                path: toastDisconnectMediaPath,
                hasMedia: hasDisconnectMedia,
                tint: .red,
                width: $toastDisconnectMediaWidthRaw,
                height: $toastDisconnectMediaHeightRaw,
                scale: $toastDisconnectMediaScaleRaw
            )

            Text("宽高是素材画布大小；缩放因子控制素材在画布内的显示倍率。缩小时周围保留透明区域，放大时超出画布部分会被裁切。")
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

    private func mediaEditorBlock(
        title: String,
        kind: ToastMediaKind,
        path: String,
        hasMedia: Bool,
        tint: Color,
        width: Binding<Double>,
        height: Binding<Double>,
        scale: Binding<Double>
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(tint)
                        .frame(width: 7, height: 7)

                    Text(title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button(hasMedia ? "更换图片/GIF" : "选择图片/GIF") {
                    selectToastMedia(kind: kind)
                }

                if hasMedia {
                    Button("清除") {
                        clearToastMedia(kind: kind)
                    }
                }
            }

            HStack(alignment: .center, spacing: 12) {
                ScaledMediaCanvasView(
                    filePath: path,
                    hasMedia: hasMedia,
                    tint: tint,
                    widthRaw: width.wrappedValue,
                    heightRaw: height.wrappedValue,
                    scaleRaw: scale.wrappedValue,
                    placeholderSystemImage: "photo"
                )
                .layoutPriority(1)

                VStack(alignment: .leading, spacing: 8) {
                    sliderInputRow(
                        title: "宽度",
                        value: width,
                        range: ToastLayout.minMediaWidth...ToastLayout.maxMediaWidth,
                        step: 2,
                        fractionDigits: 0,
                        suffix: "px"
                    )

                    sliderInputRow(
                        title: "高度",
                        value: height,
                        range: ToastLayout.minMediaHeight...ToastLayout.maxMediaHeight,
                        step: 2,
                        fractionDigits: 0,
                        suffix: "px"
                    )

                    sliderInputRow(
                        title: "缩放",
                        value: scale,
                        range: ToastLayout.minMediaScale...ToastLayout.maxMediaScale,
                        step: 0.05,
                        fractionDigits: 2,
                        suffix: "x"
                    )

                    Text("可拖动滑块，也可直接输入数值")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(9)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(tint.opacity(0.18), lineWidth: 1)
        )
    }

    // ======== newADD start======
    /// 同时提供滑块和数字输入框的一行设置控件。
    ///
    /// 详细说明：
    /// - value 是外部传入的 @AppStorage 绑定；
    /// - clampedValue 会在用户输入时自动限制范围；
    /// - Slider 和 TextField 共用同一个绑定，因此两者会同步更新；
    /// - fractionDigits 控制输入框的小数位数，宽高为 0，缩放为 2。
    private func sliderInputRow(
        title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double,
        fractionDigits: Int,
        suffix: String
    ) -> some View {
        let clampedValue = Binding<Double>(
            get: {
                max(range.lowerBound, min(value.wrappedValue, range.upperBound))
            },
            set: { newValue in
                value.wrappedValue = max(range.lowerBound, min(newValue, range.upperBound))
            }
        )

        return HStack(spacing: 8) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 32, alignment: .leading)

            Slider(value: clampedValue, in: range, step: step)
                .frame(minWidth: 130)
                .controlSize(.regular)

            TextField(
                "",
                value: clampedValue,
                formatter: numberFormatter(fractionDigits: fractionDigits)
            )
            .textFieldStyle(.roundedBorder)
            .font(.caption)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .frame(width: fractionDigits == 0 ? 58 : 62)

            Text(suffix)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 20, alignment: .leading)
        }
    }

    /// 创建数字输入框使用的 NumberFormatter。
    ///
    /// 详细说明：
    /// - 宽度和高度不保留小数；
    /// - 缩放保留最多两位小数；
    /// - 不使用分组分隔符，避免输入 1,000 这类格式造成解析歧义。
    private func numberFormatter(fractionDigits: Int) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = fractionDigits
        formatter.allowsFloats = fractionDigits > 0
        return formatter
    }
    // =========== newADD end ========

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

    private enum ToastMediaKind {
        case connect
        case disconnect

        var filePrefix: String {
            switch self {
            case .connect:
                return "toast_connect_media"
            case .disconnect:
                return "toast_disconnect_media"
            }
        }

        var panelTitle: String {
            switch self {
            case .connect:
                return "选择连接弹窗图片或 GIF"
            case .disconnect:
                return "选择断开弹窗图片或 GIF"
            }
        }
    }

    private func selectToastMedia(kind: ToastMediaKind) {
        let panel = NSOpenPanel()
        panel.title = kind.panelTitle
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
            let destinationURL = appSupportURL.appendingPathComponent("\(kind.filePrefix).\(fileExtension)")

            if fileManager.fileExists(atPath: destinationURL.path) {
                try fileManager.removeItem(at: destinationURL)
            }

            try fileManager.copyItem(at: sourceURL, to: destinationURL)

            switch kind {
            case .connect:
                toastConnectMediaPath = destinationURL.path
            case .disconnect:
                toastDisconnectMediaPath = destinationURL.path
            }
        } catch {
            print("选择弹窗素材失败：\(error)")
        }
    }

    private func clearToastMedia(kind: ToastMediaKind) {
        let path: String

        switch kind {
        case .connect:
            path = toastConnectMediaPath
            toastConnectMediaPath = ""
        case .disconnect:
            path = toastDisconnectMediaPath
            toastDisconnectMediaPath = ""
        }

        if !path.isEmpty {
            try? FileManager.default.removeItem(atPath: path)
        }
    }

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

    private func migrateLegacyToastMediaIfNeeded() {
        guard !legacyToastMediaPath.isEmpty else {
            return
        }

        guard FileManager.default.fileExists(atPath: legacyToastMediaPath) else {
            legacyToastMediaPath = ""
            return
        }

        if toastConnectMediaPath.isEmpty {
            toastConnectMediaPath = legacyToastMediaPath
        }

        if toastDisconnectMediaPath.isEmpty {
            toastDisconnectMediaPath = legacyToastMediaPath
        }
    }

    private func storedDoubleExists(forKey key: String) -> Bool {
        UserDefaults.standard.object(forKey: key) != nil
    }

    private func migrateLegacyMediaSizeIfNeeded() {
        if !storedDoubleExists(forKey: "toastConnectMediaWidth") {
            toastConnectMediaWidthRaw = legacyToastMediaWidthRaw
        }

        if !storedDoubleExists(forKey: "toastConnectMediaHeight") {
            toastConnectMediaHeightRaw = legacyToastMediaHeightRaw
        }

        if !storedDoubleExists(forKey: "toastDisconnectMediaWidth") {
            toastDisconnectMediaWidthRaw = legacyToastMediaWidthRaw
        }

        if !storedDoubleExists(forKey: "toastDisconnectMediaHeight") {
            toastDisconnectMediaHeightRaw = legacyToastMediaHeightRaw
        }

        if !storedDoubleExists(forKey: "toastConnectMediaScale") {
            toastConnectMediaScaleRaw = ToastLayout.defaultMediaScale
        }

        if !storedDoubleExists(forKey: "toastDisconnectMediaScale") {
            toastDisconnectMediaScaleRaw = ToastLayout.defaultMediaScale
        }
    }

    private func normalizeRefreshIntervalIfNeeded() {
        let normalizedValue = max(100, min(refreshIntervalMs, 600000))

        if refreshIntervalMs != normalizedValue {
            refreshIntervalMs = normalizedValue
        }
    }

    private func normalizeToastMediaSettingsIfNeeded() {
        let normalizedConnectWidth = Double(ToastLayout.mediaWidth(from: toastConnectMediaWidthRaw))
        let normalizedConnectHeight = Double(ToastLayout.mediaHeight(from: toastConnectMediaHeightRaw))
        let normalizedConnectScale = Double(ToastLayout.mediaScale(from: toastConnectMediaScaleRaw))

        let normalizedDisconnectWidth = Double(ToastLayout.mediaWidth(from: toastDisconnectMediaWidthRaw))
        let normalizedDisconnectHeight = Double(ToastLayout.mediaHeight(from: toastDisconnectMediaHeightRaw))
        let normalizedDisconnectScale = Double(ToastLayout.mediaScale(from: toastDisconnectMediaScaleRaw))

        if toastConnectMediaWidthRaw != normalizedConnectWidth {
            toastConnectMediaWidthRaw = normalizedConnectWidth
        }

        if toastConnectMediaHeightRaw != normalizedConnectHeight {
            toastConnectMediaHeightRaw = normalizedConnectHeight
        }

        if toastConnectMediaScaleRaw != normalizedConnectScale {
            toastConnectMediaScaleRaw = normalizedConnectScale
        }

        if toastDisconnectMediaWidthRaw != normalizedDisconnectWidth {
            toastDisconnectMediaWidthRaw = normalizedDisconnectWidth
        }

        if toastDisconnectMediaHeightRaw != normalizedDisconnectHeight {
            toastDisconnectMediaHeightRaw = normalizedDisconnectHeight
        }

        if toastDisconnectMediaScaleRaw != normalizedDisconnectScale {
            toastDisconnectMediaScaleRaw = normalizedDisconnectScale
        }
    }
}
// =========== newADD end ========


// ======== newADD start======
/// 单个蓝牙设备行。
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

    private var statusDot: some View {
        Circle()
            .frame(width: 9, height: 9)
            .foregroundStyle(device.isConnected ? .green : .gray)
    }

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
