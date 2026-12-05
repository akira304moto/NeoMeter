import Cocoa
import Darwin

// MARK: - 网络字节计数

struct NetCounters {
    var rx: UInt64 = 0
    var tx: UInt64 = 0
}

/// 累加所有活动的非回环物理网卡（en*）的收发字节数
func readCounters() -> NetCounters {
    var result = NetCounters()
    var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&ifaddrPtr) == 0, let first = ifaddrPtr else { return result }
    defer { freeifaddrs(ifaddrPtr) }

    var cursor: UnsafeMutablePointer<ifaddrs>? = first
    while let p = cursor {
        defer { cursor = p.pointee.ifa_next }
        let flags = Int32(p.pointee.ifa_flags)
        guard (flags & IFF_UP) != 0, (flags & IFF_LOOPBACK) == 0 else { continue }
        guard let addr = p.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK) else { continue }
        guard let data = p.pointee.ifa_data else { continue }
        // 只统计物理网卡（en*），避免 VPN/隧道重复计数
        // 直接比较 C 字符串，避免每秒为每个接口创建 Swift String
        guard strncmp(p.pointee.ifa_name, "en", 2) == 0 else { continue }
        let ifData = data.assumingMemoryBound(to: if_data.self).pointee
        result.rx &+= UInt64(ifData.ifi_ibytes)
        result.tx &+= UInt64(ifData.ifi_obytes)
    }
    return result
}

// MARK: - 格式化

func formatSpeed(_ bytesPerSec: Double) -> String {
    let units = ["KB", "MB", "GB"]
    // 最小单位是 KB；不足 0.5 KB/s 四舍五入后显示 0 KB/s
    var value = bytesPerSec / 1024
    var idx = 0
    // 四舍五入后达到 1024 就进位，避免出现 "1024 KB/s"
    while value >= 1023.5 && idx < units.count - 1 {
        value /= 1024
        idx += 1
    }
    // KB 不显示小数；MB/GB 在 100 以下保留一位小数，三位数以上不显示
    if idx > 0 && value < 99.95 {
        return String(format: "%.1f %@/s", value, units[idx])
    }
    return String(format: "%.0f %@/s", value, units[idx])
}

// MARK: - 菜单栏图像（两行、右对齐）

let font = NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .semibold)
let paragraph: NSMutableParagraphStyle = {
    let p = NSMutableParagraphStyle()
    p.alignment = .right
    return p
}()

/// 属性只创建一次并缓存。模板图像只看透明度，颜色由系统按菜单栏明暗自动着色
let textAttrs: [NSAttributedString.Key: Any] = [
    .font: font, .foregroundColor: NSColor.black, .paragraphStyle: paragraph,
    .kern: -0.25   // 字距略收紧（单位 pt），想更紧改成 -0.4，恢复默认改成 0
]

/// 按最宽可能的文本固定宽度，避免数字变化时菜单栏抖动
/// 最小宽度按 "999 KB/s" 计算，常见速度下宽度固定；
/// 极少出现更长的文本（如 "1023 MB/s"）时才临时加宽，所以左边不再为罕见情况预留空白
let minImageWidth: CGFloat = {
    let sample = NSAttributedString(string: "999 KB/s", attributes: textAttrs)
    return ceil(sample.size().width)
}()
let imageHeight: CGFloat = 22

/// 按"基线 + 大写字高"来对齐，而不是按文字行框，这样上下视觉边距才一致
let baselineSpacing: CGFloat = 11   // 两行基线间距，想更松/更紧改这里
let lineBoxHeight = ceil(font.ascender - font.descender + font.leading)
/// 下行基线位置：让「大写字高 + 行距」整体在 22pt 高度里垂直居中，并对齐到 0.5pt 像素网格
let bottomBaseline: CGFloat = (((imageHeight - (font.capHeight + baselineSpacing)) / 2) * 2).rounded() / 2

