import SwiftUI
import AppKit
import Combine

enum SettingsPage: String, CaseIterable { case appearance = "弹窗外观", devices = "设备专属", general = "通用设置" }

final class PopupSettingsWindow: NSObject, NSWindowDelegate, ObservableObject {
    static let shared = PopupSettingsWindow()
    @Published var page: SettingsPage = .appearance
    private var window: NSWindow?
    @Published var devices: [BluetoothDeviceState] = []
    @Published var selected: DeviceToastTarget?
    private var deviceUpdates: AnyCancellable?

    func show(_ destination: SettingsPage, monitor: BluetoothMonitor, device: BluetoothDeviceState? = nil) {
        window?.makeFirstResponder(nil)
        if let device { selected = DeviceToastTarget(device) }
        deviceUpdates = monitor.$devices.removeDuplicates().sink { [weak self] in self?.devices = $0 }
        page = destination
        if window == nil {
            let height = min(636, (NSScreen.main?.visibleFrame.height ?? 820) - 64)
            let panel = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 540, height: height),
                                 styleMask: [.titled, .closable, .miniaturizable, .resizable],
                                 backing: .buffered, defer: false)
            panel.title = "蓝牙弹窗助手"
            panel.isReleasedWhenClosed = false
            panel.delegate = self
            let host = NSHostingView(rootView: PopupSettingsView(navigation: self))
            host.sizingOptions = []
            panel.contentView = host
            panel.contentMinSize = NSSize(width: 510, height: min(height, 480))
            panel.center()
            panel.setFrameAutosaveName("BluetoothPopupSettings")
            window = panel
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.deminiaturize(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        window?.makeFirstResponder(nil)
        deviceUpdates = nil
        window = nil
    }
}

private struct Tip: View {
    let message: String
    @State private var open = false
    init(_ text: String) { message = text }
    var body: some View {
        Button { open.toggle() } label: { Image(systemName: "questionmark.circle") }
            .buttonStyle(.plain).foregroundStyle(.secondary).help(message)
            .popover(isPresented: $open) { Text(message).frame(width: 235, alignment: .leading).padding(14) }
    }
}

struct PopupSettingsView: View {
    @ObservedObject var navigation: PopupSettingsWindow
    @StateObject private var loginItem = LoginItemManager()
    @State private var mediaError: String?
    @State private var connected = true
    @State private var advanced = false
    @State private var naming = false
    @State private var name = ""
    @State private var deleting: ToastTheme?
    @State private var dragOrigin: CGPoint?
    @AppStorage("toastCorner") private var corner = ToastCorner.topRight
    @AppStorage("toastDuration") private var duration = 2.4
    @AppStorage("toastShowAddress") private var showAddress = false
    @AppStorage(DeviceToastLibrary.storageKey) private var deviceData = Data()
    @AppStorage("toastThemes.v1") private var themesData = Data()
    @AppStorage("toastPrevious.v1") private var previousData = Data()

    @AppStorage("autoRefreshEnabled") private var autoRefreshEnabled = true
    @AppStorage("refreshIntervalMs") private var refreshIntervalMs = 1000
    @AppStorage("deepScanEnabled") private var deepScanEnabled: Bool = false
    @AppStorage("deepScanIntervalSec") private var deepScanIntervalSec: Int = 10

    @AppStorage("menuPreviewGIFEnabled") private var menuPreviewGIFEnabled: Bool = false
    @AppStorage("lightweightRenderingEnabled") private var lightweightRenderingEnabled: Bool = true

    @AppStorage("toastMediaPath") private var legacyToastMediaPath: String = ""
    @AppStorage("toastMediaWidth") private var legacyToastMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastMediaHeight") private var legacyToastMediaHeightRaw: Double = ToastLayout.defaultMediaHeight

    @AppStorage("toastConnectMediaPath") private var toastConnectMediaPath: String = ""
    @AppStorage("toastDisconnectMediaPath") private var toastDisconnectMediaPath: String = ""

    @AppStorage("toastConnectMediaWidth") private var toastConnectMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastConnectMediaHeight") private var toastConnectMediaHeightRaw: Double = ToastLayout.defaultMediaHeight
    @AppStorage("toastConnectMediaScale") private var toastConnectMediaScaleRaw: Double = ToastLayout.defaultMediaScale
    @AppStorage("toastConnectMediaOffsetX") private var toastConnectMediaOffsetXRaw: Double = ToastLayout.defaultMediaOffset
    @AppStorage("toastConnectMediaOffsetY") private var toastConnectMediaOffsetYRaw: Double = ToastLayout.defaultMediaOffset

