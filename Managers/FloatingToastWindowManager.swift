//
//  FloatingToastWindowManager.swift
//  BluetoothPopup
//
//  使用方法：
//  1. 本文件只负责浮动弹窗窗口的创建、定位、显示和隐藏。
//  2. FloatingToastWindowManager.shared.show(event:) 用于显示一次连接/断开事件弹窗。
//  3. 修改后先 Command + B 检查编译。
//

import SwiftUI
import AppKit
import Foundation


// ======== newADD start======
/// 管理浮动动画弹窗。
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
    private var presentationID = UUID()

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
        let size = storedDouble(forKey: event.isConnected ? "connectedFontSize" : "disconnectedFontSize",
                                defaultValue: ToastLayout.defaultSloganFontSize)
        return ToastLayout.toastHeight(from: mediaHeightRaw(for: event), fontSize: size,
                                       showAddress: UserDefaults.standard.bool(forKey: "toastShowAddress"))
    }

    /// 显示一次弹窗。
    ///
    /// Args:
    /// - event: 蓝牙连接或断开事件。
    func show(event: BluetoothDeviceEvent) {
        DispatchQueue.main.async {
            self.hideWorkItem?.cancel()
            self.presentationID = UUID()

            let width = self.toastWidth(for: event) + ToastLayout.panelInset * 2
            let height = self.toastHeight(for: event) + ToastLayout.panelInset * 2

            if let model = self.model, let panel = self.panel {
                model.event = event

                panel.setContentSize(
                    NSSize(width: width, height: height)
                )

                self.position(panel: panel, event: event)
                panel.orderFrontRegardless()

                withAnimation(.timingCurve(0.18, 0.82, 0.29, 1, duration: 0.24)) {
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
            panel.ignoresMouseEvents = true
            panel.level = .floating
            panel.hidesOnDeactivate = false
            panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
            panel.contentView = NSHostingView(rootView: FloatingToastView(model: model))

            self.model = model
            self.panel = panel

            self.position(panel: panel, event: event)
            panel.orderFrontRegardless()

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) {
                withAnimation(.timingCurve(0.18, 0.82, 0.29, 1, duration: 0.24)) {
                    model.isVisible = true
                }
            }

            self.scheduleHide(for: model)
        }
    }

    /// 把弹窗定位到主屏幕。
    private func position(panel: NSPanel, event: BluetoothDeviceEvent) {
        guard let screen = NSScreen.main else {
            return
        }

        let corner = ToastCorner(rawValue: UserDefaults.standard.string(forKey: "toastCorner") ?? "") ?? .topRight
        let frame = screen.visibleFrame
        let width = toastWidth(for: event)
        let height = toastHeight(for: event)

        let size = NSSize(width: width, height: height)
        let card = NSRect(origin: corner.origin(in: frame, size: size), size: size)
        panel.setFrame(card.insetBy(dx: -ToastLayout.panelInset, dy: -ToastLayout.panelInset), display: true)
    }

    /// 安排弹窗自动隐藏。
    private func scheduleHide(for model: FloatingToastModel) {
        let presentationID = self.presentationID
        let workItem = DispatchWorkItem { [weak self, weak model] in
            guard let self, let model, self.presentationID == presentationID else {
                return
            }

            withAnimation(.easeIn(duration: 0.16)) {
                model.isVisible = false
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self, weak model] in
                guard let self, let model else {
                    return
                }

                if self.model === model && self.presentationID == presentationID {
                    self.panel?.orderOut(nil)
                    self.panel = nil
                    self.model = nil
                }
            }
        }

        hideWorkItem = workItem
        let seconds = ToastCorner.duration(UserDefaults.standard.double(forKey: "toastDuration"))
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: workItem)
    }
}
// =========== newADD end ========
