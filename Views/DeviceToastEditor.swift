import SwiftUI
import UniformTypeIdentifiers

struct DeviceToastEditor: View {
    @ObservedObject var navigation: PopupSettingsWindow
    @Binding var data: Data
    @Binding var error: String?
    let removeUnusedMedia: (String) -> Void

    @State private var connected = true
    @State private var importing = false
    @State private var destination: (DeviceToastTarget, Bool)?
    @State private var resetting = false
    @AppStorage("connectedSlogan") private var globalOn = BluetoothThemeDefaults.connectedSlogan
    @AppStorage("disconnectedSlogan") private var globalOff = BluetoothThemeDefaults.disconnectedSlogan
    @AppStorage("menuPreviewGIFEnabled") private var animate = false

    var body: some View {
        let library = (try? DeviceToastLibrary.read(data)) ?? .init()
        let targets = library.targets(devices: navigation.devices, selected: navigation.selected)
        let selected = targets.first { $0.id == navigation.selected?.id } ?? targets.first
        Group {
            if let target = selected {
                VStack(spacing: 0) {
                    HStack(spacing: 10) {
                        Image(systemName: DeviceIcon.symbol(for: target.name, kind: target.kind))
                            .font(.system(size: 18)).foregroundStyle(.tint)
                            .frame(width: 34, height: 34).background(.tint.opacity(0.09), in: RoundedRectangle(cornerRadius: 9))
                        Picker("设备", selection: Binding(get: { target.id }, set: { key in
                            navigation.selected = targets.first { $0.id == key }
                        })) {
                            ForEach(targets) { item in
                                let duplicate = targets.contains { $0.name == item.name && $0.id != item.id }
                                Text(duplicate ? item.name + " · " + String(item.address.suffix(5)) : item.name).tag(item.id)
                            }
                        }.labelsHidden().help(target.address)
                        Spacer(minLength: 6)
                        Picker("事件", selection: $connected) {
                            Text("连接时").tag(true)
                            Text("断开时").tag(false)
                        }.labelsHidden().pickerStyle(.segmented).fixedSize()
                    }.padding(.horizontal, 20).padding(.vertical, 14)
                    let event = target.preview(connected: connected)
                    let content = library.content(for: event)
                    FloatingToastCardView(event: event, animateMedia: animate)
                        .frame(maxWidth: .infinity).padding(.vertical, 18).frame(minHeight: 160)
                        .background(LinearGradient(colors: [.blue.opacity(0.14), .mint.opacity(0.09)],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                                    in: RoundedRectangle(cornerRadius: 14))
                        .padding(.horizontal, 20)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                Text("提示文案").fontWeight(.medium)
                                Spacer()
                                Button("跟随全局") { change(target, connected) { $0.slogan = "" } }
                                    .disabled(content.slogan.isEmpty).buttonStyle(.link)
                            }
                            TextField(connected ? globalOn : globalOff, text: Binding(
                                get: { content.slogan },
                                set: { text in change(target, event.isConnected) { $0.slogan = text } }
                            )).textFieldStyle(.roundedBorder).id(target.id + (connected ? ".on" : ".off"))
                            Divider()
                            HStack {
                                Text("图片或 GIF").fontWeight(.medium)
                                Spacer()
                                Button(content.path.isEmpty ? "选择素材…" : "更换素材…") {
                                    destination = (target, connected)
                                    importing = true
                                }
                                if !content.path.isEmpty {
                                    Button("跟随全局") { change(target, connected) { $0.path = "" } }
                                }
                            }
                            Text(explanation(content)).font(.callout).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            if target.id.hasPrefix("name:") {
                                Label("此设备没有固定地址，同名设备共用这份设置。", systemImage: "info.circle")
                                    .font(.callout).foregroundStyle(.secondary)
                            }
                        }.padding(16).background(.background, in: RoundedRectangle(cornerRadius: 13))
                            .padding(.horizontal, 20).padding(.vertical, 14)
                    }
                    Divider()
                    HStack {
                        Button("恢复当前状态的全局设置…") { resetting = true }.disabled(content.isEmpty)
                        Spacer()
                        Button { FloatingToastWindowManager.shared.show(event: event) } label: {
                            Label("在桌面预览", systemImage: "play.fill")
                        }.buttonStyle(.borderedProminent)
                    }.padding(.horizontal, 20).padding(.vertical, 13)
                    .alert("恢复全局设置？", isPresented: $resetting) {
                        Button("取消", role: .cancel) {}
                        Button("恢复", role: .destructive) { change(target, connected) { $0 = .init() } }
                    } message: { Text("仅清除 \(target.name) \(connected ? "连接" : "断开")时的专属文案和素材。") }
                }
                .onAppear { if navigation.selected == nil { navigation.selected = target } }
            } else {
                ContentUnavailableView("暂无可设置的设备", systemImage: "headphones",
                                       description: Text("请先配对蓝牙设备，再从菜单栏刷新设备列表。"))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image]) { result in
            guard let (target, state) = destination else { return }
            destination = nil
            do {
                let source = try result.get()
                let prefix = state ? "toast_connect_media" : "toast_disconnect_media"
                let url = try MediaStore.importImage(from: source, prefix: prefix)
                if !change(target, state, { $0.path = url.path }) { removeUnusedMedia(url.path) }
            } catch let failure { error = failure.localizedDescription }
        }
    }

    private func explanation(_ content: DeviceToastContent) -> String {
        if !content.path.isEmpty && !FileManager.default.isReadableFile(atPath: content.path) {
            return "专属素材无法读取，已暂用全局素材。请重新选择文件。"
        }
        let state = content.path.isEmpty ? "当前使用全局素材。" : "已使用此设备的专属素材。"
        return state + "文案留空时使用全局文案。字体、颜色和布局跟随「弹窗外观」。"
    }

    @discardableResult
    private func change(_ target: DeviceToastTarget, _ state: Bool,
                        _ update: (inout DeviceToastContent) -> Void) -> Bool {
        do {
            var library = try DeviceToastLibrary.read(data)
            var content = library.content(for: target.id, connected: state)
            let oldPath = content.path
            update(&content)
            library.set(content, for: target, connected: state)
            data = try JSONEncoder().encode(library)
            if oldPath != content.path && !oldPath.isEmpty { removeUnusedMedia(oldPath) }
            return true
        } catch {
            self.error = "无法保存设备设置，原有配置和文件已保留。"
            return false
        }
    }
}
