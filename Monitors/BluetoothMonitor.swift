//
//  BluetoothMonitor.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只负责蓝牙设备检测、自动刷新、连接/断开事件判断。
//  2. BluetoothMenuContentView 会持有 BluetoothMonitor。
//  3. monitor.onDeviceEvent 会在设备连接状态变化时触发右上角弹窗。
//  4. 修改后先 Command + B 检查编译。
//

import Foundation
import Combine
import IOBluetooth
import GameController


// ======== newADD start======
/// 负责读取蓝牙设备并更新连接状态。
///
/// 详细说明：
/// - 通过 IOBluetooth 读取已配对蓝牙设备；
/// - 通过 GameController 补充手柄类设备；
/// - 可选通过 system_profiler 做低频深度扫描；
/// - 自动刷新时会比较新旧连接状态，并通过 onDeviceEvent 发出连接/断开事件。
final class BluetoothMonitor: ObservableObject {
    @Published var devices: [BluetoothDeviceState] = []
    @Published var lastUpdateText: String = "尚未刷新"
    @Published var isRefreshing: Bool = false
    @Published var autoRefreshDescription: String = "自动刷新未启动"

    var onDeviceEvent: ((BluetoothDeviceEvent) -> Void)?

    private var timer: Timer?
    private var currentAutoRefreshInterval: TimeInterval?
    private var refreshInFlight = false

    private var hasLoadedInitialSnapshot = false
    private var previousConnectionStates: [String: Bool] = [:]
    private var previousDeviceInfo: [String: BluetoothDeviceState] = [:]

    private struct PendingConnectionTransition {
        let targetState: Bool
        let firstObservedAt: Date
        var observationCount: Int
    }

    private var pendingConnectionTransitions: [String: PendingConnectionTransition] = [:]
    private let connectionConfirmationDuration: TimeInterval = 1.2
    private let minimumConnectionObservations = 2

    private var deepScanEnabled: Bool = false
    private var deepScanInterval: TimeInterval = 10.0

    private var cachedProfilerDevices: [BluetoothDeviceState] = []
    private var lastProfilerRefreshAt: Date = .distantPast

    private var lastVisibleUpdateAt: Date = .distantPast

    init() {
        GCController.startWirelessControllerDiscovery(completionHandler: nil)
    }

    deinit {
        stopAutoRefresh()
        GCController.stopWirelessControllerDiscovery()
    }

    /// 应用自动刷新设置。
    ///
    /// Args:
    /// - isEnabled: 是否开启自动刷新。
    /// - intervalMs: 自动刷新间隔，单位 ms。
    /// - deepScanEnabled: 是否开启 system_profiler 深度扫描。
    /// - deepScanIntervalSec: 深度扫描间隔，单位秒。
    func applyAutoRefreshSettings(
        isEnabled: Bool,
        intervalMs: Int,
        deepScanEnabled: Bool,
        deepScanIntervalSec: Int
    ) {
        let clampedIntervalMs = max(100, min(intervalMs, 600000))
        let interval = TimeInterval(clampedIntervalMs) / 1000.0

        self.deepScanEnabled = deepScanEnabled
        self.deepScanInterval = TimeInterval(max(5, min(deepScanIntervalSec, 600)))

        if !isEnabled {
            stopAutoRefresh()
            autoRefreshDescription = "自动刷新已关闭"
            return
        }

        let deepText = deepScanEnabled ? "深度扫描：\(Int(self.deepScanInterval))s" : "深度扫描：关"
        autoRefreshDescription = "自动刷新：\(clampedIntervalMs) ms · \(deepText)"

        if timer != nil, currentAutoRefreshInterval == interval {
            return
        }

        stopAutoRefresh()
        startAutoRefresh(interval: interval, fireImmediately: devices.isEmpty)
    }

