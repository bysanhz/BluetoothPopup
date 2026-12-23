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
//  8. 默认高频刷新只使用 IOBluetooth / GameController，避免 system_profiler 导致卡顿。
//  9. 如需补全蓝牙系统信息，可打开“深度扫描”，深度扫描会按设定秒数低频调用 system_profiler。
//  10. 菜单设置区可选择是否播放 GIF；关闭时只显示静态预览。
//  11. 右上角真实弹窗会播放 GIF。
//  12. 真实弹窗播放 GIF 时会创建新的 NSImage，避免和菜单预览共用动画状态导致跳帧。
//  13. 连接素材和断开素材可分别调节宽度、高度、缩放因子、中心 X 偏移、中心 Y 偏移。
//  14. 宽度、高度、缩放、中心 X、中心 Y 支持滑块调节，也支持数字输入。
//  15. 数字输入框只有按 Enter 后才提交生效。
//  16. 点击“更换图片/GIF”后，文件选择器作为独立面板弹出，不依赖 MenuBarExtra 的 sheet。
//  17. 用户可分别自定义连接弹窗/断开弹窗的标题颜色、标语、字体和字号。
//  18. 颜色选择使用独立置顶窗口，支持取消、恢复系统默认、应用。
//  19. 字体选择使用独立置顶窗口，支持取消、恢复系统默认、应用。
//  20. 字体“应用上次”会分别在连接区/断开区内恢复切换前的字体。
//  21. 颜色“应用上次”会分别在连接区/断开区内恢复切换前的颜色。
//  22. 弹窗里的标语、设备名、地址会统一使用用户自定义颜色和字体。
//  23. 菜单栏设备列表不受自定义标语影响，只显示真实连接状态。
//  24. 检测到设备连接时，弹窗显示连接标语、连接颜色和连接素材；检测到设备断开时，弹窗显示断开标语、断开颜色和断开素材。
//

import SwiftUI
import AppKit
import Combine


@main
struct BluetoothPopupApp: App {
    @NSApplicationDelegateAdaptor(BluetoothPopupDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra("蓝牙弹窗", systemImage: "dot.radiowaves.left.and.right") {
            BluetoothMenuContentView(monitor: delegate.monitor)
        }
        .menuBarExtraStyle(.window)
    }
}

/// 后台生命周期独立于菜单，登录启动后无需打开设置即可检测设备。
final class BluetoothPopupDelegate: NSObject, NSApplicationDelegate {
    let monitor = BluetoothMonitor()
    private var settingsObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let defaults = UserDefaults.standard
        // 旧版没有 bundle identifier，设置曾保存在可执行文件名对应的域。
        if !defaults.bool(forKey: "didMigrateLegacyDefaults") {
            if let legacy = defaults.persistentDomain(forName: "BluetoothPopup") {
                for (key, value) in legacy where defaults.object(forKey: key) == nil {
                    defaults.set(value, forKey: key)
                }
            }
            defaults.set(true, forKey: "didMigrateLegacyDefaults")
        }
        ToastLayout.migrateMediaScales(in: defaults)
        defaults.register(defaults: [
            "autoRefreshEnabled": true, "refreshIntervalMs": 1000,
            "deepScanEnabled": false, "deepScanIntervalSec": 10
        ])
        monitor.onDeviceEvent = { event in
            FloatingToastWindowManager.shared.show(event: event)
        }
        monitor.applyStoredRefreshSettings()
        if !defaults.bool(forKey: "autoRefreshEnabled") {
            monitor.refreshDevices()
        }
        settingsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: defaults, queue: .main
        ) { [weak self] _ in
            self?.monitor.applyStoredRefreshSettings()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stopAutoRefresh()
        if let settingsObserver { NotificationCenter.default.removeObserver(settingsObserver) }
    }
}
