//
//  FloatingToastWindowManager.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只负责右上角浮动弹窗窗口的创建、定位、显示和隐藏。
//  2. FloatingToastWindowManager.shared.show(event:) 用于显示一次连接/断开事件弹窗。
//  3. 修改后先 Command + B 检查编译。
//

import SwiftUI
import AppKit
import Foundation


// ======== newADD start======
/// 管理右上角浮动动画弹窗。
///
/// 详细说明：
/// - 使用 NSPanel 创建一个无边框、非激活式浮动窗口；
/// - 根据当前连接/断开事件读取对应素材尺寸；
/// - 每次连接状态变化时调用 show(event:) 显示弹窗；
/// - 弹窗显示一段时间后自动隐藏。
final class FloatingToastWindowManager {
    static let shared = FloatingToastWindowManager()

    private var panel: NSPanel?
    private var model: FloatingToastModel?
    private var hideWorkItem: DispatchWorkItem?

    private init() {}

    /// 从 UserDefaults 读取 Double 配置。
    ///
    /// 详细说明：
    /// - 优先读取 key 对应的值；
    /// - 如果 key 不存在且提供 fallbackKey，则读取 fallbackKey；
    /// - 如果都不存在，则返回 defaultValue。
    private func storedDouble(
        forKey key: String,
        fallbackKey: String? = nil,
        defaultValue: Double
    ) -> Double {
        let defaults = UserDefaults.standard

        if let number = defaults.object(forKey: key) as? NSNumber {
            return number.doubleValue
        }

        if let fallbackKey,
           let number = defaults.object(forKey: fallbackKey) as? NSNumber {
            return number.doubleValue
        }

        return defaultValue
    }

    private func mediaWidthRaw(for event: BluetoothDeviceEvent) -> Double {
        if event.isConnected {
            return storedDouble(
                forKey: "toastConnectMediaWidth",
                fallbackKey: "toastMediaWidth",
                defaultValue: ToastLayout.defaultMediaWidth
            )
        } else {
            return storedDouble(
                forKey: "toastDisconnectMediaWidth",
                fallbackKey: "toastMediaWidth",
                defaultValue: ToastLayout.defaultMediaWidth
            )
        }
    }

    private func mediaHeightRaw(for event: BluetoothDeviceEvent) -> Double {
        if event.isConnected {
            return storedDouble(
                forKey: "toastConnectMediaHeight",
                fallbackKey: "toastMediaHeight",
                defaultValue: ToastLayout.defaultMediaHeight
            )
        } else {
            return storedDouble(
                forKey: "toastDisconnectMediaHeight",
                fallbackKey: "toastMediaHeight",
                defaultValue: ToastLayout.defaultMediaHeight
            )
        }
    }

    private func toastWidth(for event: BluetoothDeviceEvent) -> CGFloat {
        ToastLayout.toastWidth(from: mediaWidthRaw(for: event))
    }

    private func toastHeight(for event: BluetoothDeviceEvent) -> CGFloat {
        ToastLayout.toastHeight(from: mediaHeightRaw(for: event))
    }

    /// 显示一次右上角弹窗。
    ///
    /// Args:
    /// - event: 蓝牙连接或断开事件。
    func show(event: BluetoothDeviceEvent) {
        DispatchQueue.main.async {
            self.hideWorkItem?.cancel()

            let width = self.toastWidth(for: event)
            let height = self.toastHeight(for: event)

            if let model = self.model, let panel = self.panel {
                model.event = event

                panel.setContentSize(
                    NSSize(width: width, height: height)
                )

                self.position(panel: panel, event: event)
                panel.orderFrontRegardless()

                withAnimation(.easeOut(duration: 0.16)) {
                    model.isVisible = true
                }

                self.scheduleHide(for: model)
                return
            }

            let model = FloatingToastModel(event: event)

            let panel = NSPanel(
                contentRect: NSRect(
                    x: 0,
                    y: 0,
                    width: width,
                    height: height
                ),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )

            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.level = .floating
            panel.hidesOnDeactivate = false
            panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
            panel.contentView = NSHostingView(rootView: FloatingToastView(model: model))

            self.model = model
            self.panel = panel

            self.position(panel: panel, event: event)
            panel.orderFrontRegardless()

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) {
                withAnimation(.easeOut(duration: 0.16)) {
                    model.isVisible = true
                }
            }

            self.scheduleHide(for: model)
        }
    }

    /// 把弹窗定位到主屏幕右上角。
    private func position(panel: NSPanel, event: BluetoothDeviceEvent) {
        guard let screen = NSScreen.main else {
            return
        }

        let margin: CGFloat = 14
        let frame = screen.visibleFrame
        let width = toastWidth(for: event)
        let height = toastHeight(for: event)

        let x = frame.maxX - width - margin
        let y = frame.maxY - height - margin

        panel.setFrame(
            NSRect(x: x, y: y, width: width, height: height),
            display: true
        )
    }

    /// 安排弹窗自动隐藏。
    private func scheduleHide(for model: FloatingToastModel) {
        let workItem = DispatchWorkItem { [weak self, weak model] in
            guard let self, let model else {
                return
            }

            withAnimation(.easeInOut(duration: 0.14)) {
                model.isVisible = false
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self, weak model] in
                guard let self, let model else {
                    return
                }

                if self.model === model {
                    self.panel?.orderOut(nil)
                    self.panel = nil
                    self.model = nil
                }
            }
        }

        hideWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4, execute: workItem)
    }
}
// =========== newADD end ========
