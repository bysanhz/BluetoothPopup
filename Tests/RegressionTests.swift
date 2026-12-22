import Foundation

@main
struct RegressionTests {
    @MainActor static func main() throws {
        var checks = 0
        func check(_ condition: @autoclosure () -> Bool, _ message: String) {
            precondition(condition(), message)
            checks += 1
        }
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

        print("PASS: \(checks) regression checks")
    }
}
