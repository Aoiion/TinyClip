import AppKit
import CoreGraphics
import Foundation

// 生成 dmg 挂载窗口背景引导图：640×240 pt @2x = 1280×480 px。
// 与 dmg-settings.py 的官方推荐 window_rect ((100,100),(640,280)) 及
// icon_locations (140,120) / (500,120) 严格对齐。

// 用法：make_dmg_background <output.png> [scale]，scale 为 1 或 2（HiDPI）
let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("usage: make_dmg_background <output.png> [scale]\n", stderr)
    exit(1)
}
let scale = args.count >= 3 ? (Int(args[2]) ?? 2) : 2
let width = 640 * scale
let height = 240 * scale
let space = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { exit(1) }

ctx.setAllowsAntialiasing(true)
ctx.setShouldAntialias(true)
ctx.translateBy(x: 0, y: CGFloat(height))
ctx.scaleBy(x: CGFloat(scale), y: -CGFloat(scale)) // 640×240 pt 坐标系，左上角原点

let W: CGFloat = 640
let H: CGFloat = 240

// 背景：柔和青雾渐变，与新图标色系一致
let bgColors = [
    CGColor(red: 0.97, green: 0.985, blue: 0.99, alpha: 1),
    CGColor(red: 0.92, green: 0.955, blue: 0.97, alpha: 1)
] as CFArray
if let grad = CGGradient(colorsSpace: space, colors: bgColors, locations: [0, 1]) {
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: W, y: H), options: [])
}

// 顶部标题带
ctx.saveGState()
ctx.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: W, height: 42), cornerWidth: 0, cornerHeight: 0, transform: nil))
ctx.clip()
let headerColors = [
    CGColor(red: 0.11, green: 0.35, blue: 0.46, alpha: 1),
    CGColor(red: 0.17, green: 0.55, blue: 0.65, alpha: 1)
] as CFArray
if let headerGrad = CGGradient(colorsSpace: space, colors: headerColors, locations: [0, 1]) {
    ctx.drawLinearGradient(headerGrad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: W, y: 42), options: [])
}
ctx.restoreGState()

func drawText(_ text: String, at point: CGPoint, size: CGFloat, bold: Bool, color: CGColor) {
    let font = NSFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor(cgColor: color) ?? .labelColor
    ]
    let str = NSAttributedString(string: text, attributes: attrs)
    let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: true)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx
    str.draw(at: point)
    NSGraphicsContext.restoreGraphicsState()
}

func centeredText(_ text: String, centerX: CGFloat, y: CGFloat, size: CGFloat, bold: Bool, color: CGColor) {
    let font = NSFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular)
    let w = (text as NSString).size(withAttributes: [.font: font]).width
    drawText(text, at: CGPoint(x: centerX - w / 2, y: y), size: size, bold: bold, color: color)
}

let ink = CGColor(red: 0.10, green: 0.20, blue: 0.27, alpha: 1)
let muted = CGColor(red: 0.36, green: 0.46, blue: 0.53, alpha: 1)
let accent = CGColor(red: 0.11, green: 0.42, blue: 0.55, alpha: 1)

centeredText("安装 AoiClip", centerX: W / 2, y: 10, size: 18, bold: true,
             color: CGColor(red: 1, green: 1, blue: 1, alpha: 1))

// 两个图标位的虚线卡片，中心与 icon_locations 对齐
func drawSlot(_ rect: CGRect) {
    ctx.saveGState()
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.72))
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: 16, cornerHeight: 16, transform: nil))
    ctx.fillPath()
    ctx.setStrokeColor(CGColor(red: 0.72, green: 0.78, blue: 0.95, alpha: 1))
    ctx.setLineWidth(1.4)
    ctx.setLineDash(phase: 0, lengths: [6, 5])
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: 16, cornerHeight: 16, transform: nil))
    ctx.strokePath()
    ctx.restoreGState()
}
drawSlot(CGRect(x: 68, y: 52, width: 144, height: 132))
drawSlot(CGRect(x: 428, y: 52, width: 144, height: 132))

// 中间箭头
ctx.saveGState()
ctx.setFillColor(accent)
ctx.addPath(CGPath(roundedRect: CGRect(x: 250, y: 112, width: 130, height: 5), cornerWidth: 2.5, cornerHeight: 2.5, transform: nil))
ctx.fillPath()
ctx.beginPath()
ctx.move(to: CGPoint(x: 366, y: 94))
ctx.addLine(to: CGPoint(x: 390, y: 114.5))
ctx.addLine(to: CGPoint(x: 366, y: 135))
ctx.closePath()
ctx.fillPath()
ctx.restoreGState()

centeredText("拖入", centerX: 320, y: 82, size: 13, bold: true, color: accent)

centeredText("将 AoiClip.app 拖入「应用程序」完成安装", centerX: W / 2, y: 197, size: 13, bold: true, color: ink)
centeredText("首次打开：进入「应用程序」→ 右键 AoiClip.app → 打开", centerX: W / 2, y: 218, size: 11, bold: false, color: muted)

guard let image = ctx.makeImage() else { exit(1) }
let rep = NSBitmapImageRep(cgImage: image)
guard let data = rep.representation(using: .png, properties: [:]) else { exit(1) }

try data.write(to: URL(fileURLWithPath: args[1]))
print("Generated \(args[1]) at \(scale)x")
