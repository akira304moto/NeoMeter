import Cocoa

// 生成 NeoMeter.icns
// 设计：深色石墨圆角方块 + 渐变速度仪表环（青 → 品红）+ 中央一对上下箭头

func drawIcon(pixels s: CGFloat) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(s), pixelsHigh: Int(s),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    // macOS 图标留白：内容区约占 824/1024
    let inset = s * 0.098
    let body = NSRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = body.width * 0.2237
    let shape = NSBezierPath(roundedRect: body, xRadius: radius, yRadius: radius)

    // 背景：石墨渐变 + 顶部高光
    NSGraphicsContext.saveGraphicsState()
    shape.addClip()
    NSGradient(colors: [
        NSColor(calibratedRed: 0.17, green: 0.18, blue: 0.25, alpha: 1),
        NSColor(calibratedRed: 0.05, green: 0.05, blue: 0.09, alpha: 1)
    ])!.draw(in: body, angle: -90)
    NSGradient(colors: [
        NSColor(white: 1, alpha: 0.10),
        NSColor(white: 1, alpha: 0.0)
    ])!.draw(in: NSRect(x: body.minX, y: body.midY, width: body.width, height: body.height / 2), angle: -90)
    NSGraphicsContext.restoreGraphicsState()

    // 仪表环参数：从左下 225° 顺时针扫过 270° 到右下 -45°
    let center = NSPoint(x: s / 2, y: s / 2)
    let ringR = s * 0.275
    let ringW = s * 0.075
    let startAngle: CGFloat = 225
    let sweep: CGFloat = 270
    let progress: CGFloat = 0.72   // 点亮的比例

    func point(_ deg: CGFloat) -> NSPoint {
        let r = deg * .pi / 180
        return NSPoint(x: center.x + ringR * cos(r), y: center.y + ringR * sin(r))
    }

    // 暗色底轨
    let track = NSBezierPath()
    track.appendArc(withCenter: center, radius: ringR, startAngle: startAngle,
                    endAngle: startAngle - sweep, clockwise: true)
    track.lineWidth = ringW
    track.lineCapStyle = .round
    NSColor(white: 1, alpha: 0.10).setStroke()
    track.stroke()

    // 渐变进度弧：分段上色（青 → 品红）
    let c0 = (r: CGFloat(0.15), g: CGFloat(0.88), b: CGFloat(1.00))
    let c1 = (r: CGFloat(0.95), g: CGFloat(0.35), b: CGFloat(0.85))
    func color(_ t: CGFloat) -> NSColor {
        NSColor(calibratedRed: c0.r + (c1.r - c0.r) * t,
                green: c0.g + (c1.g - c0.g) * t,
                blue: c0.b + (c1.b - c0.b) * t, alpha: 1)
    }

    let segments = 72
    let litSweep = sweep * progress
    for i in 0..<segments {
        let t0 = CGFloat(i) / CGFloat(segments)
        let t1 = CGFloat(i + 1) / CGFloat(segments)
        let a0 = startAngle - litSweep * t0 + 0.4          // 略微重叠，避免接缝
        let a1 = startAngle - litSweep * t1
        let seg = NSBezierPath()
        seg.appendArc(withCenter: center, radius: ringR, startAngle: a0, endAngle: a1, clockwise: true)
        seg.lineWidth = ringW
        seg.lineCapStyle = .butt
        color((t0 + t1) / 2).setStroke()
        seg.stroke()
    }

    // 两端圆头
    func dot(at p: NSPoint, color: NSColor) {
        color.setFill()
        NSBezierPath(ovalIn: NSRect(x: p.x - ringW / 2, y: p.y - ringW / 2,
                                    width: ringW, height: ringW)).fill()
    }
    dot(at: point(startAngle), color: color(0))
    dot(at: point(startAngle - litSweep), color: color(1))

    // 中央：并排的上传 / 下载箭头
    func arrow(cx: CGFloat, up: Bool, alpha: CGFloat) {
        let h = s * 0.085
        let head = s * 0.06
        let x = cx * s, y = s / 2
        let p = NSBezierPath()
        p.lineWidth = s * 0.04
        p.lineCapStyle = .round
        p.lineJoinStyle = .round
        if up {
            p.move(to: NSPoint(x: x, y: y - h))
            p.line(to: NSPoint(x: x, y: y + h))
            p.move(to: NSPoint(x: x - head, y: y + h - head))
            p.line(to: NSPoint(x: x, y: y + h))
            p.line(to: NSPoint(x: x + head, y: y + h - head))
        } else {
            p.move(to: NSPoint(x: x, y: y + h))
            p.line(to: NSPoint(x: x, y: y - h))
            p.move(to: NSPoint(x: x - head, y: y - h + head))
            p.line(to: NSPoint(x: x, y: y - h))
            p.line(to: NSPoint(x: x + head, y: y - h + head))
        }
        NSColor(white: 1, alpha: alpha).setStroke()
        p.stroke()
    }
    arrow(cx: 0.42, up: true,  alpha: 1.0)
    arrow(cx: 0.58, up: false, alpha: 0.65)

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

// 直接封装标准 Apple ICNS 容器（PNG 块），不依赖 iconutil，兼容 iCloud 同步目录
let chunks: [(String, CGFloat)] = [
    ("icp4", 16), ("icp5", 32), ("icp6", 64),
    ("ic07", 128), ("ic08", 256), ("ic09", 512), ("ic10", 1024),
    ("ic11", 32), ("ic12", 64), ("ic13", 256), ("ic14", 512)
]

var body = Data()
var pngCache: [Int: Data] = [:]
for (tag, px) in chunks {
    let key = Int(px)
    let png = pngCache[key] ?? {
        let data = drawIcon(pixels: px).representation(using: .png, properties: [:])!
        pngCache[key] = data
        return data
    }()
    body.append(contentsOf: tag.utf8)
    var chunkLen = UInt32(8 + png.count).bigEndian
    body.append(Data(bytes: &chunkLen, count: 4))
    body.append(png)
}

var icns = Data("icns".utf8)
var totalLen = UInt32(8 + body.count).bigEndian
icns.append(Data(bytes: &totalLen, count: 4))
icns.append(body)
try icns.write(to: URL(fileURLWithPath: "NeoMeter.icns"))
print("已生成 NeoMeter.icns")
