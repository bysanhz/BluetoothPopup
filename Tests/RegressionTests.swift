import Foundation
import AppKit
import SwiftUI
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import ServiceManagement

final class FakeLoginItemService: LoginItemService {
    var status: SMAppService.Status = .notRegistered
    var registerCount = 0
    var unregisterCount = 0
    var shouldFail = false
    func register() throws {
        registerCount += 1
        if shouldFail { throw NSError(domain: "test", code: 1) }
        status = .enabled
    }
    func unregister() throws { unregisterCount += 1; status = .notRegistered }
}

@main
struct RegressionTests {
    @MainActor static func main() throws {
        var checks = 0
        func check(_ condition: @autoclosure () -> Bool, _ message: String) {
            precondition(condition(), message)
            checks += 1
        }
        let frame = CGRect(x: -1440, y: 25, width: 1440, height: 875)
        let size = CGSize(width: 320, height: 100)
        for corner in ToastCorner.allCases {
            let point = corner.origin(in: frame, size: size)
            let rect = CGRect(origin: point, size: size)
            check(frame.contains(rect), "toast must stay on the selected display")
            check((corner == .topLeft || corner == .bottomLeft) ? rect.minX == -1426 : rect.maxX == -14, "horizontal margin")
            check((corner == .topLeft || corner == .topRight) ? rect.maxY == 886 : rect.minY == 39, "vertical margin")
        }
        check(ToastCorner.duration(0) == 2.4 && ToastCorner.duration(.nan) == 2.4, "default toast duration")
        check(ToastCorner.duration(30) == 15 && ToastCorner.duration(0.1) == 1, "duration limits")
        check(ToastLayout.toastHeight(from: 56, fontSize: 32, showAddress: true) >= 118, "large text fits minimum canvas")
        check(DeviceIcon.symbol(for: "MX Master 3S") == "computermouse", "mouse icon")
        check(DeviceIcon.symbol(for: "AirPods Pro") == "airpodspro", "headphone icon")
        check(DeviceIcon.symbol(for: "Magic Keyboard") == "keyboard", "keyboard icon")
        check(DeviceIcon.symbol(for: "SoundLink Mini") == "hifispeaker", "speaker icon")
        var first = ToastStyle.standard(connected: true)
        first.path = "/example/sample.gif"
        first.x = -16
        first.scale = 1.5
        let second = ToastStyle.standard(connected: false).copyingAppearance(from: first)
        check(second.slogan == "已断开" && second.path == first.path && second.scale == first.scale &&
              second.x == first.x && second.color == first.color, "copy style without losing the target message")
        let theme = ToastTheme(name: "耳机", connected: first, disconnected: second)
        let library = try JSONEncoder().encode([theme])
        let undo = try JSONEncoder().encode(theme)
        let restored = try JSONDecoder().decode([ToastTheme].self, from: library)
        check(restored == [theme], "presets round-trip both styles")
        check(!ToastTheme.canRemove(path: first.path, active: [], library: library, undo: Data()), "presets retain shared GIF")
        check(!ToastTheme.canRemove(path: first.path, active: [], library: Data(), undo: undo), "undo retains shared GIF")
        check(!ToastTheme.canRemove(path: first.path, active: [first.path], library: Data(), undo: Data()), "active image is retained")
        check(!ToastTheme.canRemove(path: first.path, active: [], library: Data([1]), undo: Data()), "corrupt metadata preserves images")
        check(ToastTheme.canRemove(path: first.path, active: [], library: Data(), undo: Data()), "unused image can be released")

        let service = FakeLoginItemService()
        let login = LoginItemManager(service: service)
        check(!login.isRegistered && service.registerCount == 0, "startup must never opt user in")
        login.setEnabled(true)
        check(login.isRegistered && service.registerCount == 1, "user enable must register")
        login.setEnabled(true)
        check(service.registerCount == 1, "already-enabled service must not re-register")
        service.status = .requiresApproval
        login.refresh()
        check(login.needsApproval && service.registerCount == 1, "external revocation must be respected")
        login.setEnabled(false)
        check(!login.isRegistered && service.unregisterCount == 1, "user disable must unregister")
        login.setEnabled(false)
        check(service.unregisterCount == 1, "already-disabled service must not unregister again")
        service.shouldFail = true
        login.setEnabled(true)
        check(login.errorMessage != nil && !login.isRegistered, "register failure must remain off and visible")

        let monitor = BluetoothMonitor(startDiscovery: false)
        func device(_ address: String, _ connected: Bool, name: String = "Test Headphones") -> BluetoothDeviceState {
            BluetoothDeviceState(id: address, name: name, address: address, isConnected: connected)
        }
        let a = "aa-bb-cc-dd-ee-01", b = "aa-bb-cc-dd-ee-02"
        let merged = monitor.mergeDeviceSources([[device(a, true)], [device(a, false)]])
        check(merged.count == 1 && !merged[0].isConnected, "stale profiler must not override live disconnect")
        check(monitor.mergeDeviceSources([[device(a, true), device(b, false)]]).count == 2,
              "same-name devices with different addresses must stay separate")
        check(monitor.mergeDeviceSources([[device(a, true)], [device("AA:BB:CC:DD:EE:01", false)]]).count == 1,
              "colon/hyphen and case should normalize")
        check(monitor.mergeDeviceSources([[device(a, true, name: "Bluetooth Headphones")]]).count == 1,
              "valid generic Bluetooth device names must be retained")
        var events: [BluetoothDeviceEvent] = []
        monitor.onDeviceEvent = { events.append($0) }
        let t = Date(timeIntervalSince1970: 1000)
        monitor.detectStateChangesAndEmitEvents([device(a, false)], observedAt: t)
        check(events.isEmpty, "startup must only establish baseline")
        monitor.detectStateChangesAndEmitEvents([device(a, true)], observedAt: t.addingTimeInterval(1))
        monitor.detectStateChangesAndEmitEvents([device(a, false)], observedAt: t.addingTimeInterval(1.5))
        check(events.isEmpty, "short false transition must not emit")
        monitor.detectStateChangesAndEmitEvents([device(a, true)], observedAt: t.addingTimeInterval(2))
        monitor.detectStateChangesAndEmitEvents([device(a, true)], observedAt: t.addingTimeInterval(3.3))
        check(events.count == 1 && events[0].isConnected, "stable connect should emit once")
        monitor.detectStateChangesAndEmitEvents([], observedAt: t.addingTimeInterval(4))
        monitor.detectStateChangesAndEmitEvents([], observedAt: t.addingTimeInterval(5.3))
        check(events.count == 2 && !events[1].isConnected, "disappeared device should emit disconnect")
        monitor.detectStateChangesAndEmitEvents([], observedAt: t.addingTimeInterval(7))
        check(events.count == 2, "unchanged state should not repeat events")
        monitor.detectStateChangesAndEmitEvents([device(b, true)], observedAt: t.addingTimeInterval(8))
        check(events.count == 2, "newly discovered connect still needs debounce")
        monitor.detectStateChangesAndEmitEvents([device(b, true)], observedAt: t.addingTimeInterval(9.3))
        check(events.count == 3 && events[2].isConnected, "new device connected after startup must emit")

        // 系统通知是复查线索，不应单独发出弹窗。用模拟时间测试，无需切换真实设备。
        let fast = BluetoothMonitor(startDiscovery: false)
        var transitions: [Bool] = []
        fast.onDeviceEvent = { transitions.append($0.isConnected) }
        func sample(_ up: Bool, _ seconds: Double, live: Bool = true) {
            fast.detectStateChangesAndEmitEvents([device(a, up)], observedAt: t.addingTimeInterval(seconds),
                                                 liveStates: live ? [a: up] : [:])
        }
        func signal(_ up: Bool, _ seconds: Double) {
            fast.noteLinkChange(address: "AA:BB:CC:DD:EE:01", connected: up, at: t.addingTimeInterval(seconds))
        }
        sample(false, 0)
        signal(true, 1)
        sample(false, 1.01)
        sample(true, 1.04)
        sample(true, 1.18)
        check(transitions.isEmpty, "late live state must be confirmed before the popup")
        sample(true, 1.23)
        check(transitions == [true], "confirmed link should not wait for the full poll interval")
        signal(true, 1.25)
        sample(true, 1.5)
        check(transitions == [true], "duplicate notifications must not repeat an event")
        signal(false, 2)
        sample(false, 2.01)
        signal(true, 2.06)
        sample(true, 2.07)
        check(transitions == [true], "a brief disconnect should not emit a pair of alerts")
        signal(false, 3)
        sample(false, 3.01)
        sample(false, 3.20)
        check(transitions == [true, false], "confirmed disconnect should be fast")
        sample(true, 5)
        sample(true, 5.4)
        check(transitions.count == 2, "unannounced polling changes require a longer confirmation")
        sample(true, 5.56)
        check(transitions == [true, false, true], "live polling must work when there is no system signal")
        signal(false, 6)
        sample(false, 6.01, live: false)
        sample(false, 6.60, live: false)
        check(transitions.count == 3, "cached observations must not use the fast path")
        sample(false, 7.22, live: false)
        check(transitions.count == 4, "cached observations keep their original confirmation delay")

        let headphones = BluetoothDeviceKind.from(classOfDevice: 0x240418)
        let headset = BluetoothDeviceKind.from(classOfDevice: 0x240404)
        check(headphones == .headphones && headset == .headphones, "both headphone and headset device classes")
        check(DeviceIcon.symbol(for: "HUAWEI FreeClip 2", kind: headphones) == "earbuds", "ear clips use earbud symbol")
        check(DeviceIcon.symbol(for: "HUAWEI FreeBuds 7i", kind: headphones) == "earbuds", "FreeBuds use earbud symbol")
        check(DeviceIcon.symbol(for: "QCY H3", kind: headset) == "headphones", "QCY headset")
        check(DeviceIcon.symbol(for: "Unknown", kind: headset) == "headphones", "renamed headset")
        check(DeviceIcon.symbol(for: "FreeClip 2") == "earbuds" && DeviceIcon.symbol(for: "QCY H3") == "headphones", "fallback when category is missing")
        check(DeviceIcon.symbol(for: "EK810 BT KB 5.0") == "keyboard" && DeviceIcon.symbol(for: "AULA-SC580SE") == "computermouse", "BLE keyboard and mouse fallback")
        check(BluetoothDeviceKind.from(classOfDevice: 0x2508) == .controller, "gamepad class")
        check(DeviceIcon.symbol(for: "Bose", kind: .from(classOfDevice: 0x240414)) == "hifispeaker", "speaker class wins over brand guess")
        check(BluetoothDeviceKind.from(classOfDevice: 0) == nil, "unknown class stays unassigned")
        let typed = BluetoothMonitor(startDiscovery: false)
        let saved = BluetoothDeviceState(id: a, name: "My Device", address: a, isConnected: false, kind: .from(profiler: "Headset"))
        let live = BluetoothDeviceState(id: a, name: "My Device", address: a, isConnected: true)
        let combined = typed.mergeDeviceSources([[saved], [live]])
        check(combined.count == 1 && combined[0].isConnected && combined[0].symbolName == "headphones", "merge keeps type and live state")
        var typedEvents: [BluetoothDeviceEvent] = []
        typed.onDeviceEvent = { typedEvents.append($0) }
        typed.detectStateChangesAndEmitEvents([saved], observedAt: t)
        typed.detectStateChangesAndEmitEvents(combined, observedAt: t.addingTimeInterval(1))
        typed.detectStateChangesAndEmitEvents(combined, observedAt: t.addingTimeInterval(2.5))
        typed.headphoneOutputsChanged(removed: [a], added: [], at: t.addingTimeInterval(3))
        check(typedEvents.map(\.symbolName) == ["headphones", "headphones"], "connect and early disconnect retain the same device type")

        let firstDevice = BluetoothDeviceState(id: a, name: "FreeClip", address: a, isConnected: true, kind: .headphones)
        let otherDevice = BluetoothDeviceState(id: b, name: "FreeClip", address: b, isConnected: true, kind: .headphones)
        let firstTarget = DeviceToastTarget(firstDevice)
        let otherTarget = DeviceToastTarget(otherDevice)
        let renamed = DeviceToastTarget(BluetoothDeviceState(id: a, name: "改名后的耳机",
                                                             address: "AA:BB:CC:DD:EE:01", isConnected: false))
        var custom = DeviceToastLibrary()
        let on = DeviceToastContent(slogan: "戴上耳机", path: "/unavailable/image.gif")
        let off = DeviceToastContent(slogan: "耳机已收好")
        custom.set(on, for: firstTarget, connected: true)
        custom.set(off, for: firstTarget, connected: false)
        check(custom.content(for: firstTarget.preview(connected: true)) == on, "connection override")
        check(custom.content(for: renamed.preview(connected: false)) == off, "renaming and address case do not change device identity")
        check(custom.content(for: otherTarget.preview(connected: true)).isEmpty, "different devices with identical names must stay separate")
        check(custom.targets(devices: [otherDevice], selected: nil).map(\.id) == [otherTarget.id, firstTarget.id], "saved disconnected targets remain selectable")
        check(custom.targets(devices: [firstDevice, otherDevice], selected: nil).count == 2, "do not duplicate saved devices")
        check(on.media(global: "default.gif") == "default.gif", "missing device image uses global media")
        check(on.text(global: "default", fallback: "fallback") == "戴上耳机", "local text takes priority")
        check(DeviceToastContent(slogan: "  ").text(global: "default", fallback: "fallback") == "default", "blank override uses global slogan")
        check(DeviceToastContent().text(global: " ", fallback: "已断开") == "已断开", "empty global uses standard text")
        let encoded = try JSONEncoder().encode(custom)
        let decoded = try DeviceToastLibrary.read(encoded)
        check(decoded == custom, "paired device overrides survive relaunch")
        check(!ToastTheme.canRemove(path: on.path, active: [], library: Data(), undo: Data(), deviceData: encoded), "device media is protected")
        check(!ToastTheme.canRemove(path: on.path, active: [], library: Data(), undo: Data(), deviceData: Data([0xff])), "corrupt device metadata protects media")
        custom.set(.init(), for: firstTarget, connected: true)
        check(custom.content(for: firstTarget.preview(connected: false)) == off && !custom.uses(on.path), "reset one event without touching the other")
        custom.set(.init(), for: firstTarget, connected: false)
        check(custom.entries.isEmpty, "fully reset device leaves no empty entry")
        let sample = BluetoothDeviceEvent.sample(connected: true)
        let sampleTarget = DeviceToastTarget(BluetoothDeviceState(id: "demo", name: sample.deviceName, address: sample.displayAddress, isConnected: true))
        custom.set(on, for: sampleTarget, connected: true)
        check(custom.content(for: sample).isEmpty, "global preview cannot inherit a real device override")
        let alertMonitor = BluetoothMonitor(startDiscovery: false)
        var received = [DeviceToastContent]()
        alertMonitor.onDeviceEvent = { received.append(decoded.content(for: $0)) }
        alertMonitor.detectStateChangesAndEmitEvents([firstDevice], observedAt: t)
        alertMonitor.headphoneOutputsChanged(removed: [a], added: [], at: t.addingTimeInterval(1))
        alertMonitor.detectStateChangesAndEmitEvents([], observedAt: t.addingTimeInterval(5))
        alertMonitor.detectStateChangesAndEmitEvents([], observedAt: t.addingTimeInterval(7))
        check(received == [off], "early disconnect uses custom text once")

        let audio = BluetoothMonitor(startDiscovery: false)
        var notifications: [BluetoothDeviceEvent] = []
        audio.onDeviceEvent = { notifications.append($0) }
        let both = [device(a, true), device(b, true)]
        audio.detectStateChangesAndEmitEvents(both, observedAt: t)
        audio.headphoneOutputsChanged(removed: [], added: [a], at: t)
        audio.headphoneOutputsChanged(removed: [], added: [], at: t)
        audio.headphoneOutputsChanged(removed: ["unknown"], added: [], at: t)
        check(notifications.isEmpty, "startup, output selection and unrelated devices should not alert")
        audio.headphoneOutputsChanged(removed: [a], added: [], at: t.addingTimeInterval(1))
        check(notifications.count == 1 && !notifications[0].isConnected &&
              notifications[0].defaultStateText == "已断开", "headphone removal should show the normal disconnect before link loss")
        audio.headphoneOutputsChanged(removed: [a], added: [], at: t.addingTimeInterval(1.1))
        audio.detectStateChangesAndEmitEvents(both, observedAt: t.addingTimeInterval(2))
        check(notifications.count == 1, "headphone removal should not toggle the Bluetooth state")
        let down = [device(a, false), device(b, false)]
        audio.detectStateChangesAndEmitEvents(down, observedAt: t.addingTimeInterval(5))
        audio.detectStateChangesAndEmitEvents(down, observedAt: t.addingTimeInterval(6.3))
        check(notifications.count == 2 && notifications.last?.displayAddress == b &&
              notifications.last?.isConnected == false, "only the matching disconnect should be suppressed")
        audio.headphoneOutputsChanged(removed: [b], added: [], at: t.addingTimeInterval(6.4))
        check(notifications.count == 2, "link-first disconnect should not be repeated by Core Audio")
        audio.detectStateChangesAndEmitEvents([device(a, true)], observedAt: t.addingTimeInterval(7))
        audio.detectStateChangesAndEmitEvents([device(a, true)], observedAt: t.addingTimeInterval(8.3))
        check(notifications.count == 3 && notifications.last?.isConnected == true, "reconnection should still alert")
        audio.headphoneOutputsChanged(removed: [a], added: [], at: t.addingTimeInterval(10))
        audio.headphoneOutputsChanged(removed: [], added: [a], at: t.addingTimeInterval(11))
        audio.headphoneOutputsChanged(removed: [a], added: [], at: t.addingTimeInterval(12))
        check(notifications.count == 5, "restored audio must allow the next removal to alert")
        audio.detectStateChangesAndEmitEvents([], observedAt: t.addingTimeInterval(29))
        audio.detectStateChangesAndEmitEvents([], observedAt: t.addingTimeInterval(31))
        check(notifications.count == 6 && notifications.last?.isConnected == false, "expired alerts cannot hide unrelated later disconnects")

        let data = try ProcessRunner.run(executable: URL(fileURLWithPath: "/usr/bin/head"),
            arguments: ["-c", "131072", "/dev/zero"], timeout: 2)
        check(data.count == 131072, "large output must not deadlock")
        let started = ProcessInfo.processInfo.systemUptime
        do {
            _ = try ProcessRunner.run(executable: URL(fileURLWithPath: "/bin/sleep"), arguments: ["5"], timeout: 0.2)
            preconditionFailure("timeout must fail")
        } catch { check(ProcessInfo.processInfo.systemUptime - started < 2, "timeout must be bounded") }
        do {
            _ = try ProcessRunner.run(executable: URL(fileURLWithPath: "/usr/bin/head"),
                arguments: ["-c", "131072", "/dev/zero"], maximumBytes: 1000)
            preconditionFailure("oversized output must fail")
        } catch { checks += 1 }

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let root = folder.appendingPathComponent("owned")
        let source = folder.appendingPathComponent("source.png")
        let context = CGContext(data: nil, width: 600, height: 600, bitsPerComponent: 8, bytesPerRow: 2400,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let destination = CGImageDestinationCreateWithURL(source as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, context.makeImage()!, nil)
        check(CGImageDestinationFinalize(destination), "fixture should be valid")
        let imported = try MediaStore.importImage(from: source, prefix: "toast_connect_media", into: root)
        check(FileManager.default.fileExists(atPath: imported.path), "valid import should copy")
        let suite = UUID().uuidString
        let prefs = UserDefaults(suiteName: suite)!
        defer { prefs.removePersistentDomain(forName: suite) }
        prefs.set(source.path, forKey: "toastConnectMediaPath")
        prefs.set(120, forKey: "toastConnectMediaWidth")
        prefs.set(80, forKey: "toastConnectMediaHeight")
        prefs.set(0.2, forKey: "toastConnectMediaScale")
        ToastLayout.migrateMediaScales(in: prefs)
        check(prefs.double(forKey: "toastConnectMediaScale") == 1, "old minimum must fit a large GIF")
        prefs.set(0.8, forKey: "toastConnectMediaScale")
        ToastLayout.migrateMediaScales(in: prefs)
        check(prefs.double(forKey: "toastConnectMediaScale") == 0.8, "scale migration runs only once")
        check(ToastLayout.convertedMediaScale(0.3, path: source.path, width: 160, height: 160) == 1.125,
              "keep existing manual zoom when possible")

        // Exercise the actual AppKit layout. A SwiftUI frame alone used to leave the image at 600×600.
        _ = NSApplication.shared
        func findImage(_ view: NSView) -> WindowAwareImageView? {
            if let image = view as? WindowAwareImageView { return image }
            return view.subviews.compactMap(findImage).first
        }
        for scale in [0.2, 1.0, 1.5] {
            let host = NSHostingView(rootView: ScaledMediaCanvasView(
                filePath: source.path, hasMedia: true, tint: .blue, shouldAnimate: scale != 1,
                widthRaw: 120, heightRaw: 80, scaleRaw: scale, offsetXRaw: 0, offsetYRaw: 0,
                placeholderSystemImage: "photo"))
            let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 120, height: 80),
                                  styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = host
            window.layoutIfNeeded()
            host.layoutSubtreeIfNeeded()
            guard let image = findImage(host) else { preconditionFailure("missing media view") }
            let rect = image.convert(image.bounds, to: host)
            check(image.image != nil && image.imageScaling == .scaleProportionallyUpOrDown,
                  "custom media loads and retains its aspect ratio")
            check(rect.width == 120 * scale && rect.height == 80 * scale && rect.midX == 60 && rect.midY == 40,
                  "the canvas controls the centered size at every zoom")
        }
        let invalid = folder.appendingPathComponent("invalid.png")
        try Data("not an image".utf8).write(to: invalid)
        do {
            _ = try MediaStore.importImage(from: invalid, prefix: "toast_connect_media", into: root)
            preconditionFailure("invalid image must fail")
        } catch { check(FileManager.default.fileExists(atPath: imported.path), "failed import must preserve old media") }
        let remainingFiles = try FileManager.default.contentsOfDirectory(atPath: root.path)
        check(remainingFiles.count == 1, "failed import must leave no orphan")
        try MediaStore.removeOwnedImage(at: source.path, in: root)
        check(FileManager.default.fileExists(atPath: source.path), "must never delete source outside app media directory")
        let link = root.appendingPathComponent("toast_connect_media_00000000-0000-0000-0000-000000000000.png")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: source)
        try MediaStore.removeOwnedImage(at: link.path, in: root)
        check(FileManager.default.fileExists(atPath: source.path), "must never follow symlink to delete target")
        try MediaStore.removeOwnedImage(at: imported.path, in: root)
        check(!FileManager.default.fileExists(atPath: imported.path), "should delete owned unused media")
        print("PASS: \(checks) regression checks")
    }
}
