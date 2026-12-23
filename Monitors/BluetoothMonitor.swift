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
import OSLog
import IOBluetooth
import GameController
import CoreAudio


// ======== newADD start======
/// 系统通知只触发复查。是否弹窗仍由配对设备的实际链路状态决定。
private final class LinkNotifications: NSObject {
    private let log = Logger(subsystem: "com.bysan.BluetoothPopup", category: "LinkMonitor")
    var onChange: ((String, Bool) -> Void)?
    private var connection: IOBluetoothUserNotification?
    private var disconnections: [String: IOBluetoothUserNotification] = [:]

    func start() {
        connection = IOBluetoothDevice.register(
            forConnectNotifications: self, selector: #selector(didConnect(_:device:))
        )
        log.notice("Connection notifications active: \(self.connection != nil, privacy: .public)")
    }

    func watchConnected(_ addresses: Set<String>) {
        let previousCount = disconnections.count
        for key in Set(disconnections.keys).subtracting(addresses) {
            disconnections.removeValue(forKey: key)?.unregister()
        }
        for key in addresses where disconnections[key] == nil {
            guard let device = IOBluetoothDevice(addressString: key) else { continue }
            disconnections[key] = device.register(
                forDisconnectNotification: self, selector: #selector(didDisconnect(_:device:))
            )
        }
        if previousCount != disconnections.count {
            log.notice("Disconnect subscriptions: \(self.disconnections.count, privacy: .public)")
        }
    }

    func stop() {
        connection?.unregister()
        connection = nil
        watchConnected([])
    }

    @objc nonisolated private func didConnect(_ note: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        guard let address = device.addressString else { return }
        Task { @MainActor [weak self] in self?.onChange?(address, true) }
    }

    @objc nonisolated private func didDisconnect(_ note: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        guard let address = device.addressString else { return }
        Task { @MainActor [weak self] in self?.onChange?(address, false) }
    }
}

