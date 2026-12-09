import Foundation

// MARK: - 开机自启（LaunchAgent）

enum LaunchAgentManager {
    static let label = "local.neometer"

    static var plistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(label).plist")
    }

    static func isEnabled() -> Bool {
        FileManager.default.fileExists(atPath: plistURL.path)
    }

    static func setEnabled(_ enabled: Bool, executablePath: String? = Bundle.main.executablePath) throws {
        let fm = FileManager.default
        if enabled {
            guard let exec = executablePath else { return }
            let plist: [String: Any] = [
                "Label": label,
                "ProgramArguments": [exec],
                "RunAtLoad": true,
                "ProcessType": "Interactive"
            ]
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try fm.createDirectory(at: plistURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: plistURL, options: .atomic)
        } else if fm.fileExists(atPath: plistURL.path) {
            try fm.removeItem(at: plistURL)
        }
    }

    /// 仅当已注册的可执行路径失效（被移动/删除）或 plist 损坏时，才用当前路径自动修复，
    /// 避免在运行开发版构建时误劫持 /Applications/NeoMeter.app 的登录项。
    static func refreshPathIfNeeded(executablePath: String? = Bundle.main.executablePath) {
        let fm = FileManager.default
        guard isEnabled(), let exec = executablePath else { return }
        if let dict = NSDictionary(contentsOf: plistURL) as? [String: Any],
           let args = dict["ProgramArguments"] as? [String],
           let registered = args.first,
           !registered.isEmpty {
            if registered == exec || fm.isExecutableFile(atPath: registered) {
                return
            }
        }
        try? setEnabled(true, executablePath: exec)
    }
}
