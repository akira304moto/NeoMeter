# <img src="Resources/readme_icon.png" width="36" align="absmiddle" alt="NeoMeter"> NeoMeter

English | [中文](README_ZH.md)

A minimalist, ultra-low-power macOS menu bar network speed monitor. Built natively with pure Swift, Cocoa, and CoreText, it runs without a Dock icon, requires zero special permissions, and has no third-party dependencies.

## Key Features

- **Physical Interfaces Only**: Uses `sysctl(NET_RT_IFLIST2)` to read true 64-bit per-interface link-layer counters (`if_data64`) across active physical network interfaces (`en*`), preventing double-counting from VPNs, tunnels, or virtual adapters and eliminating phantom spikes when interfaces connect/disconnect or counters reset.
- **Compact, Jitter-Free Layout**: Renders a crisp two-line (upload / download) right-aligned template image via CoreText with monospaced digits that automatically adapts to Light and Dark Mode. Minimum width accommodates `999 KB/s`, `99.9 MB/s`, and `999 MB/s` without jumping around.
- **Smart Unit Formatting**: Uses `KB/s` as the floor unit with clean rounding (never displaying `1024 KB/s`); `KB/s` displays whole numbers while `MB/s` and `GB/s` keep one decimal place below 100.
- **Minimal Energy Footprint**: Samples against a monotonic uptime clock every 1 second with a `0.1s` timer tolerance, resets cleanly across sleep/wake, wraps each tick in an `autoreleasepool`, and reuses a cached idle image whenever values are `0 KB/s` or unchanged.
- **Launch at Login**: Toggling **Launch at Login** manages `~/Library/LaunchAgents/local.neometer.plist` and automatically repairs the executable path if the registered bundle is moved or deleted.

## Requirements

- **Operating System**: macOS
- **Build Tools**: Xcode Command Line Tools only (`xcode-select --install`); full Xcode is not required
- **Permissions**: None required

## Build & Run

```bash
./build.sh              # Compile, sign, and generate build/NeoMeter.app
open build/NeoMeter.app

./build.sh --install    # Build, install to /Applications/NeoMeter.app, and relaunch
```

`build.sh` automatically:

1. Copies `Resources/AppIcon.icns` (or runs `Tools/make_icon.swift` as a fallback if missing).
2. Compiles `Sources/*.swift` with `swiftc -O` and packages `build/NeoMeter.app` (`LSUIElement = true`, no Dock icon).
3. Strips extended attributes in a temporary staging directory and signs the bundle cleanly (iCloud Drive compatible).

## Project Structure

```text
NeoMeter/
├── Sources/
│   ├── L10n.swift                # Localization helper
│   ├── NetworkMonitor.swift      # Per-interface 64-bit counter sampling & speed formatting
│   ├── MenuBarRenderer.swift     # CoreText menu bar template rendering & idle image cache
│   ├── LaunchAgent.swift         # LaunchAgent plist management
│   ├── CoreAppController.swift   # App lifecycle, monotonic timer & sleep/wake reset
│   └── main.swift                # Entry point
├── Resources/
│   ├── AppIcon.icns              # macOS app icon
│   ├── AppIcon.png               # High-resolution icon preview
│   └── readme_icon.png           # README header icon
├── Tools/
│   └── make_icon.swift           # CoreGraphics fallback icon generator
├── build.sh                      # One-command build, signing & install script
├── LICENSE                       # GNU GPL v3.0
├── README.md                     # English documentation
└── README_ZH.md                  # Chinese documentation
```

## License

This project is licensed under the [GNU General Public License v3.0](LICENSE).

## Support

If you find this project helpful, feel free to support development on [Buy Me a Coffee](https://buymeacoffee.com/akira304moto).
