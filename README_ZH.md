# <img src="Resources/readme_icon.png" width="36" align="absmiddle" alt="NeoMeter"> NeoMeter

[English](README.md) | 中文

一款极简、低能耗的 macOS 菜单栏实时网速监控工具。纯 Swift + Cocoa + CoreText 原生实现，不显示 Dock 图标，零权限要求、无任何第三方依赖。

## 核心特性

- **仅统计物理网卡**：通过 `sysctl(NET_RT_IFLIST2)` 按接口独立采集活动物理网卡（`en*`）的真 64 位链路层计数器（`if_data64`），避免 VPN、隧道或虚拟网卡重复计数，并在网卡插拔、开关或计数器重置时消除 GB/s 假峰值。
- **紧凑防抖排版**：使用 CoreText 与等宽数字字体在菜单栏绘制上下两行（上行 / 下行）右对齐模板图，自动适配深浅色模式；最小宽度覆盖 `999 KB/s`、`99.9 MB/s` 与 `999 MB/s`，避免单位切换时菜单栏跳动。
- **智能单位换算**：最小单位 `KB/s`（四舍五入进位，不会出现 `1024 KB/s`）；`KB/s` 取整，`MB/s` 与 `GB/s` 在 100 以下保留一位小数。
- **极低功耗**：基于单调时钟每 1 秒刷新并配合 `0.1s` Timer 容差；休眠唤醒后自动重置采样基线；每次刷新在 `autoreleasepool` 中释放临时对象，静止 `0 KB/s` 与数值不变时复用缓存图像零分配。
- **开机自启**：勾选「开机自启」会在 `~/Library/LaunchAgents/local.neometer.plist` 创建 LaunchAgent；仅在已注册路径失效时自动修复，避免开发构建误覆盖 `/Applications` 安装项。

## 系统要求

- **操作系统**：macOS
- **编译环境**：仅需 Xcode Command Line Tools（`xcode-select --install`），无需安装完整 Xcode
- **系统权限**：无需任何特殊权限

## 构建与运行

```bash
./build.sh              # 编译、签名并在 build/ 目录生成 NeoMeter.app
open build/NeoMeter.app

./build.sh --install    # 构建后覆盖安装到 /Applications/NeoMeter.app 并自动重启
```

`build.sh` 会自动执行：

1. 优先复用 `Resources/AppIcon.icns`（缺失时运行 `Tools/make_icon.swift` 生成图标）。
2. 使用 `swiftc -O` 编译 `Sources/*.swift` 并组装 `build/NeoMeter.app`（`LSUIElement = true`，无 Dock 图标）。
3. 在临时目录清理扩展属性并完成本地签名（兼容 iCloud 同步目录）。

## 项目结构

```text
NeoMeter/
├── Sources/
│   ├── L10n.swift                # 本地化辅助
│   ├── NetworkMonitor.swift      # 按接口 64 位网速采集与单位格式化
│   ├── MenuBarRenderer.swift     # CoreText 菜单栏模板图绘制与空闲缓存
│   ├── LaunchAgent.swift         # LaunchAgent 开机自启管理
│   ├── CoreAppController.swift   # 主循环、单调时钟采样与休眠唤醒重置
│   └── main.swift                # 程序入口
├── Resources/
│   ├── AppIcon.icns              # macOS 应用图标
│   ├── AppIcon.png               # 高清图标预览
│   └── readme_icon.png           # README 标题图标
├── Tools/
│   └── make_icon.swift           # CoreGraphics 图标回退生成脚本
├── build.sh                      # 一键编译、签名与打包/安装脚本
├── LICENSE                       # GNU GPL v3.0
├── README.md                     # English README
└── README_ZH.md                  # 中文说明文档
```

## 开源协议

本项目采用 [GNU General Public License v3.0](LICENSE) 开源协议。

## 支持与赞助

如果这个项目对你有帮助，欢迎通过 [Buy Me a Coffee](https://buymeacoffee.com/akira304moto) 请作者喝杯咖啡。
