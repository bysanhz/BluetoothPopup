//
//  FloatingToastModel.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只放右上角浮动弹窗的数据模型。
//  2. FloatingToastModel 会被 FloatingToastWindowManager 和 FloatingToastView 使用。
//  3. 修改后先 Command + B 检查编译。
//

import Foundation
import Combine


// ======== newADD start======
/// 浮动动画弹窗的数据模型。
///
/// 详细说明：
/// - event 表示当前要显示的蓝牙连接/断开事件；
/// - isVisible 控制弹窗是否处于显示状态；
/// - 使用 ObservableObject 是为了让 SwiftUI View 能响应数据变化。
final class FloatingToastModel: ObservableObject {
    @Published var event: BluetoothDeviceEvent
    @Published var isVisible: Bool = false

    /// 创建一个浮动弹窗模型。
    ///
    /// Args:
    /// - event: 蓝牙连接或断开事件。
    init(event: BluetoothDeviceEvent) {
        self.event = event
    }
}
// =========== newADD end ========
