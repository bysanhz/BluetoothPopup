import Foundation

/// 有蓝牙地址时不依赖设备名。部分 GameController 和扫描记录只有名称。
struct DeviceToastTarget: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let address: String
    let kind: BluetoothDeviceKind?

    static func key(address: String, name: String) -> String {
        let normalized = address.lowercased().replacingOccurrences(of: ":", with: "-")
        let bytes = normalized.split(separator: "-", omittingEmptySubsequences: false)
        if bytes.count == 6 && bytes.allSatisfy({ $0.count == 2 && $0.allSatisfy { $0.isASCII && $0.isHexDigit } }) {
            return normalized
        }
        return "name:" + name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    init(_ device: BluetoothDeviceState) {
        id = Self.key(address: device.displayAddress, name: device.name)
        name = device.name
        address = device.displayAddress
        kind = device.kind
    }

    func preview(connected: Bool) -> BluetoothDeviceEvent {
        BluetoothDeviceEvent(deviceName: name, displayAddress: address, isConnected: connected, timestamp: Date(), kind: kind)
    }
}

struct DeviceToastContent: Codable, Equatable {
    var slogan = ""
    var path = ""
    var isEmpty: Bool { slogan.isEmpty && path.isEmpty }

    func text(global: String, fallback: String) -> String {
        for value in [slogan, global] {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        return fallback
    }

    func media(global: String) -> String {
        guard !path.isEmpty, FileManager.default.isReadableFile(atPath: path) else { return global }
        return path
    }
}

struct DeviceToastLibrary: Codable, Equatable {
    static let storageKey = "deviceToastLibrary.v1"

    struct Entry: Codable, Equatable {
        var target: DeviceToastTarget
        var connected = DeviceToastContent()
        var disconnected = DeviceToastContent()
    }

    private(set) var entries: [String: Entry] = [:]

    static func read(_ data: Data) throws -> Self {
        data.isEmpty ? Self() : try JSONDecoder().decode(Self.self, from: data)
    }

    func content(for id: String, connected: Bool) -> DeviceToastContent {
        guard let entry = entries[id] else { return .init() }
        return connected ? entry.connected : entry.disconnected
    }

    func content(for event: BluetoothDeviceEvent) -> DeviceToastContent {
        guard !event.globalPreview else { return .init() }
        let id = DeviceToastTarget.key(address: event.displayAddress, name: event.deviceName)
        return content(for: id, connected: event.isConnected)
    }

    mutating func set(_ content: DeviceToastContent, for target: DeviceToastTarget, connected: Bool) {
        var entry = entries[target.id] ?? Entry(target: target)
        entry.target = target
        if connected { entry.connected = content } else { entry.disconnected = content }
        entries[target.id] = entry.connected.isEmpty && entry.disconnected.isEmpty ? nil : entry
    }

    func uses(_ path: String) -> Bool {
        entries.values.contains { $0.connected.path == path || $0.disconnected.path == path }
    }

    func targets(devices: [BluetoothDeviceState], selected: DeviceToastTarget?) -> [DeviceToastTarget] {
        var byID = entries.mapValues(\.target)
        if let selected { byID[selected.id] = selected }
        for device in devices {
            let target = DeviceToastTarget(device)
            byID[target.id] = target
        }
        let connected = Set(devices.filter(\.isConnected).map { DeviceToastTarget($0).id })
        return byID.values.sorted { a, b in
            if connected.contains(a.id) != connected.contains(b.id) { return connected.contains(a.id) }
            if a.name == b.name { return a.id < b.id }
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
    }
}
