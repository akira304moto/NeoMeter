import Cocoa
import CoreText

// MARK: - 菜单栏图像（两行、右对齐、CoreText 渲染）

enum MenuBarRenderer {
    static let font = NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .semibold)
    static let imageHeight: CGFloat = 22
    static let baselineSpacing: CGFloat = 11

    /// 属性只创建一次并缓存。模板图像只看透明度，颜色由系统按菜单栏明暗自动着色
    static let textAttrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor.black,
        .kern: -0.25
    ]

    /// 下行基线位置：让「大写字高 + 行距」整体在 22pt 高度里垂直居中，并对齐到 0.5pt 像素网格
    static let bottomBaseline: CGFloat = (((imageHeight - (font.capHeight + baselineSpacing)) / 2) * 2).rounded() / 2

    /// 最小宽度按常见最宽值（999 KB/s、99.9 MB/s、999 MB/s）取最大值，防止 KB/s ↔ MB/s 切换时菜单栏抖动
    static let minImageWidth: CGFloat = {
        let samples = ["999 KB/s", "99.9 MB/s", "999 MB/s"]
        var maxW: CGFloat = 0
        for s in samples {
            maxW = max(maxW, measureWidth(s))
        }
        return ceil(maxW)
    }()

    /// 空闲态 "0 KB/s" 缓存图像，避免重复分配
    static let idleImage: NSImage = makeImage(up: "0 KB/s", down: "0 KB/s")

    @inline(__always)
    private static func makeLine(_ text: String) -> (line: CTLine, width: CGFloat) {
        let attr = NSAttributedString(string: text, attributes: textAttrs)
        let line = CTLineCreateWithAttributedString(attr)
        let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        return (line, width)
    }

    static func measureWidth(_ text: String) -> CGFloat {
        makeLine(text).width
    }

    static func makeImage(up: String, down: String) -> NSImage {
        let upLine = makeLine(up)
        let downLine = makeLine(down)
        let width = max(minImageWidth, ceil(max(upLine.width, downLine.width)))
        let image = NSImage(size: NSSize(width: width, height: imageHeight), flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.textMatrix = .identity

            let upX = max(0, rect.width - upLine.width)
            ctx.textPosition = CGPoint(x: upX, y: bottomBaseline + baselineSpacing)
            CTLineDraw(upLine.line, ctx)

            let downX = max(0, rect.width - downLine.width)
            ctx.textPosition = CGPoint(x: downX, y: bottomBaseline)
            CTLineDraw(downLine.line, ctx)
            return true
        }
        image.isTemplate = true
        return image
    }
}
