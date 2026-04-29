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
//  8. 菜单中可选择自定义图片/GIF 作为连接/断开弹窗素材。
//  9. 菜单中可分别调节弹窗素材区域宽度和高度。
//  10. 检测到设备连接时，弹窗用绿色标识；检测到设备断开时，弹窗用红色标识。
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
/// 统一管理弹窗尺寸。
struct ToastLayout {
    static let defaultMediaWidth: Double = 132
    static let defaultMediaHeight: Double = 104

    static let minMediaWidth: Double = 56
    static let maxMediaWidth: Double = 220

    static let minMediaHeight: Double = 56
    static let maxMediaHeight: Double = 180

    static let textWidth: CGFloat = 188

    static func mediaWidth(from rawValue: Double) -> CGFloat {
        let value = rawValue == 0 ? defaultMediaWidth : rawValue
        return CGFloat(max(minMediaWidth, min(value, maxMediaWidth)))
    }

    static func mediaHeight(from rawValue: Double) -> CGFloat {
        let value = rawValue == 0 ? defaultMediaHeight : rawValue
        return CGFloat(max(minMediaHeight, min(value, maxMediaHeight)))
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

    /// 根据用户设置应用自动刷新策略。
    ///
    /// 关键修复：
    /// 1. 最低刷新间隔为 100ms；
    /// 2. UI 输入单位是 ms；
    /// 3. Timer 需要秒，因此这里必须除以 1000.0。
    func applyAutoRefreshSettings(isEnabled: Bool, intervalMs: Int) {
        let clampedIntervalMs = max(100, min(intervalMs, 600000))

        // ======== newADD start======
        // Timer(timeInterval:) 的单位是秒。
        // 用户界面输入的是毫秒，所以必须除以 1000.0。
        // 例如：
        // 100ms  -> 0.1s
        // 1000ms -> 1.0s
        let interval = TimeInterval(clampedIntervalMs) / 1000.0
        // =========== newADD end ========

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
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Toggle("自动刷新", isOn: $autoRefreshEnabled)

                Spacer()

                TextField("1000", value: $refreshIntervalMs, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 86)

                Text("ms")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                // ======== newADD start======
                // 最低 100ms，最高 600000ms，每次点击 + / - 变化 100ms。
                Stepper("", value: $refreshIntervalMs, in: 100...600000, step: 100)
                    .labelsHidden()
                // =========== newADD end ========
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

            Text("图片/GIF 会完整显示、不裁切；刷新最低 100ms，但 system_profiler 本身较慢，实际检测速度可能受系统命令耗时限制。")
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

    private func clearToastMedia() {
        if !toastMediaPath.isEmpty {
            try? FileManager.default.removeItem(atPath: toastMediaPath)
        }

        toastMediaPath = ""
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

    private func normalizeRefreshIntervalIfNeeded() {
        // ======== newADD start======
        // 最低 100ms，最高 600000ms。
        let normalizedValue = max(100, min(refreshIntervalMs, 600000))
        // =========== newADD end ========

        if refreshIntervalMs != normalizedValue {
            refreshIntervalMs = normalizedValue
        }
    }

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
