import AppKit
import CoreGraphics
import Foundation

// AoiClip 应用图标生成器
// 原创声明：本文件与所生成的全部位图均由纯 CoreGraphics 几何图形绘制，
// 未引用任何第三方图标、字体或图片素材，著作权归作者 Aoiion 所有。
//
// 设计语义：「叠层 · 焦点」——两片错位圆角卡片代表剪贴板历史层叠，
// 前卡片右上角的一枚青蓝圆点代表当前选中 / 已复制，整体去拟物、重留白。

private func roundedPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

private func circlePath(center: CGPoint, radius: CGFloat) -> CGPath {
    CGPath(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius,
                             width: radius * 2, height: radius * 2), transform: nil)
}

private func renderIcon(size: Int, detailed: Bool) -> CGImage? {
    let s = CGFloat(size)
    let space = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high
    // 左上角原点，1024×1024 设计画布
    ctx.translateBy(x: 0, y: s)
    ctx.scaleBy(x: s / 1024, y: -s / 1024)

    // 1) 深青蓝圆角方形底
    let bgRect = CGRect(x: 24, y: 24, width: 976, height: 976)
    let bgPath = roundedPath(bgRect, radius: 224)
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    let bgColors = [
        CGColor(red: 0.08, green: 0.34, blue: 0.44, alpha: 1),
        CGColor(red: 0.14, green: 0.53, blue: 0.63, alpha: 1)
    ] as CFArray
    if let grad = CGGradient(colorsSpace: space, colors: bgColors, locations: [0, 1]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: 120, y: 40), end: CGPoint(x: 900, y: 980), options: [])
    }

    if detailed {
        let glowColors = [
            CGColor(red: 1, green: 1, blue: 1, alpha: 0.14),
            CGColor(red: 1, green: 1, blue: 1, alpha: 0)
        ] as CFArray
        if let glow = CGGradient(colorsSpace: space, colors: glowColors, locations: [0, 1]) {
            ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 320, y: 130), startRadius: 0,
                                   endCenter: CGPoint(x: 320, y: 130), endRadius: 720, options: [])
        }
    }
    ctx.restoreGState()

    // 极细内描边，提升暗色背景下的边缘精致度
    ctx.addPath(bgPath)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: detailed ? 0.16 : 0.10))
    ctx.setLineWidth(3)
    ctx.strokePath()

    // 2) 后方错位卡片：半透明，表达历史层叠
    if detailed {
        let backRect = CGRect(x: 306, y: 232, width: 440, height: 520)
        let backPath = roundedPath(backRect, radius: 56)
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.32))
        ctx.addPath(backPath)
        ctx.fillPath()
        ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.50))
        ctx.setLineWidth(3)
        ctx.addPath(backPath)
        ctx.strokePath()
    }

    // 3) 前方主卡片：纯白，圆角与背景曲率呼应
    let frontRect = CGRect(x: 232, y: 296, width: 440, height: 520)
    let frontPath = roundedPath(frontRect, radius: 56)
    ctx.saveGState()
    if detailed {
        ctx.setShadow(offset: CGSize(width: 0, height: -20), blur: 60,
                      color: CGColor(red: 0.02, green: 0.14, blue: 0.22, alpha: 0.32))
    }
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.addPath(frontPath)
    ctx.fillPath()
    ctx.restoreGState()

    // 4) 焦点圆点：代表当前选中 / 已复制，留白中唯一的视觉锚点
    ctx.setFillColor(CGColor(red: 0.09, green: 0.44, blue: 0.55, alpha: 1))
    ctx.addPath(circlePath(center: CGPoint(x: 588, y: 392), radius: detailed ? 30 : 34))
    ctx.fillPath()

    return ctx.makeImage()
}

// 菜单栏模板图标：单色剪影，isTemplate = true 时由系统按明暗自动着色。
// 18pt @2x = 36×36 px，与 App 图标共享「叠层 · 焦点」语义。
private func renderMenuBarIcon(size: Int = 36) -> CGImage? {
    let s = CGFloat(size)
    let space = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.translateBy(x: 0, y: s)
    ctx.scaleBy(x: s / 32, y: -s / 32)

    let ink = CGColor(red: 0, green: 0, blue: 0, alpha: 1)

    // 后方错位卡片（描边）
    ctx.setStrokeColor(ink)
    ctx.setLineWidth(1.8)
    ctx.addPath(roundedPath(CGRect(x: 10.5, y: 4, width: 16.5, height: 20), radius: 3))
    ctx.strokePath()

    // 前方主卡片（实心）
    ctx.setFillColor(ink)
    ctx.addPath(roundedPath(CGRect(x: 5, y: 8, width: 16.5, height: 20), radius: 3))
    ctx.fillPath()

    // 透明镂空：焦点圆点
    ctx.setBlendMode(.destinationOut)
    ctx.setFillColor(ink)
    ctx.addPath(circlePath(center: CGPoint(x: 17.6, y: 12.6), radius: 1.9))
    ctx.fillPath()
    ctx.setBlendMode(.normal)

    return ctx.makeImage()
}

private func savePNG(_ image: CGImage, to url: URL) {
    let rep = NSBitmapImageRep(cgImage: image)
    guard let data = rep.representation(using: .png, properties: [:]) else { return }
    try? data.write(to: url)
}

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("usage: make_icon <output_dir>\n", stderr)
    exit(1)
}
let outDir = URL(fileURLWithPath: args[1], isDirectory: true)
let iconset = outDir.appendingPathComponent("AoiClip.iconset", isDirectory: true)
try? FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

let specs: [(String, Int, Bool)] = [
    ("icon_16x16.png", 16, false),
    ("icon_16x16@2x.png", 32, false),
    ("icon_32x32.png", 32, false),
    ("icon_32x32@2x.png", 64, false),
    ("icon_128x128.png", 128, true),
    ("icon_128x128@2x.png", 256, true),
    ("icon_256x256.png", 256, true),
    ("icon_256x256@2x.png", 512, true),
    ("icon_512x512.png", 512, true),
    ("icon_512x512@2x.png", 1024, true)
]

for (name, size, detailed) in specs {
    if let image = renderIcon(size: size, detailed: detailed) {
        savePNG(image, to: iconset.appendingPathComponent(name))
    }
}
if let preview = renderIcon(size: 1024, detailed: true) {
    savePNG(preview, to: outDir.appendingPathComponent("AoiClip-icon.png"))
}
if let menuBar = renderMenuBarIcon() {
    savePNG(menuBar, to: outDir.appendingPathComponent("MenuBarIcon.png"))
}
print("Generated iconset at \(iconset.path)")
