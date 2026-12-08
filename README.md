# <img src="Resources/readme_icon.png" width="36" align="absmiddle" alt="NeoMeter"> NeoMeter

English | [中文](README_ZH.md)

A minimalist, ultra-low-power macOS menu bar network speed monitor. Built natively with pure Swift and Cocoa, it runs without a Dock icon, requires zero special permissions, and has no third-party dependencies.

## Key Features

- **Physical Interfaces Only**: Uses `getifaddrs` to aggregate bytes across active physical network interfaces (`en*`), preventing double-counting from VPNs, tunnels, or virtual adapters while safely handling 32-bit counter wraparound.
- **Compact, Jitter-Free Layout**: Renders a crisp two-line (upload / download) right-aligned template image in the menu bar with monospaced digits that automatically adapts to Light and Dark Mode. Width is anchored to `999 KB/s` and expands temporarily only for wider values so adjacent menu bar icons never jump around.
- **Smart Unit Formatting**: Uses `KB/s` as the floor unit with clean rounding (never displaying `1024 KB/s`); `KB/s` displays whole numbers while `MB/s` and `GB/s` keep one decimal place below 100.
- **Minimal Energy Footprint**: Refreshes every 1 second with a `0.1s` timer tolerance for system wake coalescing, wraps each tick in an `autoreleasepool`, and skips redrawing whenever formatted values are unchanged.
- **Launch at Login**: Toggling **Launch at Login** manages `~/Library/LaunchAgents/local.neometer.plist` and automatically repairs the executable path if `NeoMeter.app` is moved.

## Requirements

- **Operating System**: macOS
- **Build Tools**: Xcode Command Line Tools only (`xcode-select --install`); full Xcode is not required
- **Permissions**: None required

## Build & Run

```bash
./build.sh              # Compile, sign, and generate NeoMeter.app in the current directory
open NeoMeter.app

./build.sh --install    # Build, install to /Applications/NeoMeter.app, and relaunch
```

`build.sh` automatically:

1. Runs `make_icon.swift` to generate `NeoMeter.icns`.
2. Compiles with `swiftc -O` and packages `NeoMeter.app` (`LSUIElement = true`, no Dock icon).
3. Strips extended attributes in a temporary staging directory and signs the bundle cleanly (iCloud Drive compatible).

## Project Structure

```text
NeoMeter/
├── Sources/
│   ├── L10n.swift          # Localization helper
│   └── main.swift          # Network counter sampling, menu bar rendering & LaunchAgent
├── Resources/
│   ├── AppIcon.icns        # macOS app icon
│   └── AppIcon.png         # High-resolution icon preview
├── Tools/
│   └── make_icon.swift     # CoreGraphics fallback icon generator
├── build.sh                # One-command build, signing & install script
├── README.md               # English documentation
└── README_ZH.md            # Chinese documentation
```

## License

This project is licensed under the [GNU General Public License v3.0](LICENSE).

## Support

If you find this project helpful, feel free to support development on [Buy Me a Coffee](https://buymeacoffee.com/akira304moto).
