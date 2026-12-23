import Foundation
import Darwin

enum ProcessRunner {
    /// 用临时文件接收输出，避免管道填满后 waitUntilExit 与子进程互相等待。
    static func run(executable: URL, arguments: [String], timeout: TimeInterval = 8,
                    maximumBytes: Int = 16 * 1024 * 1024) throws -> Data {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        guard FileManager.default.createFile(atPath: url.path, contents: nil,
              attributes: [.posixPermissions: 0o600]) else { throw failure("无法创建扫描临时文件") }
        defer { try? FileManager.default.removeItem(at: url) }
        let output = try FileHandle(forWritingTo: url)
        defer { try? output.close() }
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        while process.isRunning {
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            if ProcessInfo.processInfo.systemUptime >= deadline || size > maximumBytes {
                process.terminate()
                if process.isRunning { kill(process.processIdentifier, SIGKILL) }
                process.waitUntilExit()
                throw failure("深度扫描超时或输出过大，可稍后重试")
            }
            Thread.sleep(forTimeInterval: 0.05)
        }
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw failure("系统蓝牙扫描失败") }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= maximumBytes else { throw failure("扫描输出过大") }
        return try Data(contentsOf: url)
    }

    private static func failure(_ message: String) -> NSError {
        NSError(domain: "BluetoothPopup.Scan", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
