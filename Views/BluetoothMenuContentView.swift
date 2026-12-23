import SwiftUI
import AppKit
import Foundation
import Combine

/// 菜单关闭后 SwiftUI 仍保留视图。只转发可见时的变化，重新显示时读取最新快照。
private final class MenuUpdates: ObservableObject {
    let objectWillChange = ObservableObjectPublisher()
    weak var window: NSWindow?

    func refreshIfVisible() {
        if window?.occlusionState.contains(.visible) == true {
            objectWillChange.send()
        }
    }
}

private struct MenuWindowReader: NSViewRepresentable {
    let updates: MenuUpdates

    final class Reader: NSView {
        weak var updates: MenuUpdates?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            updates?.window = window
        }
    }

    func makeNSView(context: Context) -> Reader {
        let reader = Reader()
        reader.updates = updates
        return reader
    }

    func updateNSView(_ nsView: Reader, context: Context) {}
}


struct BluetoothMenuContentView: View {
    let monitor: BluetoothMonitor
    @StateObject private var menuUpdates = MenuUpdates()
    @State private var expanded = false
    @AppStorage("autoRefreshEnabled") private var autoRefresh = true

    var body: some View {
        let online = monitor.devices.filter(\.isConnected)
        let offline = monitor.devices.filter { !$0.isConnected }
        let rows = online + (expanded ? offline : [])
        let available = max(104, (NSScreen.main?.visibleFrame.height ?? 700) - 275)
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Text("蓝牙设备").font(.system(size: 17, weight: .semibold))
                Spacer()
                Button { monitor.refreshDevices(forceDeepScan: true, showRefreshing: true) } label: {
                    Image(systemName: "arrow.clockwise")
                }.keyboardShortcut("r").disabled(monitor.isRefreshing).help("刷新设备并补全信息")
                Menu {
                    Button("测试连接弹窗") { preview(true) }
                    Button("测试断开弹窗") { preview(false) }
                    Divider()
                    Button("退出蓝牙弹窗助手") { NSApp.terminate(nil) }.keyboardShortcut("q")
                } label: { Image(systemName: "ellipsis.circle") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("测试弹窗或退出")
            }.buttonStyle(.plain).font(.system(size: 15))

            Text("已连接 \(online.count) 台 · " + (monitor.isRefreshing ? "正在更新…" :
                (autoRefresh ? monitor.lastUpdateText : "自动检测已关闭")))
                .font(.callout).monospacedDigit().foregroundStyle(.secondary).padding(.top,-7)
                .help(monitor.autoRefreshDescription)
            if let error = monitor.scanError { Text(error).font(.caption).foregroundStyle(.orange) }
            if rows.isEmpty {
                Label(monitor.devices.isEmpty ? "暂无设备，请配对后刷新" : "当前没有已连接的设备",
                      systemImage: "antenna.radiowaves.left.and.right.slash")
                    .foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.vertical, 14)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(rows) { device in
                            BluetoothDeviceRowView(device: device) {
                                openSettings(.devices, device: device)
                            }.frame(height: 46)
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(available, CGFloat(rows.count) * 46, 322))
            }
            if !offline.isEmpty {
                Button { expanded.toggle() } label: {
                    HStack {
                        Image(systemName: expanded ? "chevron.down" : "chevron.right")
                            .font(.caption.weight(.semibold)).frame(width: 12)
                        Text("其他已配对设备（\(offline.count)）")
                        Spacer()
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).foregroundStyle(.secondary)
            }
            Divider()
            settingsButton(.appearance, icon: "macwindow")
            settingsButton(.general, icon: "gearshape").keyboardShortcut(",")
        }
        .padding(18).frame(width: 320).fixedSize(horizontal: false, vertical: true)
        .background(.regularMaterial)
        .background(MenuWindowReader(updates: menuUpdates).allowsHitTesting(false))
        .onReceive(monitor.objectWillChange) { _ in menuUpdates.refreshIfVisible() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification)) { note in
            if let window = note.object as? NSWindow, window === menuUpdates.window { menuUpdates.refreshIfVisible() }
        }
    }

    private func openSettings(_ page: SettingsPage, device: BluetoothDeviceState? = nil) {
        menuUpdates.window?.orderOut(nil)
        DispatchQueue.main.async {
            PopupSettingsWindow.shared.show(page, monitor: monitor, device: device)
        }
    }

    private func settingsButton(_ page: SettingsPage, icon: String) -> some View {
        Button {
            openSettings(page)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: icon).frame(width: 18).foregroundStyle(page == .appearance ? Color.accentColor : .secondary)
                Text(page.rawValue + "…")
                Spacer()
                if page == .appearance { Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary) }
                else { Text("⌘ ,").foregroundStyle(.secondary) }
            }.frame(height: 20).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    private func preview(_ connected: Bool) {
        menuUpdates.window?.orderOut(nil)
        FloatingToastWindowManager.shared.show(event: .sample(connected: connected))
    }
}
