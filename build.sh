#!/bin/bash
# 仅需 Xcode Command Line Tools（xcode-select --install）
# 用法：./build.sh [--install | install | -i]（带安装参数会自动覆盖 /Applications/NeoMeter.app 并重启）
set -e
cd "$(dirname "$0")"

INSTALL=0
for arg in "$@"; do
    case "$arg" in
        --install|install|-i) INSTALL=1 ;;
    esac
done

APP_NAME="NeoMeter.app"
APP="build/$APP_NAME"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

# 优先使用 Resources/AppIcon.icns，缺失时再用 Tools/make_icon.swift 生成
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$APP/Contents/Resources/NeoMeter.icns"
else
    swiftc Tools/make_icon.swift -o /tmp/neometer_make_icon
    (cd /tmp && /tmp/neometer_make_icon)
    mv /tmp/NeoMeter.icns "$APP/Contents/Resources/NeoMeter.icns"
fi

# 编译主程序
swiftc -O Sources/L10n.swift Sources/main.swift -o "$APP/Contents/MacOS/NeoMeter"

cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>NeoMeter</string>
    <key>CFBundleIdentifier</key><string>local.neometer</string>
    <key>CFBundleExecutable</key><string>NeoMeter</string>
    <key>CFBundleIconFile</key><string>NeoMeter</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0.1</string>
    <key>CFBundleVersion</key><string>2</string>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleLocalizations</key>
    <array>
        <string>en</string>
        <string>zh-Hans</string>
    </array>
    <key>LSUIElement</key><true/>
</dict>
</plist>
EOF

# 清理扩展属性并在临时目录签名，避免 iCloud 同步目录导致 codesign detritus 报错
STAGE_DIR=$(mktemp -d)
STAGE="$STAGE_DIR/$APP_NAME"
cp -R "$APP" "$STAGE"
xattr -cr "$STAGE"
xattr -d com.apple.FinderInfo "$STAGE" 2>/dev/null || true
xattr -d "com.apple.fileprovider.fpfs#P" "$STAGE" 2>/dev/null || true

codesign --force --sign - --identifier local.neometer "$STAGE"
codesign --verify --strict "$STAGE" && echo "签名校验通过"

rm -rf "$APP"
mv "$STAGE" "$APP"
rmdir "$STAGE_DIR" 2>/dev/null || true

touch "$APP"
echo "构建完成：$(pwd)/$APP"

if [ "$INSTALL" -eq 1 ]; then
    TARGET="/Applications/$APP_NAME"
    echo "正在安装到 $TARGET ..."
    killall NeoMeter 2>/dev/null || true
    if [ -w "/Applications" ]; then
        rm -rf "$TARGET"
        cp -R "$APP" "$TARGET"
    else
        sudo rm -rf "$TARGET"
        sudo cp -R "$APP" "$TARGET"
    fi
    touch "$TARGET"
    echo "已覆盖安装：$TARGET"
    open "$TARGET"
else
    echo "运行：open $APP"
    echo "安装到应用程序目录：./build.sh --install"
fi
