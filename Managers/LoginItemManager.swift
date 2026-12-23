import AppKit
import Combine
import ServiceManagement

protocol LoginItemService: AnyObject {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() throws
}

extension SMAppService: LoginItemService {}

/// 系统状态为唯一来源，用户从系统设置禁用后不会被应用自动重新开启。
final class LoginItemManager: ObservableObject {
    @Published private(set) var status: SMAppService.Status
    @Published private(set) var errorMessage: String?
    private let service: any LoginItemService

    init(service: any LoginItemService = SMAppService.mainApp) {
        self.service = service
        self.status = service.status
    }

    var isRegistered: Bool { status == .enabled || status == .requiresApproval }
    var needsApproval: Bool { status == .requiresApproval }

    var statusText: String {
        switch status {
        case .enabled: return "已开启：登录 Mac 后在菜单栏运行"
        case .requiresApproval: return "等待授权，请在系统登录项中允许"
        case .notRegistered: return "未开启，由你决定是否随登录启动"
        case .notFound: return "无法注册，请从“应用程序”文件夹运行应用"
        @unknown default: return "无法读取登录项状态"
        }
    }

    func refresh() { status = service.status }

    func setEnabled(_ enabled: Bool) {
        errorMessage = nil
        refresh()
        do {
            if enabled {
                if !isRegistered { try service.register() }
            } else if isRegistered {
                try service.unregister()
            }
        } catch {
            errorMessage = "更新登录项失败：\(error.localizedDescription)"
        }
        refresh()
    }

    func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }
}