    @AppStorage("toastDisconnectMediaWidth") private var toastDisconnectMediaWidthRaw: Double = ToastLayout.defaultMediaWidth
    @AppStorage("toastDisconnectMediaHeight") private var toastDisconnectMediaHeightRaw: Double = ToastLayout.defaultMediaHeight
    @AppStorage("toastDisconnectMediaScale") private var toastDisconnectMediaScaleRaw: Double = ToastLayout.defaultMediaScale
    @AppStorage("toastDisconnectMediaOffsetX") private var toastDisconnectMediaOffsetXRaw: Double = ToastLayout.defaultMediaOffset
    @AppStorage("toastDisconnectMediaOffsetY") private var toastDisconnectMediaOffsetYRaw: Double = ToastLayout.defaultMediaOffset

    @AppStorage("connectedColorHex") private var connectedColorHex: String = BluetoothThemeDefaults.connectedColorHex
    @AppStorage("disconnectedColorHex") private var disconnectedColorHex: String = BluetoothThemeDefaults.disconnectedColorHex

    @AppStorage("connectedSlogan") private var connectedSlogan: String = BluetoothThemeDefaults.connectedSlogan
    @AppStorage("disconnectedSlogan") private var disconnectedSlogan: String = BluetoothThemeDefaults.disconnectedSlogan

    @AppStorage("connectedFontName") private var connectedFontName: String = BluetoothThemeDefaults.connectedFontName
    @AppStorage("disconnectedFontName") private var disconnectedFontName: String = BluetoothThemeDefaults.disconnectedFontName

    @AppStorage("connectedFontSize") private var connectedFontSizeRaw: Double = BluetoothThemeDefaults.connectedFontSize
    @AppStorage("disconnectedFontSize") private var disconnectedFontSizeRaw: Double = BluetoothThemeDefaults.disconnectedFontSize

    @AppStorage("lastConnectedToastFontName") private var lastConnectedToastFontName: String = ""
    @AppStorage("lastDisconnectedToastFontName") private var lastDisconnectedToastFontName: String = ""
    @AppStorage("hasLastConnectedToastFontName") private var hasLastConnectedToastFontName: Bool = false
    @AppStorage("hasLastDisconnectedToastFontName") private var hasLastDisconnectedToastFontName: Bool = false

    @AppStorage("lastConnectedToastColorHex") private var lastConnectedToastColorHex: String = ""
    @AppStorage("lastDisconnectedToastColorHex") private var lastDisconnectedToastColorHex: String = ""
    @AppStorage("hasLastConnectedToastColorHex") private var hasLastConnectedToastColorHex: Bool = false
    @AppStorage("hasLastDisconnectedToastColorHex") private var hasLastDisconnectedToastColorHex: Bool = false
    private var hasConnectMedia: Bool {
        !toastConnectMediaPath.isEmpty && FileManager.default.fileExists(atPath: toastConnectMediaPath)
    }

    private var hasDisconnectMedia: Bool {
        !toastDisconnectMediaPath.isEmpty && FileManager.default.fileExists(atPath: toastDisconnectMediaPath)
    }


