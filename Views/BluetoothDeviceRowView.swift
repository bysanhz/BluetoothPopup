//
//  BluetoothDeviceRowView.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只负责菜单栏界面中单个蓝牙设备行的显示。
//  2. BluetoothMenuContentView 会通过 ForEach 调用 BluetoothDeviceRowView。
//  3. 修改后先 Command + B 检查编译。
//

import SwiftUI


// ======== newADD start======
/// 单个蓝牙设备行。
///
/// 详细说明：
/// - 显示设备名称；
/// - 显示设备地址或 GameController 在线信息；
/// - 左侧圆点表示连接状态；
/// - 右侧状态标签显示“已连接”或“未连接”。
struct BluetoothDeviceRowView: View {
    let device: BluetoothDeviceState

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            statusDot

            VStack(alignment: .leading, spacing: 3) {
                Text(device.name)
                    .font(.body)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Text(device.displayAddress)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 8)

            statusBadge
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.thinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(.quaternary, lineWidth: 1)
        )
    }

    private var statusDot: some View {
        Circle()
            .frame(width: 9, height: 9)
            .foregroundStyle(device.isConnected ? .green : .gray)
    }

    private var statusBadge: some View {
        Text(device.isConnected ? "已连接" : "未连接")
            .font(.caption)
            .fontWeight(.medium)
            .foregroundStyle(device.isConnected ? .green : .secondary)
            .padding(.vertical, 3)
            .padding(.horizontal, 7)
            .background(
                Capsule()
                    .fill(device.isConnected ? Color.green.opacity(0.12) : Color.gray.opacity(0.12))
            )
    }
}
// =========== newADD end ========
