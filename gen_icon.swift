import AppKit

let size = 1024
let img = NSImage(size: NSSize(width: size, height: size))
img.lockFocus()
guard let ctx = NSGraphicsContext.current?.cgContext else { exit(1) }

// 圆角矩形（macOS app icon 比例），对角渐变 蓝→紫→粉
let inset = CGFloat(size) * 0.09
let rect = CGRect(x: inset, y: inset, width: CGFloat(size) - 2 * inset, height: CGFloat(size) - 2 * inset)
let radius = rect.width * 0.2237
let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
ctx.saveGState()
ctx.addPath(path)
ctx.clip()
let colors = [
    NSColor(red: 0.13, green: 0.44, blue: 1.00, alpha: 1).cgColor,
    NSColor(red: 0.55, green: 0.28, blue: 0.96, alpha: 1).cgColor,
    NSColor(red: 1.00, green: 0.27, blue: 0.55, alpha: 1).cgColor,
] as CFArray
let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.5, 1])!
ctx.drawLinearGradient(grad, start: CGPoint(x: rect.minX, y: rect.maxY),
                       end: CGPoint(x: rect.maxX, y: rect.minY), options: [])
ctx.restoreGState()

// 白色 timer 符号：手绘圆环 + 顶部旋钮 + 指针（AppKit 坐标，原点左下）
let c = CGPoint(x: CGFloat(size) / 2, y: CGFloat(size) / 2)
let ringR: CGFloat = 268
ctx.setStrokeColor(NSColor.white.cgColor)
ctx.setLineWidth(62)
ctx.setLineCap(.round)
ctx.addArc(center: c, radius: ringR, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
ctx.strokePath()
// 顶部旋钮
ctx.setFillColor(NSColor.white.cgColor)
ctx.fill(CGRect(x: c.x - 27, y: c.y + ringR - 6, width: 54, height: 78))
// 指针（约 10 点方向）
ctx.setLineWidth(62)
ctx.setLineCap(.round)
ctx.move(to: c)
ctx.addLine(to: CGPoint(x: c.x - 122, y: c.y + 112))
ctx.strokePath()

img.unlockFocus()
let tiff = img.tiffRepresentation!
let rep = NSBitmapImageRep(data: tiff)!
let png = rep.representation(using: .png, properties: [:])!
try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
print("wrote \(CommandLine.arguments[1])")