    var body: some View {
        VStack(spacing: 0) {
            Picker("设置", selection: $navigation.page) {
                ForEach(SettingsPage.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.labelsHidden().pickerStyle(.segmented).fixedSize().frame(width: 338).padding(.vertical, 14)
            Divider()
            switch navigation.page {
            case .general: general
            case .appearance: appearance
            case .devices:
                DeviceToastEditor(navigation: navigation, data: $deviceData, error: $mediaError,
                                  removeUnusedMedia: removeUnusedMedia)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            loginItem.refresh()
            migrateLegacyToastMediaIfNeeded()
            migrateLegacyMediaSizeIfNeeded()
            normalizeRefreshIntervalIfNeeded()
            normalizeDeepScanIntervalIfNeeded()
            normalizeToastMediaSettingsIfNeeded()
            normalizeThemeSettingsIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loginItem.refresh()
        }
        .alert("无法完成操作", isPresented: Binding(get: { mediaError != nil }, set: { if !$0 { mediaError = nil } })) {
            Button("好") { mediaError = nil }
        } message: { Text(mediaError ?? "") }
        .alert("保存两套弹窗样式", isPresented: $naming) {
            TextField("预设名称", text: $name)
            Button("取消", role: .cancel) {}
            Button("保存") { savePreset() }
        } message: { Text("保存连接和断开时的文字、字体、配色、素材与布局。") }
        .alert("删除预设？", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
               presenting: deleting) { item in
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) { deletePreset(item) }
        } message: { Text("将删除“\($0.name)”，当前弹窗外观保持不变。") }
    }

    private var general: some View {
        Form {
            Section("启动与检测") {
                Toggle("登录后自动启动", isOn: Binding(get: { loginItem.isRegistered }, set: { loginItem.setEnabled($0) }))
                if loginItem.needsApproval || loginItem.errorMessage != nil {
                    Text(loginItem.errorMessage ?? loginItem.statusText).foregroundStyle(.orange)
                    Button("打开系统登录项设置") { loginItem.openSystemSettings() }
                }
                HStack {
                    Toggle("自动检测", isOn: $autoRefreshEnabled)
                    Tip("关闭后将停止自动检测和耳机提前通知。开启时优先响应系统事件，间隔仅控制常规轮询。")
                    Spacer()
                    CommitIntTextField(value: $refreshIntervalMs, range: 100...600000, width: 78, placeholder: "1000")
                    Text("毫秒")
                    Stepper("轮询间隔", value: $refreshIntervalMs, in: 100...600000, step: 100).labelsHidden()
                }
                HStack {
                    Toggle("深度扫描", isOn: $deepScanEnabled)
                    Tip("定期调用 system_profiler 补全设备信息。若设备正常显示，建议关闭以降低负载。")
                    Spacer()
                    CommitIntTextField(value: $deepScanIntervalSec, range: 5...600, width: 78, placeholder: "10")
                    Text("秒")
                    Stepper("深度扫描间隔", value: $deepScanIntervalSec, in: 5...600, step: 5).labelsHidden()
                }
            }
            Section("桌面弹窗") {
                Picker("显示位置", selection: $corner) {
                    ForEach(ToastCorner.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                HStack {
                    Text("停留时间")
                    Spacer()
                    Slider(value: $duration, in: 1...15).frame(maxWidth: 180)
                    CommitDoubleTextField(value: $duration, range: 1...15, fractionDigits: 1, width: 56)
                    Text("秒")
                }
                Toggle("在弹窗中显示设备地址", isOn: $showAddress)
                HStack {
                    Toggle("轻量渲染", isOn: $lightweightRenderingEnabled)
                    Tip("减少毛玻璃和阴影效果，降低渲染负载。")
                }
                HStack {
                    Toggle("在设置预览中播放 GIF", isOn: $menuPreviewGIFEnabled)
                    Tip("仅影响设置窗口。桌面弹窗依然播放动画，窗口隐藏后停止播放。")
                }
            }
            Section {
                HStack {
                    Button("测试连接弹窗") { test(true) }
                    Button("测试断开弹窗") { test(false) }
                }
            }
        }.formStyle(.grouped)
    }

    private func test(_ state: Bool) {
        NSApp.keyWindow?.makeFirstResponder(nil)
        FloatingToastWindowManager.shared.show(event: .sample(connected: state))
    }

    private var appearance: some View {
        VStack(spacing: 0) {
            HStack {
                Picker("事件", selection: $connected) {
                    Text("连接时").tag(true)
                    Text("断开时").tag(false)
                }.labelsHidden().pickerStyle(.segmented).fixedSize().frame(width: 195)
                Spacer()
                presetMenu
            }.padding(.horizontal, 22).padding(.vertical, 12)
            preview.padding(.horizontal, 20).padding(.bottom, 10)
            ScrollView {
                if connected {
                    editor(kind: .connect, tint: connectedColor, colorHex: $connectedColorHex,
                           slogan: $connectedSlogan, fontName: $connectedFontName, fontSize: $connectedFontSizeRaw,
                           width: $toastConnectMediaWidthRaw, height: $toastConnectMediaHeightRaw,
                           scale: $toastConnectMediaScaleRaw, offsetX: $toastConnectMediaOffsetXRaw, offsetY: $toastConnectMediaOffsetYRaw)
                } else {
                    editor(kind: .disconnect, tint: disconnectedColor, colorHex: $disconnectedColorHex,
                           slogan: $disconnectedSlogan, fontName: $disconnectedFontName, fontSize: $disconnectedFontSizeRaw,
                           width: $toastDisconnectMediaWidthRaw, height: $toastDisconnectMediaHeightRaw,
                           scale: $toastDisconnectMediaScaleRaw, offsetX: $toastDisconnectMediaOffsetXRaw, offsetY: $toastDisconnectMediaOffsetYRaw)
                }
            }
            Divider()
            HStack {
                Button("恢复默认") { resetCurrent() }.help("只恢复当前一侧的样式，可撤销")
                Button { undo() } label: { Image(systemName: "arrow.uturn.backward") }
                    .disabled(previousData.isEmpty).help("撤销上次复制、套用预设或恢复默认")
                Spacer()
                Button { test(connected) } label: { Label("在桌面预览", systemImage: "play.fill") }
                    .buttonStyle(.borderedProminent)
            }.padding(.horizontal, 22).padding(.vertical, 13)
        }
    }

    private var preview: some View {
        let custom = connected ? hasConnectMedia : hasDisconnectMedia
        let w = connected ? toastConnectMediaWidthRaw : toastDisconnectMediaWidthRaw
        let h = connected ? toastConnectMediaHeightRaw : toastDisconnectMediaHeightRaw
        let x = connected ? $toastConnectMediaOffsetXRaw : $toastDisconnectMediaOffsetXRaw
        let y = connected ? $toastConnectMediaOffsetYRaw : $toastDisconnectMediaOffsetYRaw
        return FloatingToastCardView(event: .sample(connected: connected), animateMedia: menuPreviewGIFEnabled)
            .overlay(alignment: .leading) {
                if custom {
                    Color.clear.frame(width: ToastLayout.mediaWidth(from: w), height: ToastLayout.mediaHeight(from: h))
                        .contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 2, coordinateSpace: .global)
                            .onChanged { gesture in
                                let base = dragOrigin ?? CGPoint(x: x.wrappedValue, y: y.wrappedValue)
                                dragOrigin = base
                                x.wrappedValue = ToastLayout.mediaOffset(from: base.x + gesture.translation.width)
                                y.wrappedValue = ToastLayout.mediaOffset(from: base.y + gesture.translation.height)
                            }.onEnded { _ in dragOrigin = nil })
                        .help("拖动图片调整位置").padding(.leading, 8)
                }
            }
            .frame(maxWidth: .infinity).frame(height: max(158, ToastLayout.toastHeight(from: h,
                fontSize: connected ? connectedFontSizeRaw : disconnectedFontSizeRaw, showAddress: showAddress) + 24))
            .background(LinearGradient(colors: [.blue.opacity(0.14), .mint.opacity(0.09)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 14))
    }

    private func editor(kind: ToastMediaKind, tint: Color, colorHex: Binding<String>, slogan: Binding<String>,
                        fontName: Binding<String>, fontSize: Binding<Double>, width: Binding<Double>, height: Binding<Double>,
                        scale: Binding<Double>, offsetX: Binding<Double>, offsetY: Binding<Double>) -> some View {
        let hasMedia = kind == .connect ? hasConnectMedia : hasDisconnectMedia
        let fallback = kind == .connect ? BluetoothThemeDefaults.connectedColorHex : BluetoothThemeDefaults.disconnectedColorHex
        return VStack(alignment: .leading, spacing: 15) {
            popupStyleControls(title: kind == .connect ? "连接" : "断开", kind: kind, tint: tint, colorHex: colorHex,
                               fallbackHex: fallback, slogan: slogan, fontName: fontName, fontSize: fontSize)
            HStack {
                Text("素材").foregroundStyle(.secondary).frame(width: 40, alignment: .leading)
                if hasMedia {
                    Button("完整显示") {
                        NSApp.keyWindow?.makeFirstResponder(nil)
                        fitMedia(kind)
                    }.help("按画布大小等比缩放并居中，可拖动预览图调整位置")
                } else {
                    Text("使用设备图标").foregroundStyle(.secondary).font(.callout)
                }
                Spacer()
                Button(hasMedia ? "更换图片或 GIF…" : "选择图片或 GIF…") { selectToastMedia(kind: kind) }
                if hasMedia { Button("清除") { clearToastMedia(kind: kind) } }
            }
            Divider()
            DisclosureGroup(isExpanded: $advanced) {
                VStack(spacing: 10) {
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

                    sliderInputRow(
                        title: "中心X",
                        value: offsetX,
                        range: ToastLayout.minMediaOffset...ToastLayout.maxMediaOffset,
                        step: 1,
                        fractionDigits: 0,
                        suffix: "px"
                    )

                    sliderInputRow(
                        title: "中心Y",
                        value: offsetY,
                        range: ToastLayout.minMediaOffset...ToastLayout.maxMediaOffset,
                        step: 1,
                        fractionDigits: 0,
                        suffix: "px"
                    )
                }.padding(.top, 12)
            } label: {
                HStack {
                    Text("大小与位置")
                    Tip("宽高调整画布。1× 等比完整显示，放大或拖动后超出画布的部分会被裁剪。数值按回车或离开输入框生效，Esc 取消。")
                }
            }
            HStack {
                Button(kind == .connect ? "复制外观到断开时" : "复制外观到连接时") { copyStyle() }
                Tip("复制字体、配色、图片和布局，保留另一侧原来的提示文字。可用左下角按钮撤销。")
            }
        }.padding(16).background(.background, in: RoundedRectangle(cornerRadius: 13))
            .padding(.horizontal, 20).padding(.vertical, 6)
    }

    private var themes: [ToastTheme] {
        (try? JSONDecoder().decode([ToastTheme].self, from: themesData)) ?? []
    }

    private var previous: ToastTheme? { try? JSONDecoder().decode(ToastTheme.self, from: previousData) }

    private var presetMenu: some View {
        Menu {
            Button("保存为新预设…") {
                NSApp.keyWindow?.makeFirstResponder(nil)
                name = ""
                naming = true
            }
            if !themes.isEmpty {
                Divider()
                ForEach(themes) { item in Button(item.name) { apply(item) } }
                Divider()
                Menu("删除预设") {
                    ForEach(themes) { item in Button(item.name) { deleting = item } }
                }
            }
        } label: { Label("样式预设", systemImage: "square.stack") }.fixedSize()
    }

    private func snapshot(_ name: String) -> ToastTheme {
        ToastTheme(name: name, connected: ToastStyle(slogan: connectedSlogan, color: connectedColorHex,
            font: connectedFontName, fontSize: connectedFontSizeRaw, path: toastConnectMediaPath,
            width: toastConnectMediaWidthRaw, height: toastConnectMediaHeightRaw,
            scale: toastConnectMediaScaleRaw, x: toastConnectMediaOffsetXRaw, y: toastConnectMediaOffsetYRaw),
            disconnected: ToastStyle(slogan: disconnectedSlogan, color: disconnectedColorHex,
            font: disconnectedFontName, fontSize: disconnectedFontSizeRaw, path: toastDisconnectMediaPath,
            width: toastDisconnectMediaWidthRaw, height: toastDisconnectMediaHeightRaw,
            scale: toastDisconnectMediaScaleRaw, x: toastDisconnectMediaOffsetXRaw, y: toastDisconnectMediaOffsetYRaw),
            usesCanvasScale: true)
    }

    private func savePreset() {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...40).contains(title.count), !themes.contains(where: { $0.name == title }) else {
            mediaError = "请输入 1 到 40 个字符，名称不能与已有预设重复。"
            return
        }
        do {
            var list = themesData.isEmpty ? [] : try JSONDecoder().decode([ToastTheme].self, from: themesData)
            list.append(snapshot(title))
            themesData = try JSONEncoder().encode(list)
        } catch { mediaError = error.localizedDescription }
    }

    private func deletePreset(_ item: ToastTheme) {
        do {
            themesData = try JSONEncoder().encode(themes.filter { $0.id != item.id })
            for path in item.paths { removeUnusedMedia(at: path) }
        } catch { mediaError = error.localizedDescription }
    }

    private func copyStyle() {
        NSApp.keyWindow?.makeFirstResponder(nil)
        var pair = snapshot("")
        if connected { pair.disconnected = pair.disconnected.copyingAppearance(from: pair.connected) }
        else { pair.connected = pair.connected.copyingAppearance(from: pair.disconnected) }
        apply(pair)
    }

    private func resetCurrent() {
        NSApp.keyWindow?.makeFirstResponder(nil)
        var pair = snapshot("")
        if connected { pair.connected = .standard(connected: true) }
        else { pair.disconnected = .standard(connected: false) }
        apply(pair)
    }

    private func undo() { if let previous { apply(previous) } }

    private func apply(_ item: ToastTheme) {
        NSApp.keyWindow?.makeFirstResponder(nil)
        guard item.paths.subtracting(snapshot("").paths).allSatisfy({ FileManager.default.fileExists(atPath: $0) }) else {
            mediaError = "预设中的素材已找不到，保留当前样式。"
            return
        }
        let obsolete = previous?.paths ?? []
        do { previousData = try JSONEncoder().encode(snapshot("")) }
        catch { mediaError = error.localizedDescription; return }
        let a = item.connected, b = item.disconnected
        let legacy = item.usesCanvasScale != true
        connectedSlogan = a.slogan
        connectedColorHex = a.color
        connectedFontName = a.font
        connectedFontSizeRaw = a.fontSize
        toastConnectMediaPath = a.path
        toastConnectMediaWidthRaw = a.width
        toastConnectMediaHeightRaw = a.height
        toastConnectMediaScaleRaw = legacy ? a.convertedScale : a.scale
        toastConnectMediaOffsetXRaw = a.x
        toastConnectMediaOffsetYRaw = a.y
        disconnectedSlogan = b.slogan
        disconnectedColorHex = b.color
        disconnectedFontName = b.font
        disconnectedFontSizeRaw = b.fontSize
        toastDisconnectMediaPath = b.path
        toastDisconnectMediaWidthRaw = b.width
        toastDisconnectMediaHeightRaw = b.height
        toastDisconnectMediaScaleRaw = legacy ? b.convertedScale : b.scale
        toastDisconnectMediaOffsetXRaw = b.x
        toastDisconnectMediaOffsetYRaw = b.y
        for path in obsolete { removeUnusedMedia(at: path) }
    }

    private var connectedColor: Color {
        Color(hexString: connectedColorHex, fallback: Color(hexString: BluetoothThemeDefaults.connectedColorHex))
    }

    private var disconnectedColor: Color {
        Color(hexString: disconnectedColorHex, fallback: Color(hexString: BluetoothThemeDefaults.disconnectedColorHex))
    }

    private func popupStyleControls(
        title: String,
        kind: ToastMediaKind,
        tint: Color,
        colorHex: Binding<String>,
        fallbackHex: String,
        slogan: Binding<String>,
        fontName: Binding<String>,
        fontSize: Binding<Double>
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 12) {
                GridRow {
                    styleFieldLabel("颜色")

                    HStack(spacing: 10) {
                        TopLevelColorPickerButton(
                            label: "选择颜色",
                            hexString: colorHex,
                            fallbackHex: fallbackHex,
                            title: "\(title)颜色"
                        ) { newHex in
                            applyColorSelection(newHex, fallbackHex: fallbackHex, kind: kind, to: colorHex)
                        }

                        Text(colorHex.wrappedValue)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)

                        Spacer(minLength: 0)
                    }

                    Button("应用上次") {
                        applyLastColor(kind: kind, to: colorHex)
                    }
                    .disabled(!canApplyLastColor(kind: kind, currentHex: colorHex.wrappedValue))
                    .frame(width: 68)
                    .gridColumnAlignment(.trailing)
                }

                GridRow {
                    styleFieldLabel("标语")

                    TextField("输入弹窗标语", text: slogan)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: .infinity)
                        .gridCellColumns(2)
                }

                GridRow {
                    styleFieldLabel("字体")

                    HStack(spacing: 8) {
                        Text(fontName.wrappedValue.isEmpty ? "系统默认" : fontName.wrappedValue)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .help(fontName.wrappedValue.isEmpty ? "系统默认" : fontName.wrappedValue)

                        Button("选择字体…") {
                            openFontPicker(
                                title: "\(title)字体",
                                kind: kind,
                                fontName: fontName,
                                slogan: slogan,
                                tint: tint
                            )
                        }

                        Button("系统默认") {
                            applyFontSelection("", kind: kind, to: fontName)
                        }
                    }

                    Button("应用上次") {
                        applyLastFont(kind: kind, to: fontName)
                    }
                    .disabled(!canApplyLastFont(kind: kind, currentFontName: fontName.wrappedValue))
                    .frame(width: 68)
                    .gridColumnAlignment(.trailing)
                }

                GridRow {
                    styleFieldLabel("字号")

                    HStack(spacing: 8) {
                        Slider(
                            value: fontSize,
                            in: ToastLayout.minSloganFontSize...ToastLayout.maxSloganFontSize,
                            step: 1
                        )
                        .frame(minWidth: 100)

                        CommitDoubleTextField(
                            value: fontSize,
                            range: ToastLayout.minSloganFontSize...ToastLayout.maxSloganFontSize,
                            fractionDigits: 0,
                            width: 48
                        )

                        Text("pt")
                            .foregroundStyle(.secondary)
                    }
                    .gridCellColumns(2)
                }
            }
            .font(.body)
        }
    }

    private func styleFieldLabel(_ title: String) -> some View {
        Text(title)
            .font(.body)
            .foregroundStyle(.secondary)
            .frame(width: 40, alignment: .leading)
    }

    private func openFontPicker(
        title: String,
        kind: ToastMediaKind,
        fontName: Binding<String>,
        slogan: Binding<String>,
        tint: Color
    ) {
        let preview = slogan.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "弹窗标语预览 Bluetooth Popup 123"
            : slogan.wrappedValue

        FontPickerWindowManager.shared.show(
            title: title,
            initialFontName: fontName.wrappedValue,
            previewText: preview,
            tintColor: tint
        ) { selectedFontName in
            applyFontSelection(selectedFontName, kind: kind, to: fontName)
        }
    }

    private func normalizedFontName(_ rawValue: String) -> String {
        rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func applyFontSelection(_ newFontName: String, kind: ToastMediaKind, to fontName: Binding<String>) {
        let current = normalizedFontName(fontName.wrappedValue)
        let next = normalizedFontName(newFontName)

        guard current != next else {
            return
        }

        saveLastFontName(current, for: kind)
        fontName.wrappedValue = next
    }

    private func saveLastFontName(_ fontName: String, for kind: ToastMediaKind) {
        let normalized = normalizedFontName(fontName)

        switch kind {
        case .connect:
            lastConnectedToastFontName = normalized
            hasLastConnectedToastFontName = true

        case .disconnect:
            lastDisconnectedToastFontName = normalized
            hasLastDisconnectedToastFontName = true
        }
    }

    private func lastFontName(for kind: ToastMediaKind) -> String? {
        switch kind {
        case .connect:
            if hasLastConnectedToastFontName || !lastConnectedToastFontName.isEmpty {
                return normalizedFontName(lastConnectedToastFontName)
            }

        case .disconnect:
            if hasLastDisconnectedToastFontName || !lastDisconnectedToastFontName.isEmpty {
                return normalizedFontName(lastDisconnectedToastFontName)
            }
        }

        return nil
    }

    private func canApplyLastFont(kind: ToastMediaKind, currentFontName: String) -> Bool {
        guard let previous = lastFontName(for: kind) else {
            return false
        }

        return previous != normalizedFontName(currentFontName)
    }

    private func applyLastFont(kind: ToastMediaKind, to fontName: Binding<String>) {
        guard let previous = lastFontName(for: kind) else {
            return
        }

        let current = normalizedFontName(fontName.wrappedValue)

        guard previous != current else {
            return
        }

        saveLastFontName(current, for: kind)
        fontName.wrappedValue = previous
    }

    private func applyColorSelection(
        _ newColorHex: String,
        fallbackHex: String,
        kind: ToastMediaKind,
        to colorHex: Binding<String>
    ) {
        let current = normalizedHexString(colorHex.wrappedValue)
        let fallback = normalizedHexString(fallbackHex)
        let next = normalizedHexString(newColorHex).isEmpty ? fallback : normalizedHexString(newColorHex)

        guard !next.isEmpty else {
            return
        }

        guard current != next else {
            return
        }

        saveLastColorHex(current.isEmpty ? fallback : current, for: kind)
        colorHex.wrappedValue = next
    }

    private func saveLastColorHex(_ colorHex: String, for kind: ToastMediaKind) {
        let normalized = normalizedHexString(colorHex)

        guard !normalized.isEmpty else {
            return
        }

        switch kind {
        case .connect:
            lastConnectedToastColorHex = normalized
            hasLastConnectedToastColorHex = true

        case .disconnect:
            lastDisconnectedToastColorHex = normalized
            hasLastDisconnectedToastColorHex = true
        }
    }

    private func lastColorHex(for kind: ToastMediaKind) -> String? {
        switch kind {
        case .connect:
            let normalized = normalizedHexString(lastConnectedToastColorHex)

            if hasLastConnectedToastColorHex || !normalized.isEmpty {
                return normalized.isEmpty ? nil : normalized
            }

        case .disconnect:
            let normalized = normalizedHexString(lastDisconnectedToastColorHex)

            if hasLastDisconnectedToastColorHex || !normalized.isEmpty {
                return normalized.isEmpty ? nil : normalized
            }
        }

        return nil
    }

    private func canApplyLastColor(kind: ToastMediaKind, currentHex: String) -> Bool {
        guard let previous = lastColorHex(for: kind) else {
            return false
        }

        return previous != normalizedHexString(currentHex)
    }

    private func applyLastColor(kind: ToastMediaKind, to colorHex: Binding<String>) {
        guard let previous = lastColorHex(for: kind) else {
            return
        }

        let current = normalizedHexString(colorHex.wrappedValue)

        guard previous != current else {
            return
        }

        saveLastColorHex(current, for: kind)
        colorHex.wrappedValue = previous
    }

    private func normalizedHexString(_ rawValue: String) -> String {
        let cleaned = rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
            .uppercased()

        guard cleaned.count == 6 else {
            return ""
        }

        guard cleaned.allSatisfy({ character in
            character.isHexDigit
        }) else {
            return ""
        }

        return "#\(cleaned)"
    }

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
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(width: 42, alignment: .leading)

            Slider(value: clampedValue, in: range, step: step)
                .frame(minWidth: 120)
                .controlSize(.regular)

            CommitDoubleTextField(
                value: clampedValue,
                range: range,
                fractionDigits: fractionDigits,
                width: fractionDigits == 0 ? 58 : 62
            )

            Text(suffix)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 20, alignment: .leading)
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

    private func currentToastMediaPath(kind: ToastMediaKind) -> String {
        switch kind {
        case .connect:
            return toastConnectMediaPath
        case .disconnect:
            return toastDisconnectMediaPath
        }
    }

    private func setToastMediaPath(_ path: String, kind: ToastMediaKind) {
        switch kind {
        case .connect:
            toastConnectMediaPath = path
        case .disconnect:
            toastDisconnectMediaPath = path
        }
    }

    private func fitMedia(_ kind: ToastMediaKind) {
        switch kind {
        case .connect:
            toastConnectMediaScaleRaw = ToastLayout.defaultMediaScale
            toastConnectMediaOffsetXRaw = 0
            toastConnectMediaOffsetYRaw = 0
        case .disconnect:
            toastDisconnectMediaScaleRaw = ToastLayout.defaultMediaScale
            toastDisconnectMediaOffsetXRaw = 0
            toastDisconnectMediaOffsetYRaw = 0
        }
    }

    private func selectToastMedia(kind: ToastMediaKind) {
        MediaPickerCoordinator.shared.pickImageOrGIF(title: kind.panelTitle) { sourceURL in
            if let sourceURL {
                saveSelectedToastMedia(from: sourceURL, kind: kind)
            }
        }
    }

    private func saveSelectedToastMedia(from sourceURL: URL, kind: ToastMediaKind) {
        do {
            let oldPath = currentToastMediaPath(kind: kind)
            let destinationURL = try MediaStore.importImage(from: sourceURL, prefix: kind.filePrefix)
            setToastMediaPath(destinationURL.path, kind: kind)
            fitMedia(kind)
            removeUnusedMedia(at: oldPath)
        } catch {
            mediaError = error.localizedDescription
        }
    }

    private func clearToastMedia(kind: ToastMediaKind) {
        let path = currentToastMediaPath(kind: kind)

        setToastMediaPath("", kind: kind)

        removeUnusedMedia(at: path)
    }

    private func removeUnusedMedia(at path: String) {
        guard ToastTheme.canRemove(path: path, active: [toastConnectMediaPath, toastDisconnectMediaPath],
                                   library: themesData, undo: previousData, deviceData: deviceData) else { return }
        do {
            try MediaStore.removeOwnedImage(at: path)
            MediaImageCache.shared.remove(path: path)
        } catch { mediaError = error.localizedDescription }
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
            MediaImageCache.shared.preload(path: legacyToastMediaPath)
        }

        if toastDisconnectMediaPath.isEmpty {
            toastDisconnectMediaPath = legacyToastMediaPath
            MediaImageCache.shared.preload(path: legacyToastMediaPath)
        }
        legacyToastMediaPath = ""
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

        if !storedDoubleExists(forKey: "toastConnectMediaOffsetX") {
            toastConnectMediaOffsetXRaw = ToastLayout.defaultMediaOffset
        }

        if !storedDoubleExists(forKey: "toastConnectMediaOffsetY") {
            toastConnectMediaOffsetYRaw = ToastLayout.defaultMediaOffset
        }

        if !storedDoubleExists(forKey: "toastDisconnectMediaOffsetX") {
            toastDisconnectMediaOffsetXRaw = ToastLayout.defaultMediaOffset
        }

        if !storedDoubleExists(forKey: "toastDisconnectMediaOffsetY") {
            toastDisconnectMediaOffsetYRaw = ToastLayout.defaultMediaOffset
        }
    }

    private func normalizeRefreshIntervalIfNeeded() {
        let normalizedValue = max(100, min(refreshIntervalMs, 600000))

        if refreshIntervalMs != normalizedValue {
            refreshIntervalMs = normalizedValue
        }
    }

    private func normalizeDeepScanIntervalIfNeeded() {
        let normalizedValue = max(5, min(deepScanIntervalSec, 600))

        if deepScanIntervalSec != normalizedValue {
            deepScanIntervalSec = normalizedValue
        }
    }

    private func normalizeToastMediaSettingsIfNeeded() {
        let normalizedConnectWidth = Double(ToastLayout.mediaWidth(from: toastConnectMediaWidthRaw))
        let normalizedConnectHeight = Double(ToastLayout.mediaHeight(from: toastConnectMediaHeightRaw))
        let normalizedConnectScale = Double(ToastLayout.mediaScale(from: toastConnectMediaScaleRaw))
        let normalizedConnectOffsetX = Double(ToastLayout.mediaOffset(from: toastConnectMediaOffsetXRaw))
        let normalizedConnectOffsetY = Double(ToastLayout.mediaOffset(from: toastConnectMediaOffsetYRaw))

        let normalizedDisconnectWidth = Double(ToastLayout.mediaWidth(from: toastDisconnectMediaWidthRaw))
        let normalizedDisconnectHeight = Double(ToastLayout.mediaHeight(from: toastDisconnectMediaHeightRaw))
        let normalizedDisconnectScale = Double(ToastLayout.mediaScale(from: toastDisconnectMediaScaleRaw))
        let normalizedDisconnectOffsetX = Double(ToastLayout.mediaOffset(from: toastDisconnectMediaOffsetXRaw))
        let normalizedDisconnectOffsetY = Double(ToastLayout.mediaOffset(from: toastDisconnectMediaOffsetYRaw))

        if toastConnectMediaWidthRaw != normalizedConnectWidth {
            toastConnectMediaWidthRaw = normalizedConnectWidth
        }

        if toastConnectMediaHeightRaw != normalizedConnectHeight {
            toastConnectMediaHeightRaw = normalizedConnectHeight
        }

        if toastConnectMediaScaleRaw != normalizedConnectScale {
            toastConnectMediaScaleRaw = normalizedConnectScale
        }

        if toastConnectMediaOffsetXRaw != normalizedConnectOffsetX {
            toastConnectMediaOffsetXRaw = normalizedConnectOffsetX
        }

        if toastConnectMediaOffsetYRaw != normalizedConnectOffsetY {
            toastConnectMediaOffsetYRaw = normalizedConnectOffsetY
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

        if toastDisconnectMediaOffsetXRaw != normalizedDisconnectOffsetX {
            toastDisconnectMediaOffsetXRaw = normalizedDisconnectOffsetX
        }

        if toastDisconnectMediaOffsetYRaw != normalizedDisconnectOffsetY {
            toastDisconnectMediaOffsetYRaw = normalizedDisconnectOffsetY
        }
    }

    private func normalizeThemeSettingsIfNeeded() {
        let normalizedConnectedFontSize = Double(ToastLayout.sloganFontSize(from: connectedFontSizeRaw))
        let normalizedDisconnectedFontSize = Double(ToastLayout.sloganFontSize(from: disconnectedFontSizeRaw))

        if connectedFontSizeRaw != normalizedConnectedFontSize {
            connectedFontSizeRaw = normalizedConnectedFontSize
        }

        if disconnectedFontSizeRaw != normalizedDisconnectedFontSize {
            disconnectedFontSizeRaw = normalizedDisconnectedFontSize
        }

        if connectedSlogan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            connectedSlogan = BluetoothThemeDefaults.connectedSlogan
        }

        if disconnectedSlogan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            disconnectedSlogan = BluetoothThemeDefaults.disconnectedSlogan
        }
    }
}
// =========== newADD end ========