func makeImage(up: String, down: String) -> NSImage {
    let textWidth = max(
        NSAttributedString(string: up, attributes: textAttrs).size().width,
        NSAttributedString(string: down, attributes: textAttrs).size().width
    )
    let width = max(minImageWidth, ceil(textWidth))
    let image = NSImage(size: NSSize(width: width, height: imageHeight), flipped: false) { rect in
        let attrs = textAttrs
        // 行框底边 = 基线 + descender（descender 为负数）；行框从顶部向下排版，所以框高取完整行高
        let downRect = NSRect(x: 0, y: bottomBaseline + font.descender,
                              width: rect.width, height: lineBoxHeight)
        let upRect = downRect.offsetBy(dx: 0, dy: baselineSpacing)
        (up as NSString).draw(in: upRect, withAttributes: attrs)
        (down as NSString).draw(in: downRect, withAttributes: attrs)
        return true
    }
    image.isTemplate = true
    return image
}

// MARK: - 开机自启（LaunchAgent）

let launchAgentLabel = "local.neometer"
var launchAgentURL: URL {
    FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/LaunchAgents/\(launchAgentLabel).plist")
}

func isLaunchAtLoginEnabled() -> Bool {
    FileManager.default.fileExists(atPath: launchAgentURL.path)
}

func setLaunchAtLogin(_ enabled: Bool) throws {
    let fm = FileManager.default
    if enabled {
        guard let exec = Bundle.main.executablePath else { return }
        let plist: [String: Any] = [
            "Label": launchAgentLabel,
            "ProgramArguments": [exec],
            "RunAtLoad": true,
            "ProcessType": "Interactive"
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try fm.createDirectory(at: launchAgentURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: launchAgentURL, options: .atomic)
    } else {
        try? fm.removeItem(at: launchAgentURL)
    }
}

/// 如果已开启自启但 app 被移动过，plist 里的路径会失效，启动时自动更正
func refreshLaunchAgentPathIfNeeded() {
    guard isLaunchAtLoginEnabled(),
          let exec = Bundle.main.executablePath,
          let dict = NSDictionary(contentsOf: launchAgentURL) as? [String: Any],
          let args = dict["ProgramArguments"] as? [String],
          args.first != exec else { return }
    try? setLaunchAtLogin(true)
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var timer: Timer?
    private var last = readCounters()
    private var lastTime = Date()
    private var shownUp = ""
    private var shownDown = ""
    private var launchItem: NSMenuItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = makeImage(up: formatSpeed(0), down: formatSpeed(0))

        refreshLaunchAgentPathIfNeeded()

        let menu = NSMenu()
        launchItem = NSMenuItem(
            title: L10n.t("开机自启", "Launch at Login"),
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        launchItem.target = self
        launchItem.state = isLaunchAtLoginEnabled() ? .on : .off
        menu.addItem(launchItem)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: L10n.t("退出", "Quit"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        ))
        statusItem.menu = menu

        let t = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in self?.tick() }
        t.tolerance = 0.1   // 允许系统合并唤醒，降低 CPU 和能耗
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    @objc private func toggleLaunchAtLogin() {
        let enable = !isLaunchAtLoginEnabled()
        do {
            try setLaunchAtLogin(enable)
        } catch {
            NSSound.beep()
        }
        launchItem.state = isLaunchAtLoginEnabled() ? .on : .off
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        // 每次 tick 的临时对象（String、NSImage 等）立即释放，不等主 runloop 的 pool 排空
        autoreleasepool {
            let now = Date()
            let cur = readCounters()
            let dt = max(now.timeIntervalSince(lastTime), 0.001)

            // 32 位计数器可能回绕，用无符号回绕减法并限制在 32 位内
            let dRx = (cur.rx &- last.rx) & 0xFFFF_FFFF
            let dTx = (cur.tx &- last.tx) & 0xFFFF_FFFF

            last = cur
            lastTime = now

            let upText = formatSpeed(Double(dTx) / dt)
            let downText = formatSpeed(Double(dRx) / dt)

            // 文字没变（例如持续 0 KB/s）就不重绘，省掉一次 NSImage 分配
            guard upText != shownUp || downText != shownDown else { return }
            shownUp = upText
            shownDown = downText
            statusItem.button?.image = makeImage(up: upText, down: downText)
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)   // 不显示 Dock 图标
let delegate = AppDelegate()
app.delegate = delegate
app.run()
