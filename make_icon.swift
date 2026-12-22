import AppKit
import CoreGraphics
import Foundation

// TinyClip 应用图标生成器：纯 CoreGraphics 矢量绘制，输出 macOS iconset。
// 设计语义：圆角方形底 + 白色剪贴板 + 后方的错位纸片（代表剪贴板历史堆叠）。

private func roundedPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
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
    // 切换到左上角原点，便于按 1024×1024 画布排布
    ctx.translateBy(x: 0, y: s)
    ctx.scaleBy(x: s / 1024, y: -s / 1024)

    // 1) 背景圆角方形
    let bgRect = CGRect(x: 24, y: 24, width: 976, height: 976)
    let bgPath = roundedPath(bgRect, radius: 210)
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    let bgColors = [
        CGColor(red: 0.29, green: 0.56, blue: 1.00, alpha: 1),
        CGColor(red: 0.42, green: 0.36, blue: 0.95, alpha: 1)
    ] as CFArray
    if let grad = CGGradient(colorsSpace: space, colors: bgColors, locations: [0, 1]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: 90, y: 40), end: CGPoint(x: 950, y: 980), options: [])
    }
    // 顶部柔和高光
    let glowColors = [
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.26),
        CGColor(red: 1, green: 1, blue: 1, alpha: 0)
    ] as CFArray
    if let glow = CGGradient(colorsSpace: space, colors: glowColors, locations: [0, 1]) {
        ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 360, y: 130), startRadius: 0,
                               endCenter: CGPoint(x: 360, y: 130), endRadius: 760, options: [])
    }
    ctx.restoreGState()

    // 内描边提升边缘质感
    ctx.addPath(bgPath)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.22))
    ctx.setLineWidth(4)
    ctx.strokePath()

    // 2) 后方错位纸片：表达「多条历史堆叠」
    if detailed {
        func drawPaper(center: CGPoint, angle: CGFloat, color: CGColor) {
            ctx.saveGState()
            ctx.translateBy(x: center.x, y: center.y)
            ctx.rotate(by: angle)
            let r = CGRect(x: -200, y: -245, width: 400, height: 490)
            ctx.setFillColor(color)
            ctx.addPath(roundedPath(r, radius: 32))
            ctx.fillPath()
            ctx.restoreGState()
        }
        drawPaper(center: CGPoint(x: 592, y: 462), angle: -0.15,
                  color: CGColor(red: 0.76, green: 0.84, blue: 1.00, alpha: 1))
        drawPaper(center: CGPoint(x: 560, y: 486), angle: -0.07,
                  color: CGColor(red: 0.90, green: 0.94, blue: 1.00, alpha: 1))
    }

    // 3) 主剪贴板
    let boardRect = CGRect(x: 246, y: 242, width: 448, height: 548)
    let boardPath = roundedPath(boardRect, radius: 46)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 52,
                  color: CGColor(red: 0.06, green: 0.10, blue: 0.35, alpha: 0.30))
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.addPath(boardPath)
    ctx.fillPath()
    ctx.restoreGState()

    // 4) 顶部夹子
    let clipRect = CGRect(x: 418, y: 212, width: 188, height: 82)
    let clipColors = [
        CGColor(red: 0.26, green: 0.46, blue: 0.98, alpha: 1),
        CGColor(red: 0.40, green: 0.34, blue: 0.94, alpha: 1)
    ] as CFArray
    ctx.saveGState()
    ctx.addPath(roundedPath(clipRect, radius: 24))
    ctx.clip()
    if let clipGrad = CGGradient(colorsSpace: space, colors: clipColors, locations: [0, 1]) {
        ctx.drawLinearGradient(clipGrad, start: CGPoint(x: 418, y: 212), end: CGPoint(x: 606, y: 294), options: [])
    }
    ctx.restoreGState()

    // 夹子中央的圆孔
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.addPath(roundedPath(CGRect(x: 488, y: 238, width: 48, height: 30), radius: 15))
    ctx.fillPath()

    // 5) 板面文本线条（仅大尺寸绘制，保证小尺寸简洁）
    if detailed {
        let lines: [(CGFloat, CGFloat)] = [(316, 330), (316, 266), (316, 210)]
        var y: CGFloat = 420
        for (x, width) in lines {
            ctx.setFillColor(CGColor(red: 0.78, green: 0.83, blue: 0.94, alpha: 1))
            ctx.addPath(roundedPath(CGRect(x: x, y: y, width: width, height: 22), radius: 11))
            ctx.fillPath()
            y += 74
        }
    }

    return ctx.makeImage()
}

// 菜单栏模板图标：单色剪影，isTemplate = true 时由系统按明暗自动着色。
// 18pt @2x = 36×36 px，符合 macOS 菜单栏图标规范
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
    // 剪贴板主体
    ctx.setFillColor(ink)
    ctx.addPath(roundedPath(CGRect(x: 5, y: 7, width: 22, height: 22), radius: 3.2))
    ctx.fillPath()
    // 顶部夹子
    ctx.addPath(roundedPath(CGRect(x: 10.5, y: 4, width: 11, height: 5.5), radius: 2))
    ctx.fillPath()

    // 透明镂空：夹子孔与文本线
    ctx.setBlendMode(.destinationOut)
    ctx.setFillColor(ink)
    ctx.addPath(roundedPath(CGRect(x: 13.8, y: 5.3, width: 4.4, height: 2.2), radius: 1.1))
    ctx.fillPath()
    ctx.addPath(roundedPath(CGRect(x: 8.5, y: 13.5, width: 15, height: 1.7), radius: 0.85))
    ctx.fillPath()
    ctx.addPath(roundedPath(CGRect(x: 8.5, y: 18, width: 11, height: 1.7), radius: 0.85))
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
let iconset = outDir.appendingPathComponent("TinyClip.iconset", isDirectory: true)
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
    savePNG(preview, to: outDir.appendingPathComponent("TinyClip-icon.png"))
}
if let menuBar = renderMenuBarIcon() {
    savePNG(menuBar, to: outDir.appendingPathComponent("MenuBarIcon.png"))
}
print("Generated iconset at \(iconset.path)")
