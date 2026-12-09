import Cocoa
import Darwin

// MARK: - 核心控制器（支持直接运行与扩展子类化）

open class CoreAppController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var timer: Timer?
    private let sampler = NetworkSampler()
    private var lastUptimeNs: UInt64 = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
    private var shownUp = "0 KB/s"
    private var shownDown = "0 KB/s"
    private var launchItem: NSMenuItem!
    private var wakeObserver: NSObjectProtocol?

    open func registerDefaults() {}
    open func populateExtraMenuItems(into menu: NSMenu) {}
    open func didStart() {}
    open func willTerminate() {}
    open func menuWillOpen(_ menu: NSMenu) {}
    open func menuDidClose(_ menu: NSMenu) {}

    public func applicationDidFinishLaunching(_ notification: Notification) {
        // 单实例保护：避免重复运行两个实例导致菜单栏图标重影或辅助功能冲突
        if let bid = Bundle.main.bundleIdentifier {
            let currentPid = ProcessInfo.processInfo.processIdentifier
            let others = NSRunningApplication.runningApplications(withBundleIdentifier: bid)
                .filter { $0.processIdentifier != currentPid }
            if !others.isEmpty {
                NSApp.terminate(nil)
                return
            }
        }

        registerDefaults()

        // 采样初始基线
        _ = sampler.sampleDelta()
        lastUptimeNs = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = MenuBarRenderer.idleImage

        LaunchAgentManager.refreshPathIfNeeded()

        let menu = NSMenu()
        menu.delegate = self

        populateExtraMenuItems(into: menu)

        launchItem = NSMenuItem(
            title: L10n.t("开机自启", "Launch at Login"),
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        launchItem.target = self
        launchItem.state = LaunchAgentManager.isEnabled() ? .on : .off
        menu.addItem(launchItem)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: L10n.t("退出", "Quit"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        ))
        statusItem.menu = menu

        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.resetSamplingState()
        }

        didStart()

        let t = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in self?.tick() }
        t.tolerance = 0.1   // 允许系统合并唤醒，降低 CPU 和能耗
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    @objc private func toggleLaunchAtLogin() {
        let enable = !LaunchAgentManager.isEnabled()
        do {
            try LaunchAgentManager.setEnabled(enable)
        } catch {
            NSSound.beep()
        }
        launchItem.state = LaunchAgentManager.isEnabled() ? .on : .off
    }

    public func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        timer = nil
        if let obs = wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
            wakeObserver = nil
        }
        willTerminate()
    }

    private func resetSamplingState() {
        sampler.resetBaseline()
        _ = sampler.sampleDelta()
        lastUptimeNs = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
        if shownUp != "0 KB/s" || shownDown != "0 KB/s" {
            shownUp = "0 KB/s"
            shownDown = "0 KB/s"
            statusItem.button?.image = MenuBarRenderer.idleImage
        }
    }

    private func tick() {
        autoreleasepool {
            let nowNs = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
            let elapsedNs = nowNs >= lastUptimeNs ? (nowNs - lastUptimeNs) : 0
            let dt = Double(elapsedNs) / 1_000_000_000.0
            lastUptimeNs = nowNs

            // 时钟异常或刚从休眠恢复（间隔 > 5s）时重置基线，避免唤醒后显示虚假速率
            guard dt > 0.05, dt <= 5.0 else {
                sampler.resetBaseline()
                _ = sampler.sampleDelta()
                if shownUp != "0 KB/s" || shownDown != "0 KB/s" {
                    shownUp = "0 KB/s"
                    shownDown = "0 KB/s"
                    statusItem.button?.image = MenuBarRenderer.idleImage
                }
                return
            }

            let delta = sampler.sampleDelta()
            let upText: String
            let downText: String
            if delta.rx == 0 && delta.tx == 0 {
                upText = "0 KB/s"
                downText = "0 KB/s"
            } else {
                upText = formatSpeed(Double(delta.tx) / dt)
                downText = formatSpeed(Double(delta.rx) / dt)
            }

            guard upText != shownUp || downText != shownDown else { return }
            shownUp = upText
            shownDown = downText
            if upText == "0 KB/s" && downText == "0 KB/s" {
                statusItem.button?.image = MenuBarRenderer.idleImage
            } else {
                statusItem.button?.image = MenuBarRenderer.makeImage(up: upText, down: downText)
            }
        }
    }
}