/// 监听硬件设备列表，而不是默认输出或播放状态。只跟踪报告为耳机的蓝牙输出。
private final class HeadphoneOutputs {
    private let system = AudioObjectID(kAudioObjectSystemObject)
    private var devicesKey = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )
    private var listener: AudioObjectPropertyListenerBlock?
    private var pending: DispatchWorkItem?
    private var known = Set<String>()
    private let log = Logger(subsystem: "com.bysan.BluetoothPopup", category: "HeadphoneOutputs")
    var onChange: ((Set<String>, Set<String>) -> Void)?

    func start() {
        guard listener == nil else { return }
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            DispatchQueue.main.async { self?.scheduleSnapshot() }
        }
        guard AudioObjectAddPropertyListenerBlock(system, &devicesKey, .main, block) == noErr else {
            log.error("Core Audio registration failed; using Bluetooth notifications only")
            return
        }
        listener = block
        known = snapshot() ?? []
        log.notice("Monitoring headphone outputs: \(self.known.count, privacy: .public)")
        scheduleSnapshot()
    }

    func stop() {
        if let listener {
            AudioObjectRemovePropertyListenerBlock(system, &devicesKey, .main, listener)
        }
        listener = nil
        pending?.cancel()
        pending = nil
        known.removeAll()
    }

    private func scheduleSnapshot(retry: Bool = true) {
        guard listener != nil else { return }
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.listener != nil else { return }
            guard let next = self.snapshot() else {
                if retry { self.scheduleSnapshot(retry: false) }
                return
            }
            let removed = self.known.subtracting(next)
            let added = next.subtracting(self.known)
            self.known = next
            if !removed.isEmpty || !added.isEmpty { self.onChange?(removed, added) }
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (retry ? 0.12 : 0.3), execute: work)
    }

    private func values(_ id: AudioObjectID, _ key: AudioObjectPropertySelector,
                        _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> [UInt32]? {
        var address = AudioObjectPropertyAddress(mSelector: key, mScope: scope, mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size) == noErr else { return nil }
        guard size > 0 else { return [] }
        let stride = UInt32(MemoryLayout<UInt32>.stride)
        guard size % stride == 0 else { return nil }
        var result = [UInt32](repeating: 0, count: Int(size / stride))
        let status = result.withUnsafeMutableBytes {
            AudioObjectGetPropertyData(id, &address, 0, nil, &size, $0.baseAddress!)
        }
        guard status == noErr else { return nil }
        return Array(result.prefix(Int(size / stride)))
    }

    private func uid(_ device: AudioDeviceID) -> String? {
        var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyDeviceUID,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout.size(ofValue: name))
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &name) == noErr else { return nil }
        return name?.takeRetainedValue() as String?
    }

    private func snapshot() -> Set<String>? {
        // 读不到列表或音频服务重启时不把全部设备判为断开。
        guard let ids = values(system, kAudioHardwarePropertyDevices), !ids.isEmpty else { return nil }
        var result = Set<String>()
        for id in ids {
            guard let transport = values(id, kAudioDevicePropertyTransportType)?.first else { return nil }
            guard transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE else { continue }
            guard let identifier = uid(id) else { return nil }
            guard let range = identifier.range(of: #"(?i)^[0-9a-f]{2}([:-][0-9a-f]{2}){5}(?=:|$)"#, options: .regularExpression) else { continue }
            let key = identifier[range].lowercased().replacingOccurrences(of: ":", with: "-")
            if identifier.lowercased().hasSuffix(":input") { continue }
            // 切换通话模式时，已存在的输出可能短时间没有流；仍在设备列表就不提示。
            if known.contains(key) {
                result.insert(key)
                continue
            }
            let streams = values(id, kAudioDevicePropertyStreams, kAudioDevicePropertyScopeOutput) ?? []
            if streams.contains(where: { values($0, kAudioStreamPropertyTerminalType)?.first == kAudioStreamTerminalTypeHeadphones }) {
                result.insert(key)
            }
        }
        return result
    }
}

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
    @Published var scanError: String?
    private var profilerInFlight = false
    @Published var autoRefreshDescription: String = "自动刷新未启动"

    var onDeviceEvent: ((BluetoothDeviceEvent) -> Void)?

    private var timer: Timer?
    private var currentAutoRefreshInterval: TimeInterval?
    private var refreshInFlight = false
    private let links = LinkNotifications()
    private let headphoneOutputs = HeadphoneOutputs()
    private var earlyAudioAlerts: [String: Date] = [:]
    private var recentLinks: [String: (connected: Bool, time: Date)] = [:]
    private var needsLinkRefresh = false
    private var recheck: DispatchWorkItem?
    private var recheckAt: Date?
    private let linkDelay: TimeInterval = 0.18
    private let livePollDelay: TimeInterval = 0.55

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

    init(startDiscovery: Bool = true) {
        if startDiscovery { GCController.startWirelessControllerDiscovery(completionHandler: nil) }
    }

    deinit {
        stopAutoRefresh()
        GCController.stopWirelessControllerDiscovery()
    }

    func applyStoredRefreshSettings() {
        let defaults = UserDefaults.standard
        applyAutoRefreshSettings(
            isEnabled: defaults.object(forKey: "autoRefreshEnabled") as? Bool ?? true,
            intervalMs: defaults.object(forKey: "refreshIntervalMs") as? Int ?? 1000,
            deepScanEnabled: defaults.bool(forKey: "deepScanEnabled"),
            deepScanIntervalSec: defaults.object(forKey: "deepScanIntervalSec") as? Int ?? 10
        )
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
        links.onChange = { [weak self] address, connected in
            guard let self, self.timer != nil else { return }
            self.noteLinkChange(address: address, connected: connected)
            self.refreshForLinkChange()
            // 部分设备的 isConnected() 比通知稍晚更新。
            self.scheduleRecheck(at: Date().addingTimeInterval(self.linkDelay))
        }
        links.start()
        headphoneOutputs.onChange = { [weak self] removed, added in
            self?.headphoneOutputsChanged(removed: removed, added: added)
        }
        headphoneOutputs.start()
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
        links.onChange = nil
        links.stop()
        headphoneOutputs.onChange = nil
        headphoneOutputs.stop()
        earlyAudioAlerts.removeAll()
        recentLinks.removeAll()
        pendingConnectionTransitions.removeAll()
        needsLinkRefresh = false
        recheck?.cancel()
        recheck = nil
        recheckAt = nil
    }

    /// 音频提示与蓝牙状态分开。后续链路断开时仍更新设备列表，但同一设备只提示一次。
    func headphoneOutputsChanged(removed: Set<String>, added: Set<String>, at now: Date = Date()) {
        for key in added { earlyAudioAlerts.removeValue(forKey: key) }
        for key in removed {
            guard previousConnectionStates[key] == true, let device = previousDeviceInfo[key],
                  !isContinuityDevice(device), earlyAudioAlerts[key] == nil else { continue }
            earlyAudioAlerts[key] = now
            Logger(subsystem: "com.bysan.BluetoothPopup", category: "HeadphoneOutputs")
                .notice("Headphone audio output removed; presenting early alert")
            onDeviceEvent?(BluetoothDeviceEvent(deviceName: device.name, displayAddress: device.displayAddress,
                                               isConnected: false, timestamp: now, kind: device.kind))
        }
    }

    func noteLinkChange(address: String, connected: Bool, at now: Date = Date()) {
        guard let key = canonicalAddress(address) else { return }
        recentLinks[key] = (connected, now)
        if pendingConnectionTransitions[key]?.targetState != connected {
            pendingConnectionTransitions.removeValue(forKey: key)
        }
    }

    private func refreshForLinkChange() {
        guard timer != nil else { return }
        if refreshInFlight {
            needsLinkRefresh = true
        } else {
            refreshDevices()
        }
    }

    /// 只在状态变化时安排一次复查，多个设备共用最早的截止时间。
    private func scheduleRecheck(at deadline: Date) {
        guard timer != nil else { return }
        if let recheckAt, recheckAt <= deadline { return }
        recheck?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.recheck = nil
            self.recheckAt = nil
            self.refreshForLinkChange()
        }
        recheck = item
        recheckAt = deadline
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0.01, deadline.timeIntervalSinceNow), execute: item)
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

        if shouldRefreshProfiler { startProfilerScan() }
        let cachedProfilerSnapshot = now.timeIntervalSince(lastProfilerRefreshAt) <= max(20, deepScanInterval * 2)
            ? cachedProfilerDevices : []
        let shouldUpdateVisibleText = showRefreshing || now.timeIntervalSince(lastVisibleUpdateAt) >= 1.0

        DispatchQueue.global(qos: .utility).async {
            let profilerDevices = cachedProfilerSnapshot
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
                var live: [String: Bool] = [:]
                for device in ioBluetoothDevices where !self.isContinuityDevice(device) {
                    if let address = self.canonicalAddress(device.address) {
                        live[address] = device.isConnected
                    }
                }
                if self.timer != nil {
                    self.links.watchConnected(Set(live.compactMap { $0.value ? $0.key : nil }))
                }
                self.detectStateChangesAndEmitEvents(cleanDevices, liveStates: live)

                if self.devices != cleanDevices {
                    self.devices = cleanDevices
                }

                if shouldUpdateVisibleText {
                    self.lastUpdateText = updateText
                    self.lastVisibleUpdateAt = Date()
                }

                if showRefreshing && !self.profilerInFlight {
                    self.isRefreshing = false
                }

                self.refreshInFlight = false
                if self.needsLinkRefresh {
                    self.needsLinkRefresh = false
                    self.refreshForLinkChange()
                }
            }
        }
    }

    /// 比较新旧设备状态，并发出连接/断开事件。
    func detectStateChangesAndEmitEvents(
        _ currentDevices: [BluetoothDeviceState],
        observedAt now: Date = Date(),
        liveStates: [String: Bool] = [:]
    ) {
        recentLinks = recentLinks.filter { now.timeIntervalSince($0.value.time) < 1.2 }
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
            let oldConnected = previousConnectionStates[key] ?? false
            let newConnected = device.isConnected

            if previousConnectionStates[key] == nil {
                // 初始快照已建立；运行中新连接的设备也需要经过确认后弹窗。
                previousConnectionStates[key] = false
                previousDeviceInfo[key] = device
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
                observedAt: now,
                confirmedByLiveRead: liveStates[key] == newConnected
            )
        }

        // 使用快照遍历，因为确认状态时会更新 previousConnectionStates。
        for (key, oldConnected) in Array(previousConnectionStates) {
            if !oldConnected && currentStates[key] == nil {
                pendingConnectionTransitions.removeValue(forKey: key)
            }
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
        observedAt: Date,
        confirmedByLiveRead: Bool = false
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
        // 实时读数与系统通知一致时快速确认。仅缓存、暂时消失等情况保留原来的防抖。
        let delay: TimeInterval
        if confirmedByLiveRead {
            delay = recentLinks[key]?.connected == newConnected ? linkDelay : livePollDelay
        } else {
            delay = connectionConfirmationDuration
        }
        let deadline = pending.firstObservedAt.addingTimeInterval(delay)
        let hasLastedLongEnough = observedAt >= deadline

        guard hasEnoughObservations && hasLastedLongEnough else {
            pendingConnectionTransitions[key] = pending
            scheduleRecheck(at: deadline)
            return
        }

        recentLinks.removeValue(forKey: key)
        previousConnectionStates[key] = newConnected
        previousDeviceInfo[key] = device
        pendingConnectionTransitions.removeValue(forKey: key)

        if let earlier = earlyAudioAlerts.removeValue(forKey: key),
           !newConnected, observedAt.timeIntervalSince(earlier) < 12 {
            Logger(subsystem: "com.bysan.BluetoothPopup", category: "HeadphoneOutputs")
                .notice("Bluetooth link closed; skipped duplicate alert")
            return
        }

        let event = BluetoothDeviceEvent(
            deviceName: device.name,
            displayAddress: device.displayAddress,
            isConnected: newConnected,
            timestamp: observedAt,
            kind: device.kind
        )

        let elapsed = Int(observedAt.timeIntervalSince(pending.firstObservedAt) * 1000)
        Logger(subsystem: "com.bysan.BluetoothPopup", category: "LinkMonitor")
            .notice("Transition confirmed from first observation in \(elapsed, privacy: .public) ms")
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
        if isVirtualAddress(device.address) { return device.address }
        if looksLikeRealBluetoothAddress(device.address) {
            return canonicalAddress(device.address) ?? device.address.lowercased()
        }

        return normalizedDeviceName(device.name)
    }

    /// 深度扫描独立执行，不阻塞高频连接检测；每次最多一个进程。
    private func startProfilerScan() {
        guard !profilerInFlight else { return }
        profilerInFlight = true
        DispatchQueue.global(qos: .utility).async {
            let result = Result { try self.readDevicesFromSystemProfiler() }
            DispatchQueue.main.async {
                self.lastProfilerRefreshAt = Date()
                self.profilerInFlight = false
                self.isRefreshing = false
                switch result {
                case .success(let devices):
                    self.cachedProfilerDevices = devices
                    self.scanError = nil
                case .failure(let error):
                    self.cachedProfilerDevices = []
                    self.scanError = error.localizedDescription
                }
                self.refreshDevices()
            }
        }
    }

    /// 通过 system_profiler 读取蓝牙设备。
    private func readDevicesFromSystemProfiler() throws -> [BluetoothDeviceState] {
        let data = try ProcessRunner.run(
            executable: URL(fileURLWithPath: "/usr/sbin/system_profiler"),
            arguments: ["-json", "SPBluetoothDataType", "-timeout", "6"]
        )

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
            throw error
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
            isConnected: connected,
            kind: .from(profiler: dict["device_minorType"] as? String)
        )

        if let oldState = devicesByID[finalAddress] {
            let mergedState = BluetoothDeviceState(
                id: finalAddress,
                name: chooseBetterDeviceName(oldState.name, newState.name),
                address: finalAddress,
                isConnected: oldState.isConnected || newState.isConnected,
                kind: newState.kind ?? oldState.kind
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
                isConnected: connected,
                kind: .from(classOfDevice: device.classOfDevice)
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

            let id = "gamecontroller:\(ObjectIdentifier(controller))"

            let state = BluetoothDeviceState(
                id: id,
                name: name,
                address: id,
                isConnected: true,
                kind: .controller
            )

            result.append(state)
        }

        return result
    }

    /// 合并多个来源的设备列表。
    func mergeDeviceSources(_ sources: [[BluetoothDeviceState]]) -> [BluetoothDeviceState] {
        var mergedDevices: [BluetoothDeviceState] = []

        for source in sources {
            for device in source {
                guard isUsefulDeviceName(device.name) else {
                    continue
                }

                let newNameKey = normalizedDeviceName(device.name)

                if let existingIndex = mergedDevices.firstIndex(where: { existing in
                    let existingNameKey = normalizedDeviceName(existing.name)

                    if isVirtualAddress(existing.address) && isVirtualAddress(device.address) {
                        return existing.address == device.address
                    }
                    if let first = canonicalAddress(existing.address), let second = canonicalAddress(device.address) {
                        return first == second
                    }
                    return existing.address == device.address ||
                        existingNameKey == newNameKey ||
                        namesLookLikeSameDevice(existing.name, device.name)
                }) {
                    let old = mergedDevices[existingIndex]

                    let mergedName = chooseBetterDeviceName(old.name, device.name)
                    let mergedAddress = chooseBetterAddress(old.address, device.address)
                    // 来源按 profiler → IOBluetooth → GameController 排列；实时状态覆盖缓存。
                    let mergedConnected = device.isConnected

                    mergedDevices[existingIndex] = BluetoothDeviceState(
                        id: mergedAddress,
                        name: mergedName,
                        address: mergedAddress,
                        isConnected: mergedConnected,
                        kind: device.kind ?? old.kind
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
            if lower == badName || (badName.hasPrefix("apple internal") && lower.contains(badName)) {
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
        canonicalAddress(value) != nil
    }

    private func canonicalAddress(_ value: String) -> String? {
        let lower = value.lowercased().replacingOccurrences(of: ":", with: "-")
        let parts = lower.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 6, parts.allSatisfy({ $0.count == 2 && $0.allSatisfy { $0.isASCII && $0.isHexDigit } }) else { return nil }
        return lower
    }

    /// 判断是否是虚拟地址。
    private func isVirtualAddress(_ value: String) -> Bool {
        let lower = value.lowercased()

        return lower.hasPrefix("gamecontroller:")
    }
}
// =========== newADD end ========