    /// 启动自动刷新。
    private func startAutoRefresh(interval: TimeInterval, fireImmediately: Bool) {
        if fireImmediately {
            refreshDevices(forceDeepScan: false, showRefreshing: false)
        }

        let newTimer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.refreshDevices(forceDeepScan: false, showRefreshing: false)
        }

        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
        currentAutoRefreshInterval = interval
    }

    /// 停止自动刷新。
    func stopAutoRefresh() {
        timer?.invalidate()
        timer = nil
        currentAutoRefreshInterval = nil
    }

    /// 刷新蓝牙设备列表。
    ///
    /// Args:
    /// - forceDeepScan: 是否强制调用 system_profiler。
    /// - showRefreshing: 是否在 UI 上显示刷新中状态。
    func refreshDevices(forceDeepScan: Bool = false, showRefreshing: Bool = false) {
        guard !refreshInFlight else {
            return
        }

        refreshInFlight = true

        if showRefreshing {
            isRefreshing = true
        }

        let now = Date()
        let shouldRefreshProfiler =
            forceDeepScan ||
            (deepScanEnabled && now.timeIntervalSince(lastProfilerRefreshAt) >= deepScanInterval)

        let cachedProfilerSnapshot = cachedProfilerDevices
        let shouldUpdateVisibleText = showRefreshing || now.timeIntervalSince(lastVisibleUpdateAt) >= 1.0

        DispatchQueue.global(qos: .utility).async {
            let profilerDevices: [BluetoothDeviceState]
            let refreshedProfilerDevices: [BluetoothDeviceState]?

            if shouldRefreshProfiler {
                let freshProfilerDevices = self.readDevicesFromSystemProfiler()
                profilerDevices = freshProfilerDevices
                refreshedProfilerDevices = freshProfilerDevices
            } else {
                profilerDevices = cachedProfilerSnapshot
                refreshedProfilerDevices = nil
            }

            let ioBluetoothDevices = self.readDevicesFromIOBluetooth()
            let gameControllerDevices = self.readDevicesFromGameController()

            let outputDevices = self.mergeDeviceSources([
                profilerDevices,
                ioBluetoothDevices,
                gameControllerDevices
            ])

            let cleanDevices = outputDevices
                .filter {
                    self.isUsefulDeviceName($0.name) &&
                        !self.isContinuityDevice($0)
                }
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
                if let refreshedProfilerDevices {
                    self.cachedProfilerDevices = refreshedProfilerDevices
                    self.lastProfilerRefreshAt = Date()
                }

                self.detectStateChangesAndEmitEvents(cleanDevices)

                if self.devices != cleanDevices {
                    self.devices = cleanDevices
                }

                if shouldUpdateVisibleText {
                    self.lastUpdateText = updateText
                    self.lastVisibleUpdateAt = Date()
                }

                if showRefreshing {
                    self.isRefreshing = false
                }

                self.refreshInFlight = false
            }
        }
    }

    /// 比较新旧设备状态，并发出连接/断开事件。
    private func detectStateChangesAndEmitEvents(_ currentDevices: [BluetoothDeviceState]) {
        var currentStates: [String: Bool] = [:]
        var currentInfo: [String: BluetoothDeviceState] = [:]
        let now = Date()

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
                // 新发现的设备只建立基线，避免应用启动或扫描补全时误弹窗。
                previousConnectionStates[key] = newConnected
                previousDeviceInfo[key] = device
                continue
            }

            if isContinuityDevice(device) {
                // iPhone / Apple Watch 会为接力、同步、自动解锁等系统功能建立短暂 BLE 会话。
                // 这些状态仍显示在设备列表中，但不应被当成用户主动连接来弹窗。
                previousConnectionStates[key] = newConnected
                previousDeviceInfo[key] = device
                pendingConnectionTransitions.removeValue(forKey: key)
                continue
            }

            observeConnectionTransition(
                key: key,
                oldConnected: oldConnected,
                newConnected: newConnected,
                device: device,
                observedAt: now
            )
        }

        // 使用快照遍历，因为确认状态时会更新 previousConnectionStates。
        for (key, oldConnected) in Array(previousConnectionStates) {
            if oldConnected && currentStates[key] == nil {
                let oldDevice = previousDeviceInfo[key] ?? BluetoothDeviceState(
                    id: key,
                    name: "未知蓝牙设备",
                    address: key,
                    isConnected: false
                )

                if isContinuityDevice(oldDevice) {
                    previousConnectionStates[key] = false
                    pendingConnectionTransitions.removeValue(forKey: key)
                } else {
                    observeConnectionTransition(
                        key: key,
                        oldConnected: true,
                        newConnected: false,
                        device: oldDevice,
                        observedAt: now
                    )
                }
            }
        }

        previousDeviceInfo.merge(currentInfo) { _, newDevice in newDevice }
    }

    /// 对状态变化进行去抖，只有持续稳定一段时间后才发送弹窗事件。
    private func observeConnectionTransition(
        key: String,
        oldConnected: Bool,
        newConnected: Bool,
        device: BluetoothDeviceState,
        observedAt: Date
    ) {
        guard oldConnected != newConnected else {
            pendingConnectionTransitions.removeValue(forKey: key)
            return
        }

        var pending: PendingConnectionTransition

        if let existing = pendingConnectionTransitions[key], existing.targetState == newConnected {
            pending = existing
            pending.observationCount += 1
        } else {
            pending = PendingConnectionTransition(
                targetState: newConnected,
                firstObservedAt: observedAt,
                observationCount: 1
            )
        }

        let hasEnoughObservations = pending.observationCount >= minimumConnectionObservations
        let hasLastedLongEnough = observedAt.timeIntervalSince(pending.firstObservedAt) >= connectionConfirmationDuration

        guard hasEnoughObservations && hasLastedLongEnough else {
            pendingConnectionTransitions[key] = pending
            return
        }

        previousConnectionStates[key] = newConnected
        previousDeviceInfo[key] = device
        pendingConnectionTransitions.removeValue(forKey: key)

        let event = BluetoothDeviceEvent(
            deviceName: device.name,
            displayAddress: device.displayAddress,
            isConnected: newConnected,
            timestamp: observedAt
        )

        onDeviceEvent?(event)
    }

    /// Apple Continuity 设备的后台 BLE 会话不代表用户主动连接。
    private func isContinuityDevice(_ device: BluetoothDeviceState) -> Bool {
        let compactName = device.name
            .lowercased()
            .filter { $0.isLetter || $0.isNumber }

        let isIPhone = compactName.contains("iphone")
        let isAppleWatch = compactName.contains("apple") && compactName.contains("watch")

        return isIPhone || isAppleWatch
    }

    /// 生成稳定事件 key。
    private func stableEventKey(for device: BluetoothDeviceState) -> String {
        if looksLikeRealBluetoothAddress(device.address) {
            return device.address.lowercased()
        }

        return normalizedDeviceName(device.name)
    }

    /// 通过 system_profiler 读取蓝牙设备。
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
            visitJSON(
                json,
                parentKey: nil,
                inheritedConnectionState: nil,
                devicesByID: &devicesByID
            )
            return Array(devicesByID.values)
        } catch {
            return []
        }
    }

    /// 递归遍历 system_profiler JSON。
    private func visitJSON(
        _ object: Any,
        parentKey: String?,
        inheritedConnectionState: Bool?,
        devicesByID: inout [String: BluetoothDeviceState]
    ) {
        if let dict = object as? [String: Any] {
            captureDeviceIfPossible(
                dict,
                parentKey: parentKey,
                inheritedConnectionState: inheritedConnectionState,
                devicesByID: &devicesByID
            )

            for (key, value) in dict {
                let lowerKey = key.lowercased()
                let childConnectionState: Bool?

                if lowerKey == "device_connected" {
                    childConnectionState = true
                } else if lowerKey == "device_not_connected" {
                    childConnectionState = false
                } else {
                    childConnectionState = inheritedConnectionState
                }

                visitJSON(
                    value,
                    parentKey: key,
                    inheritedConnectionState: childConnectionState,
                    devicesByID: &devicesByID
                )
            }
        } else if let array = object as? [Any] {
            for item in array {
                visitJSON(
                    item,
                    parentKey: parentKey,
                    inheritedConnectionState: inheritedConnectionState,
                    devicesByID: &devicesByID
                )
            }
        }
    }

    /// 尝试从 JSON 字典中捕获设备信息。
    private func captureDeviceIfPossible(
        _ dict: [String: Any],
        parentKey: String?,
        inheritedConnectionState: Bool?,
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
        let connected = connectedRaw.map(isBluetoothYesValue) ?? inheritedConnectionState ?? false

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

    /// 通过 GameController 读取在线手柄。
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

    /// 合并多个来源的设备列表。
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

    /// 从字典里按多个候选 key 读取字符串值。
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

    /// 尝试从父级 key 推断设备名称。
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

    /// 判断蓝牙连接状态字符串是否表示 yes。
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

    /// 过滤无效或系统内部设备名称。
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

    /// 标准化设备名称，便于合并相似设备。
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

    // ======== newADD start======
    /// 判断两个设备名是否像同一个蓝牙设备。
    ///
    /// 详细说明：
    /// - 只允许“规范化后完全相同”或“一个名称明显是另一个名称的完整扩展”时合并；
    /// - 不再因为同属某个厂商，例如都包含 huawei，就直接合并；
    /// - 这样可以避免 HUAWEI FreeClip 2 和 HUAWEI FreeBuds 7i 被误判成同一个设备；
    /// - Xbox Controller 仍然保留特殊合并逻辑，因为 GameController 和 IOBluetooth 可能给出不同但高度相关的名称。
    ///
    /// Args:
    /// - first: 第一个设备名。
    /// - second: 第二个设备名。
    ///
    /// Returns:
    /// - 如果两个名称可以认为是同一个设备，返回 true；否则返回 false。
    private func namesLookLikeSameDevice(_ first: String, _ second: String) -> Bool {
        let a = normalizedDeviceName(first)
        let b = normalizedDeviceName(second)

        if a.isEmpty || b.isEmpty {
            return false
        }

        if a == b {
            return true
        }

        // 允许一个名称是另一个名称的完整扩展，但不能让过短的厂商名触发合并。
        // 例如：
        // - "huaweifreeclip2" 和 "freeclip2" 可以合并；
        // - "huawei" 和 "huaweifreeclip2" 不应该合并；
        // - "huaweifreeclip2" 和 "huaweifreebuds7i" 不应该合并。
        let minContainmentLength = 8

        if a.count >= minContainmentLength, b.contains(a) {
            return true
        }

        if b.count >= minContainmentLength, a.contains(b) {
            return true
        }

        // 手柄设备的名称来源比较特殊：
        // IOBluetooth 可能叫 "Xbox Wireless Controller"，
        // GameController 可能只给出类似 "Controller" 或产品类别。
        let bothXbox = a.contains("xbox") && b.contains("xbox")
        let bothController = a.contains("controller") && b.contains("controller")

        if bothXbox && bothController {
            return true
        }

        return false
    }
    // =========== newADD end ========

    /// 选择更合适的设备名。
    private func chooseBetterDeviceName(_ first: String, _ second: String) -> String {
        let firstTrimmed = first.trimmingCharacters(in: .whitespacesAndNewlines)
        let secondTrimmed = second.trimmingCharacters(in: .whitespacesAndNewlines)

        if secondTrimmed.count > firstTrimmed.count {
            return secondTrimmed
        }

        return firstTrimmed
    }

    /// 选择更合适的地址。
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

    /// 判断是否像真实蓝牙 MAC 地址。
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

    /// 判断是否是虚拟地址。
    private func isVirtualAddress(_ value: String) -> Bool {
        let lower = value.lowercased()

        return lower.hasPrefix("gamecontroller:")
    }
}
// =========== newADD end ========
