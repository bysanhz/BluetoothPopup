import SwiftUI

struct BluetoothDeviceRowView: View {
    let device: BluetoothDeviceState
    let customize: () -> Void
    @State private var details = false

    var body: some View {
        Button { details.toggle() } label: {
            HStack(spacing: 10) {
                Image(systemName: device.symbolName)
                    .font(.system(size: 17)).frame(width: 32, height: 32)
                    .foregroundStyle(device.isConnected ? Color.accentColor : .secondary)
                    .background((device.isConnected ? Color.accentColor : .gray).opacity(0.09),
                                in: RoundedRectangle(cornerRadius: 9))
                Text(device.name).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                Text(device.isConnected ? "已连接" : "未连接").font(.callout).fixedSize()
                    .foregroundStyle(device.isConnected ? Color(nsColor: .systemGreen) : .secondary)
                Image(systemName: "info.circle").foregroundStyle(.secondary)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).help("查看设备详情")
        .popover(isPresented: $details) {
            VStack(alignment: .leading, spacing: 8) {
                Label(device.name, systemImage: device.symbolName).font(.headline)
                Text(device.displayAddress).font(.body.monospaced()).textSelection(.enabled)
                Text(device.isConnected ? "已连接" : "未连接").foregroundStyle(.secondary)
                Divider()
                Button {
                    details = false
                    customize()
                } label: {
                    Label("自定义此设备的弹窗…", systemImage: "slider.horizontal.3")
                }
            }.padding(16).frame(maxWidth: 300)
        }
    }
}
