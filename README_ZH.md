# <img src="Resources/readme_icon.png" width="36" align="absmiddle" alt="NeoMeter"> NeoMeter

[English](README.md) | 中文

一款极简、低能耗的 macOS 菜单栏实时网速监控工具。纯 Swift + Cocoa 原生实现，不显示 Dock 图标，零权限要求、无任何第三方依赖。

## 核心特性

- **仅统计物理网卡**：通过 `getifaddrs` 累加活动状态的物理网卡（`en*`）收发字节数，避免 VPN、隧道或虚拟网卡重复计数，并正确处理 32 位计数器回绕。
- **紧凑防抖排版**：使用等宽数字字体在菜单栏绘制上下两行（上行 / 下行）右对齐模板图，自动适配深浅色模式；常见速率按 `999 KB/s` 固定宽度，仅在超宽数值时临时加宽，避免菜单栏图标左右跳动。
- **智能单位换算**：最小单位 `KB/s`（四舍五入进位，不会出现 `1024 KB/s`）；`KB/s` 取整，`MB/s` 与 `GB/s` 在 100 以下保留一位小数。
- **极低功耗**：1 秒刷新间隔并配合 `0.1s` Timer 容差以合并系统唤醒；每次刷新在 `autoreleasepool` 中及时释放临时对象；数值不变时跳过重绘。
- **开机自启**：勾选「开机自启」会在 `~/Library/LaunchAgents/local.neometer.plist` 创建 LaunchAgent；每次启动自动校验路径，移动 `NeoMeter.app` 后会自动更新。

## 系统要求

- **操作系统**：macOS
- **编译环境**：仅需 Xcode Command Line Tools（`xcode-select --install`），无需安装完整 Xcode
- **系统权限**：无需任何特殊权限

## 构建与运行

```bash
./build.sh              # 编译、签名并在当前目录生成 NeoMeter.app
open NeoMeter.app

./build.sh --install    # 构建后覆盖安装到 /Applications/NeoMeter.app 并自动重启
```

`build.sh` 会自动执行：

1. 运行 `make_icon.swift` 生成 `NeoMeter.icns` 应用图标。
2. 使用 `swiftc -O` 编译源码并组装 `NeoMeter.app`（`LSUIElement = true`，无 Dock 图标）。
3. 在临时目录清理扩展属性并完成本地签名（兼容 iCloud 同步目录）。

## 项目结构

```text
NeoMeter/
├── Sources/
│   ├── L10n.swift          # 本地化辅助
│   └── main.swift          # 网速采集、菜单栏模板图绘制、LaunchAgent 自启与主循环
├── Resources/
│   ├── AppIcon.icns        # macOS 应用图标
│   └── AppIcon.png         # 高清图标预览
├── Tools/
│   └── make_icon.swift     # CoreGraphics 图标回退生成脚本
├── build.sh                # 一键编译、签名与打包/安装脚本
├── README.md               # English README
└── README_ZH.md            # 中文说明文档
```

## 开源协议

本项目采用 [GNU General Public License v3.0](LICENSE) 开源协议。

## 支持与赞助

如果这个项目对你有帮助，欢迎通过 [Buy Me a Coffee](https://buymeacoffee.com/akira304moto) 请作者喝杯咖啡。
