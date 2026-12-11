import AppKit
import SwiftUI

// MARK: - 配置路径与工具

func configURL() -> URL {
    Bundle.main.bundleURL.deletingLastPathComponent()
        .appendingPathComponent("ClocksWidget.config.json")
}

func hexString(_ color: NSColor) -> String {
    guard let c = color.usingColorSpace(.deviceRGB) else { return "#000000" }
    return String(format: "#%02X%02X%02X",
                  Int(c.redComponent * 255),
                  Int(c.greenComponent * 255),
                  Int(c.blueComponent * 255))
}

func color(from raw: String, fallback: NSColor) -> NSColor {
    let s = raw.trimmingCharacters(in: .whitespaces).lowercased()
    switch s {
    case "black": return .black
    case "white": return .white
    case "red": return .systemRed
    case "orange": return .systemOrange
    case "blue": return .systemBlue
    case "green": return .systemGreen
    case "gray", "grey": return .systemGray
    default:
        if s.hasPrefix("#") {
            let hex = String(s.dropFirst())
            if hex.count == 6, let v = Int(hex, radix: 16) {
                return NSColor(calibratedRed: CGFloat((v >> 16) & 0xFF) / 255,
                               green: CGFloat((v >> 8) & 0xFF) / 255,
                               blue: CGFloat(v & 0xFF) / 255, alpha: 1)
            }
        }
        return fallback
    }
}

func rectString(_ r: NSRect) -> String {
    String(format: "%.0f,%.0f,%.0f,%.0f", r.origin.x, r.origin.y, r.width, r.height)
}

func rectFrom(_ s: String?) -> NSRect? {
    guard let s = s else { return nil }
    let p = s.split(separator: ",").compactMap { Double($0) }
    guard p.count == 4, p[2] > 0, p[3] > 0 else { return nil }
    return NSRect(x: CGFloat(p[0]), y: CGFloat(p[1]), width: CGFloat(p[2]), height: CGFloat(p[3]))
}

// MARK: - 配色方案（SodaClock 汽水色系）

struct ColorPreset {
    let name: String
    let text: NSColor
    let progress: NSColor
}

let colorPresets: [ColorPreset] = [
    ColorPreset(name: "曜石黑", text: NSColor(calibratedWhite: 0.10, alpha: 1),
                progress: NSColor(calibratedRed: 0.18, green: 0.20, blue: 0.24, alpha: 1)),
    ColorPreset(name: "云朵白", text: NSColor(calibratedWhite: 0.98, alpha: 1),
                progress: NSColor(calibratedWhite: 0.92, alpha: 1)),
    ColorPreset(name: "海盐蓝", text: NSColor(calibratedRed: 0.10, green: 0.42, blue: 0.78, alpha: 1),
                progress: NSColor(calibratedRed: 0.24, green: 0.68, blue: 0.96, alpha: 1)),
    ColorPreset(name: "薄荷苏打", text: NSColor(calibratedRed: 0.05, green: 0.55, blue: 0.52, alpha: 1),
                progress: NSColor(calibratedRed: 0.30, green: 0.85, blue: 0.74, alpha: 1)),
    ColorPreset(name: "蜜桃气泡", text: NSColor(calibratedRed: 0.92, green: 0.32, blue: 0.42, alpha: 1),
                progress: NSColor(calibratedRed: 1.00, green: 0.58, blue: 0.60, alpha: 1)),
    ColorPreset(name: "阳光柠檬", text: NSColor(calibratedRed: 0.85, green: 0.55, blue: 0.06, alpha: 1),
                progress: NSColor(calibratedRed: 1.00, green: 0.78, blue: 0.22, alpha: 1)),
    ColorPreset(name: "葡萄冰", text: NSColor(calibratedRed: 0.45, green: 0.25, blue: 0.72, alpha: 1),
                progress: NSColor(calibratedRed: 0.66, green: 0.45, blue: 0.92, alpha: 1)),
    ColorPreset(name: "落日橘", text: NSColor(calibratedRed: 0.92, green: 0.38, blue: 0.16, alpha: 1),
                progress: NSColor(calibratedRed: 1.00, green: 0.62, blue: 0.32, alpha: 1)),
]

// MARK: - 视觉效果 / 时钟样式

enum ColorEffect: String {
    case solid     // 纯色
    case gradient  // 双色渐变（文字色 → 圆环色）
    case rainbow   // 流动彩虹
}

enum ClockStyle: String {
    case classic   // 经典单行
    case flipCard  // 翻页卡片（静态）
    case flip      // 翻页动画
}

// MARK: - 主题（可变，设置面板保存后实时更新）

struct Theme {
    var text: NSColor = NSColor(calibratedWhite: 0.10, alpha: 1)
    var secondary: NSColor = NSColor(calibratedWhite: 0.10, alpha: 1).withAlphaComponent(0.65)
    var progress: NSColor = NSColor(calibratedRed: 0.18, green: 0.20, blue: 0.24, alpha: 1)
    var track: NSColor = NSColor(calibratedRed: 0.18, green: 0.20, blue: 0.24, alpha: 1).withAlphaComponent(0.16)
    var durationMinutes: Int = 45

    var showClock: Bool = true
    var showPomodoro: Bool = true
    var clockFrame: NSRect? = nil
    var pomodoroFrame: NSRect? = nil

    // 可调字号 / 尺寸
    var clockFontSize: CGFloat = 34
    var dateFontSize: CGFloat = 12
    var pomoNumberFontSize: CGFloat = 38
    var pomoRingSize: CGFloat = 130
    var pomoRingWidth: CGFloat = 5

    // 新增：文字/圆环/日期的着色效果，时钟样式
    var textEffect: ColorEffect = .solid
    var ringEffect: ColorEffect = .solid
    var dateEffect: ColorEffect = .solid
    var clockStyle: ClockStyle = .classic

    mutating func rebuildDerivedColors() {
        secondary = text.withAlphaComponent(0.62)
        track = progress.withAlphaComponent(0.16)
    }

    var shadow: NSShadow {
        let s = NSShadow()
        let c = text.usingColorSpace(.deviceRGB) ?? text
        let lum = 0.299 * c.redComponent + 0.587 * c.greenComponent + 0.114 * c.blueComponent
        let light = lum > 0.5
        s.shadowColor = (light ? NSColor.black : NSColor.white)
            .withAlphaComponent(light ? 0.30 : 0.55)
        s.shadowBlurRadius = 2
        s.shadowOffset = NSSize(width: 0, height: -1)
        return s
    }

    static func load() -> Theme {
        var t = Theme()
        guard let data = try? Data(contentsOf: configURL()),
              let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        else { return t }
        if let s = json["textColor"] as? String { t.text = color(from: s, fallback: t.text) }
        if let s = json["progressColor"] as? String { t.progress = color(from: s, fallback: t.progress) }
        t.rebuildDerivedColors()
        if let m = json["durationMinutes"] as? Int, m > 0 { t.durationMinutes = m }
        // 显隐状态不再持久化：旧版本会把隐藏态写进配置，重启后窗口不出现，用户误以为"显示不了"。
        // 运行时可随时用菜单隐藏；下次启动一律显示。
        t.clockFrame = rectFrom(json["clockFrame"] as? String)
        t.pomodoroFrame = rectFrom(json["pomodoroFrame"] as? String)
        if let v = json["clockFontSize"] as? CGFloat, v >= 12 && v <= 80 { t.clockFontSize = v }
        if let v = json["dateFontSize"] as? CGFloat, v >= 8 && v <= 40 { t.dateFontSize = v }
        if let v = json["pomoNumberFontSize"] as? CGFloat, v >= 16 && v <= 90 { t.pomoNumberFontSize = v }
        if let v = json["pomoRingSize"] as? CGFloat, v >= 80 && v <= 400 { t.pomoRingSize = v }
        if let v = json["pomoRingWidth"] as? CGFloat, v >= 1 && v <= 20 { t.pomoRingWidth = v }
        if let s = json["textEffect"] as? String, let e = ColorEffect(rawValue: s) { t.textEffect = e }
        if let s = json["ringEffect"] as? String, let e = ColorEffect(rawValue: s) { t.ringEffect = e }
        if let s = json["dateEffect"] as? String, let e = ColorEffect(rawValue: s) { t.dateEffect = e }
        if let s = json["clockStyle"] as? String, let e = ClockStyle(rawValue: s) { t.clockStyle = e }
        return t
    }

    func save() {
        var dict: [String: Any] = [
            "textColor": hexString(text),
            "progressColor": hexString(progress),
            "durationMinutes": durationMinutes,
            "clockFontSize": clockFontSize,
            "dateFontSize": dateFontSize,
            "pomoNumberFontSize": pomoNumberFontSize,
            "pomoRingSize": pomoRingSize,
            "pomoRingWidth": pomoRingWidth,
            "textEffect": textEffect.rawValue,
            "ringEffect": ringEffect.rawValue,
            "dateEffect": dateEffect.rawValue,
            "clockStyle": clockStyle.rawValue,
            "说明": "SodaClock：两个时钟可分别拖动/开关，位置、配色、着色效果与字号自动保存。"
        ]
        if let r = clockFrame { dict["clockFrame"] = rectString(r) }
        if let r = pomodoroFrame { dict["pomodoroFrame"] = rectString(r) }
        if let data = try? JSONSerialization.data(withJSONObject: dict, options: .prettyPrinted) {
            try? data.write(to: configURL())
        }
    }
}

var theme = Theme.load()

// MARK: - 置顶层级（沿用已验证的修复）
// kCGMaximumWindowLevelKey(14) 会导致窗口不被合成，必须用屏保层(key 13 / 1000)。
// ClocksPanel 的 hidesOnDeactivate 默认 true，点击别的 app 会被系统隐藏 —— makePanel 显式关闭。
let kTopLevel: NSWindow.Level = {
    if let s = ProcessInfo.processInfo.environment["CLOCKS_LEVEL"], let v = Int(s) {
        return NSWindow.Level(rawValue: v)
    }
    return .screenSaver
}()

// MARK: - 渐变工具

func makeGradient(effect: ColorEffect, phase: CGFloat) -> CGGradient? {
    let rgb = CGColorSpaceCreateDeviceRGB()
    switch effect {
    case .solid:
        return nil
    case .gradient:
        let c1 = (theme.text.usingColorSpace(.deviceRGB) ?? theme.text).cgColor
        let c2 = (theme.progress.usingColorSpace(.deviceRGB) ?? theme.progress).cgColor
        return CGGradient(colorsSpace: rgb, colors: [c1, c2] as CFArray, locations: nil)
    case .rainbow:
        var colors: [CGColor] = []
        for i in 0..<7 {
            let h = (CGFloat(i) / 7 + phase).truncatingRemainder(dividingBy: 1)
            let c = NSColor(deviceHue: h, saturation: 0.82, brightness: 0.96, alpha: 1)
            colors.append((c.usingColorSpace(.deviceRGB) ?? c).cgColor)
        }
        return CGGradient(colorsSpace: rgb, colors: colors as CFArray, locations: nil)
    }
}

/// 用富文本绘制文字：纯色直接画；渐变/彩虹先画白色遮罩，再用 .sourceIn 把渐变填进字形。
func drawAttributedText(_ attr: NSAttributedString, in rect: NSRect,
                        effect: ColorEffect, solid: NSColor,
                        shadow: NSShadow?, phase: CGFloat) {
    let ts = attr.size()
    let dr = NSRect(x: rect.minX + (rect.width - ts.width) / 2,
                    y: rect.minY + (rect.height - ts.height) / 2,
                    width: ts.width, height: ts.height)
    guard ts.width > 0, ts.height > 0 else { return }

    if effect == .solid {
        let a = NSMutableAttributedString(attributedString: attr)
        let all = NSMakeRange(0, a.length)
        a.addAttribute(.foregroundColor, value: solid, range: all)
        if let sh = shadow { a.addAttribute(.shadow, value: sh, range: all) }
        a.draw(in: dr)
        return
    }

    guard let ctx = NSGraphicsContext.current?.cgContext,
          let grad = makeGradient(effect: effect, phase: phase) else {
        let a = NSMutableAttributedString(attributedString: attr)
        a.addAttribute(.foregroundColor, value: solid, range: NSMakeRange(0, a.length))
        a.draw(in: dr)
        return
    }

    ctx.saveGState()
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    let mask = NSMutableAttributedString(attributedString: attr)
    let all = NSMakeRange(0, mask.length)
    mask.addAttribute(.foregroundColor, value: NSColor.white, range: all)
    mask.removeAttribute(.shadow, range: all)
    mask.draw(in: dr)
    ctx.setBlendMode(.sourceIn)
    ctx.addRect(dr); ctx.clip()
    ctx.drawLinearGradient(grad,
                           start: CGPoint(x: dr.minX, y: dr.minY),
                           end: CGPoint(x: dr.maxX, y: dr.minY),
                           options: [])
    ctx.endTransparencyLayer()
    ctx.restoreGState()
}

func drawStyledText(_ s: String, font: NSFont, in rect: NSRect,
                    effect: ColorEffect, solid: NSColor,
                    shadow: NSShadow?, phase: CGFloat) {
    let para = NSMutableParagraphStyle()
    para.alignment = .center
    let attr = NSAttributedString(string: s, attributes: [.font: font, .paragraphStyle: para])
    drawAttributedText(attr, in: rect, effect: effect, solid: solid, shadow: shadow, phase: phase)
}

extension NSBezierPath {
    /// NSBezierPath → CGPath，用于把描边弧转成可裁剪路径以填充渐变
    var cgPath: CGPath {
        let path = CGMutablePath()
        var pts = [CGPoint](repeating: .zero, count: 3)
        for i in 0..<elementCount {
            let type = element(at: i, associatedPoints: &pts)
            switch type {
            case .moveTo: path.move(to: pts[0])
            case .lineTo: path.addLine(to: pts[0])
            case .curveTo: path.addCurve(to: pts[2], control1: pts[0], control2: pts[1])
            case .closePath: path.closeSubpath()
            case .cubicCurveTo, .quadraticCurveTo: break
            @unknown default: break
            }
        }
        return path
    }
}

// MARK: - 视图

class ClocksPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { NSApp.terminate(nil) }
        else { super.keyDown(with: event) }
    }
}

/// 圆环进度条：缺口从 12 点起顺时针扩大，剩余部分随时间顺时针消退。
class CircularProgressView: NSView {
    var progress: CGFloat = 1.0
    var effect: ColorEffect = .solid
    var phase: CGFloat = 0

    override func draw(_ dirtyRect: NSRect) {
        let lw = theme.pomoRingWidth
        let radius = min(bounds.width, bounds.height) / 2 - lw - 3
        guard radius > 0 else { return }
        let center = NSPoint(x: bounds.midX, y: bounds.midY)
        let rect = NSRect(x: center.x - radius, y: center.y - radius,
                          width: radius * 2, height: radius * 2)

        theme.track.setStroke()
        let track = NSBezierPath(ovalIn: rect)
        track.lineWidth = lw
        track.stroke()

        guard progress > 0.001 else { return }
        let arc = NSBezierPath()
        arc.appendArc(withCenter: center, radius: radius,
                      startAngle: 90, endAngle: 90 + 360 * progress, clockwise: false)
        arc.lineWidth = lw
        arc.lineCapStyle = .round

        if effect == .solid {
            let sh = NSShadow()
            sh.shadowColor = theme.progress.withAlphaComponent(0.35)
            sh.shadowBlurRadius = 3
            sh.set()
            theme.progress.setStroke()
            arc.stroke()
            let noShadow = NSShadow()
            noShadow.shadowBlurRadius = 0
            noShadow.set()
        } else if let ctx = NSGraphicsContext.current?.cgContext,
                  let grad = makeGradient(effect: effect, phase: phase) {
            ctx.saveGState()
            ctx.addPath(arc.cgPath)
            ctx.setLineWidth(lw)
            ctx.setLineCap(.round)
            ctx.replacePathWithStrokedPath()
            ctx.clip()
            ctx.drawLinearGradient(grad,
                                   start: CGPoint(x: rect.minX, y: rect.minY),
                                   end: CGPoint(x: rect.maxX, y: rect.maxY),
                                   options: [])
            ctx.restoreGState()
        }
    }
}

/// 单行文字（日期）：支持纯色 / 渐变 / 彩虹
class EffectLabel: NSView {
    var string: String = ""
    var font: NSFont = NSFont.systemFont(ofSize: 12)
    var effect: ColorEffect = .solid
    var solid: NSColor = .labelColor
    var textShadow: NSShadow?
    var phase: CGFloat = 0

    override func draw(_ dirtyRect: NSRect) {
        let para = NSMutableParagraphStyle()
        para.alignment = .center
        let attr = NSAttributedString(string: string, attributes: [.font: font, .paragraphStyle: para])
        drawAttributedText(attr, in: bounds, effect: effect, solid: solid, shadow: textShadow, phase: phase)
    }
}

/// 数字时钟：经典单行 / 翻页卡片 / 翻页动画
class ClockView: NSView {
    var text: String = "00:00:00"
    var style: ClockStyle = .classic
    var fontSize: CGFloat = 34
    var effect: ColorEffect = .solid
    var textShadow: NSShadow?
    var phase: CGFloat = 0

    private var chars: [Character] = []
    private var prevChars: [Character] = []
    private var flipStart: Date?

    func setText(_ s: String) {
        guard s != text else { return }
        if style == .flip {
            let new = Array(s)
            if new.count == chars.count && !chars.isEmpty {
                prevChars = chars
                flipStart = Date()
            } else {
                prevChars = []
                flipStart = nil
            }
            chars = new
        }
        text = s
        needsDisplay = true
    }

    func advanceFlip() {
        if let st = flipStart, Date().timeIntervalSince(st) > 0.34 {
            flipStart = nil
            prevChars = []
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        switch style {
        case .classic:
            let f = NSFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .medium)
            drawStyledText(text, font: f, in: bounds, effect: effect,
                           solid: theme.text, shadow: textShadow, phase: phase)
        case .flipCard, .flip:
            drawFlip()
        }
    }

    private func drawFlip() {
        let arr = Array(text)
        let f = NSFont.monospacedDigitSystemFont(ofSize: fontSize * 0.92, weight: .medium)
        let cw = fontSize * 0.62
        let ch = fontSize * 1.16
        let gap = fontSize * 0.07
        let colonW = fontSize * 0.26
        var total: CGFloat = 0
        for c in arr { total += (c == ":") ? colonW + gap : cw + gap }
        if !arr.isEmpty { total -= gap }
        var x = bounds.midX - total / 2
        let y = bounds.midY - ch / 2

        var animating = false
        var p: CGFloat = 0
        if style == .flip, let st = flipStart {
            p = CGFloat(min(1, max(0, Date().timeIntervalSince(st) / 0.32)))
            animating = p < 1 && prevChars.count == arr.count
        }

        for (i, c) in arr.enumerated() {
            if c == ":" {
                drawStyledText(":", font: f,
                               in: NSRect(x: x, y: y, width: colonW, height: ch),
                               effect: effect, solid: theme.text, shadow: nil, phase: phase)
                x += colonW + gap
            } else {
                let card = NSRect(x: x, y: y, width: cw, height: ch)
                let changed = animating && prevChars[i] != c
                drawFlipCard(card: card, ch: c,
                             old: changed ? prevChars[i] : nil,
                             progress: changed ? p : 1, font: f)
                x += cw + gap
            }
        }
    }

    private func drawFlipCard(card: NSRect, ch: Character, old: Character?,
                              progress: CGFloat, font: NSFont) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let r = max(3, card.width * 0.10)
        let bgPath = NSBezierPath(roundedRect: card, xRadius: r, yRadius: r)

        let sh = NSShadow()
        sh.shadowColor = NSColor.black.withAlphaComponent(0.22)
        sh.shadowBlurRadius = 4
        sh.shadowOffset = NSSize(width: 0, height: -2)
        sh.set()
        NSColor(white: 0.20, alpha: 1).setFill()
        bgPath.fill()
        NSShadow().set()

        let top = NSRect(x: card.minX, y: card.midY, width: card.width, height: card.height / 2)
        let bot = NSRect(x: card.minX, y: card.minY, width: card.width, height: card.height / 2)
        ctx.saveGState()
        bgPath.addClip()
        NSColor(white: 0.27, alpha: 1).setFill(); NSBezierPath(rect: top).fill()
        NSColor(white: 0.17, alpha: 1).setFill(); NSBezierPath(rect: bot).fill()
        NSColor.black.withAlphaComponent(0.55).setFill()
        NSBezierPath(rect: NSRect(x: card.minX, y: card.midY - 0.6, width: card.width, height: 1.2)).fill()
        ctx.restoreGState()

        if let old = old, progress < 1 {
            if progress < 0.5 {
                // 上半：旧数字向内翻（1→0），背后透出新数字
                drawHalf(String(ch), card: card, top: true, scaleY: 1, font: font)
                drawHalf(String(old), card: card, top: false, scaleY: 1, font: font)
                drawHalf(String(old), card: card, top: true, scaleY: 1 - 2 * progress, font: font)
            } else {
                // 下半：新数字从中心翻出（0→1）
                drawHalf(String(ch), card: card, top: true, scaleY: 1, font: font)
                drawHalf(String(old), card: card, top: false, scaleY: 1, font: font)
                drawHalf(String(ch), card: card, top: false, scaleY: 2 * progress - 1, font: font)
            }
        } else {
            drawHalf(String(ch), card: card, top: true, scaleY: 1, font: font)
            drawHalf(String(ch), card: card, top: false, scaleY: 1, font: font)
        }
    }

    private func drawHalf(_ s: String, card: NSRect, top: Bool,
                          scaleY: CGFloat, font: NSFont) {
        guard let ctx = NSGraphicsContext.current?.cgContext, scaleY > 0.001 else { return }
        let half = NSRect(x: card.minX, y: top ? card.midY : card.minY,
                          width: card.width, height: card.height / 2)
        ctx.saveGState()
        ctx.addRect(half); ctx.clip()
        let anchor = card.midY
        ctx.translateBy(x: 0, y: anchor)
        ctx.scaleBy(x: 1, y: scaleY)
        ctx.translateBy(x: 0, y: -anchor)
        drawStyledText(s, font: font, in: card, effect: effect,
                       solid: NSColor.white, shadow: nil, phase: phase)
        ctx.restoreGState()
    }
}

/// 番茄钟圆心：分钟大字 + 秒号小字，同一行基线对齐，整体居中。
class PomoNumberView: NSView {
    var title: String = "45"
    var seconds: String = "00"
    var showSeconds = true
    var fontSize: CGFloat = 38
    var effect: ColorEffect = .solid
    var phase: CGFloat = 0

    override func draw(_ dirtyRect: NSRect) {
        guard !title.isEmpty else { return }
        let mainFont = NSFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .medium)
        let mas = NSMutableAttributedString()
        if showSeconds {
            let secFont = NSFont.monospacedDigitSystemFont(ofSize: max(11, fontSize * 0.42),
                                                           weight: .light)
            mas.append(NSAttributedString(string: title, attributes: [.font: mainFont]))
            mas.append(NSAttributedString(string: ":\(seconds)",
                                          attributes: [.font: secFont,
                                                       .foregroundColor: theme.secondary]))
        } else {
            mas.append(NSAttributedString(string: title, attributes: [.font: mainFont]))
        }
        drawAttributedText(mas, in: bounds, effect: effect,
                           solid: theme.text, shadow: theme.shadow, phase: phase)
    }
}

/// 可拖动容器：按住拖动移动窗口；原地点击触发 onTap。
class DragView: NSView {
    var onTap: (() -> Void)?
    private var dragStartMouse: NSPoint?
    private var dragStartOrigin: NSPoint?
    private var didDrag = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { beginDrag(at: NSEvent.mouseLocation) }
    override func mouseDragged(with event: NSEvent) { moveDrag(to: NSEvent.mouseLocation) }
    override func mouseUp(with event: NSEvent) { finishDrag(tap: !didDrag) }

    func beginDrag(at p: NSPoint) {
        dragStartMouse = p
        dragStartOrigin = window?.frame.origin
        didDrag = false
    }

    func moveDrag(to p: NSPoint) {
        guard let m0 = dragStartMouse, let o0 = dragStartOrigin, let w = window else { return }
        let dx = p.x - m0.x, dy = p.y - m0.y
        if abs(dx) > 2 || abs(dy) > 2 { didDrag = true }
        w.setFrameOrigin(NSPoint(x: o0.x + dx, y: o0.y + dy))
    }

    func finishDrag(tap: Bool) {
        dragStartMouse = nil
        dragStartOrigin = nil
        didDrag = false
        if tap { onTap?() }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { return self }
    override func rightMouseDown(with event: NSEvent) { super.rightMouseDown(with: event) }
}

// MARK: - 设置面板（SwiftUI，自管 NSWindow + NSHostingController）
// 本环境 swiftc 单文件编译不支持 @State/@Published 外部宏，
// 故用 ObservableObject + 手动 objectWillChange.send() 驱动绑定，全部由 @ObservedObject 承载。

private func settingsColor(from c: NSColor) -> Color {
    let x = c.usingColorSpace(.deviceRGB) ?? c
    return Color(red: Double(x.redComponent), green: Double(x.greenComponent),
                 blue: Double(x.blueComponent), opacity: Double(x.alphaComponent))
}

private func settingsNSColor(from c: Color) -> NSColor {
    if #available(macOS 12.0, *) { return NSColor(c) }
    return .blue
}

extension ColorEffect: CaseIterable {}
extension ClockStyle: CaseIterable {}

final class SettingsModel: ObservableObject {
    var onLiveChange: (() -> Void)?
    private var updating = false

    var textColor: Color = settingsColor(from: theme.text) {
        didSet { if !updating { presetName = "自定义" }; notifyChange() }
    }
    var ringColor: Color = settingsColor(from: theme.progress) {
        didSet { if !updating { presetName = "自定义" }; notifyChange() }
    }
    var presetName: String = "自定义" { didSet { notifyChange() } }
    var textEffect: ColorEffect = theme.textEffect { didSet { notifyChange() } }
    var ringEffect: ColorEffect = theme.ringEffect { didSet { notifyChange() } }
    var dateEffect: ColorEffect = theme.dateEffect { didSet { notifyChange() } }
    var clockStyle: ClockStyle = theme.clockStyle { didSet { notifyChange() } }
    var duration: Double = Double(theme.durationMinutes) { didSet { notifyChange() } }
    var clockFontSize: Double = Double(theme.clockFontSize) { didSet { notifyChange() } }
    var dateFontSize: Double = Double(theme.dateFontSize) { didSet { notifyChange() } }
    var pomoFontSize: Double = Double(theme.pomoNumberFontSize) { didSet { notifyChange() } }
    var ringSize: Double = Double(theme.pomoRingSize) { didSet { notifyChange() } }

    /// 每次设置变化都通知 SwiftUI 重绘，并触发主窗口实时预览
    private func notifyChange() {
        objectWillChange.send()
        onLiveChange?()
    }

    init() {
        let t = hexString(theme.text), r = hexString(theme.progress)
        presetName = colorPresets.first(where: { hexString($0.text) == t && hexString($0.progress) == r })?.name ?? "自定义"
    }

    var presetBinding: Binding<String> {
        Binding(get: { self.presetName }, set: { self.applyPreset($0) })
    }

    func applyPreset(_ name: String) {
        guard let p = colorPresets.first(where: { $0.name == name }) else { return }
        updating = true
        textColor = settingsColor(from: p.text)
        ringColor = settingsColor(from: p.progress)
        updating = false
        presetName = name
        notifyChange()
    }
}

private struct SettingsView: View {
    @ObservedObject var model: SettingsModel
    let onSave: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView(.vertical) {
                VStack(spacing: 14) {
                    presetsCard
                    sizeCard
                    effectsCard
                    pomodoroCard
                }
                .padding(16)
            }
            Divider()
            footer
        }
        .frame(width: 440, height: 800)
    }

    // MARK: 顶部品牌头
    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(colors: [.blue, .purple, .pink],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: "timer")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(.white)
            }
            .frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text("SodaClock").font(.system(size: 17, weight: .bold))
                Text("桌面时钟 · 番茄钟").font(.system(size: 11)).foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 14)
    }

    // MARK: 配色预设圆点
    private var presetsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            cardTitle("配色预设", icon: "paintpalette.fill")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 14) {
                ForEach(colorPresets, id: \.name) { p in
                    Button { model.applyPreset(p.name) } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                Circle().fill(settingsColor(from: p.progress)).frame(width: 34, height: 34)
                                Circle().fill(settingsColor(from: p.text)).frame(width: 20, height: 20)
                            }
                            .overlay(
                                Circle().stroke(model.presetName == p.name ? Color.accentColor : Color.clear, lineWidth: 2)
                                    .frame(width: 38, height: 38)
                            )
                            Text(p.name).font(.system(size: 10)).foregroundColor(.secondary).lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .cardStyle()
    }

    // MARK: 着色效果 + 时钟样式
    private var effectsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            cardTitle("着色效果", icon: "sparkles")
            effectSegments(title: "文字", selection: $model.textEffect)
            effectSegments(title: "圆环", selection: $model.ringEffect)
            effectSegments(title: "日期", selection: $model.dateEffect)
            colorRow(title: "文字颜色", color: $model.textColor)
            colorRow(title: "圆环颜色", color: $model.ringColor)
            Divider().padding(.vertical, 2)
            styleSegments(title: "时钟样式", selection: $model.clockStyle)
        }
        .cardStyle()
    }

    // MARK: 字号与尺寸
    private var sizeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            cardTitle("字号与尺寸", icon: "textformat.size")
            sliderRow(title: "时钟字号", value: $model.clockFontSize, range: 12...80, step: 1)
            sliderRow(title: "日期字号", value: $model.dateFontSize, range: 8...40, step: 1)
            sliderRow(title: "番茄钟字号", value: $model.pomoFontSize, range: 16...90, step: 1)
            sliderRow(title: "圆环大小", value: $model.ringSize, range: 80...400, step: 5)
        }
        .cardStyle()
    }

    private var pomodoroCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            cardTitle("番茄钟", icon: "timer.circle.fill")
            sliderRow(title: "倒计时（分钟，保存后生效）", value: $model.duration, range: 1...180, step: 1)
        }
        .cardStyle()
    }

    // MARK: 通用组件
    private func cardTitle(_ title: String, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 11, weight: .semibold)).foregroundColor(.accentColor)
            Text(title).font(.system(size: 12, weight: .semibold))
            Spacer()
        }
    }

    private func effectSegments(title: String, selection: Binding<ColorEffect>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 11)).foregroundColor(.secondary)
            HStack(spacing: 4) {
                ForEach(ColorEffect.allCases, id: \.self) { e in
                    segmentButton(label: effectName(e), selected: selection.wrappedValue == e) { selection.wrappedValue = e }
                }
            }
        }
    }

    private func styleSegments(title: String, selection: Binding<ClockStyle>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 11)).foregroundColor(.secondary)
            HStack(spacing: 4) {
                ForEach(ClockStyle.allCases, id: \.self) { s in
                    segmentButton(label: styleName(s), selected: selection.wrappedValue == s) { selection.wrappedValue = s }
                }
            }
        }
    }

    private func segmentButton(label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label).font(.system(size: 11))
                .frame(maxWidth: .infinity).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7).fill(selected ? Color.accentColor : Color.primary.opacity(0.06)))
                .foregroundColor(selected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private func colorRow(title: String, color: Binding<Color>) -> some View {
        HStack {
            Text(title).font(.system(size: 11)).foregroundColor(.secondary)
            Spacer()
            ColorPicker("", selection: color).frame(width: 46, height: 24)
        }
    }

    private func sliderRow(title: String, value: Binding<Double>, range: ClosedRange<Double>, step: Double) -> some View {
        VStack(spacing: 3) {
            HStack {
                Text(title).font(.system(size: 11))
                Spacer()
                Text("\(Int(value.wrappedValue))")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(.accentColor)
            }
            Slider(value: value, in: range, step: step)
        }
    }

    private func effectName(_ e: ColorEffect) -> String {
        switch e { case .solid: return "纯色"; case .gradient: return "双色渐变"; case .rainbow: return "流动彩虹" }
    }

    private func styleName(_ s: ClockStyle) -> String {
        switch s { case .classic: return "经典"; case .flipCard: return "翻页卡"; case .flip: return "翻页动画" }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Button("取消") { onCancel() }
                .frame(maxWidth: .infinity)
                .controlSize(.large)
            Button("保存") { onSave() }
                .frame(maxWidth: .infinity)
                .controlSize(.large)
                .buttonStyle(.borderedProminent)
        }
        .padding(16)
    }
}

private struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.045)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.primary.opacity(0.06), lineWidth: 1))
    }
}

private extension View {
    func cardStyle() -> some View { self.modifier(CardStyle()) }
}

final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private var onSave: (() -> Void)?
    private var onLiveChange: (() -> Void)?
    private let model = SettingsModel()
    private let originalTheme = theme

    convenience init(onSave: @escaping () -> Void, onLiveChange: @escaping () -> Void) {
        let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 800),
                           styleMask: [.titled, .closable, .miniaturizable],
                           backing: .buffered, defer: false)
        win.title = "SodaClock · 设置"
        self.init(window: win)
        self.onSave = onSave
        self.onLiveChange = onLiveChange
        win.delegate = self
        model.onLiveChange = { [weak self] in self?.livePreview() }
        let view = SettingsView(model: model,
                                onSave: { [weak self] in self?.save() },
                                onCancel: { [weak self] in self?.cancel() })
        let host = NSHostingController(rootView: view)
        host.view.frame = NSRect(x: 0, y: 0, width: 440, height: 800)
        win.contentView = host.view
    }

    func show() {
        window?.center()
        window?.level = kTopLevel
        window?.orderFrontRegardless()
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) { onSave = nil; onLiveChange = nil }

    /// 把当前表单值实时写入 theme 并让主窗口重绘（不持久化、不重置计时器）
    private func livePreview() {
        theme.text = settingsNSColor(from: model.textColor)
        theme.progress = settingsNSColor(from: model.ringColor)
        theme.rebuildDerivedColors()
        theme.textEffect = model.textEffect
        theme.ringEffect = model.ringEffect
        theme.dateEffect = model.dateEffect
        theme.clockStyle = model.clockStyle
        theme.clockFontSize = CGFloat(model.clockFontSize)
        theme.dateFontSize = CGFloat(model.dateFontSize)
        theme.pomoNumberFontSize = CGFloat(model.pomoFontSize)
        theme.pomoRingSize = CGFloat(model.ringSize)
        onLiveChange?()
    }

    private func cancel() {
        theme = originalTheme
        onLiveChange?()
        window?.close()
    }

    private func save() {
        theme.text = settingsNSColor(from: model.textColor)
        theme.progress = settingsNSColor(from: model.ringColor)
        theme.rebuildDerivedColors()
        theme.textEffect = model.textEffect
        theme.ringEffect = model.ringEffect
        theme.dateEffect = model.dateEffect
        theme.clockStyle = model.clockStyle
        theme.durationMinutes = max(1, Int(model.duration))
        theme.clockFontSize = CGFloat(model.clockFontSize)
        theme.dateFontSize = CGFloat(model.dateFontSize)
        theme.pomoNumberFontSize = CGFloat(model.pomoFontSize)
        theme.pomoRingSize = CGFloat(model.ringSize)
        theme.save()
        onSave?()
        window?.close()
    }
}

// MARK: - 主逻辑

class ClocksAppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var clockWindow: ClocksPanel!
    private var pomoWindow: ClocksPanel!
    private var settings: SettingsWindowController?
    private var statusItem: NSStatusItem!
    private var clockToggleItem: NSMenuItem?
    private var pomoToggleItem: NSMenuItem?
    private var tickTimer: Timer?
    private var animTimer: Timer?
    private var phase: CGFloat = 0
    private var isSettingsOpen = false

    private var duration: TimeInterval = TimeInterval(theme.durationMinutes * 60)
    private var remaining: TimeInterval = TimeInterval(theme.durationMinutes * 60)
    private var endTime: Date?
    private var isRunning = false

    private var clockView: ClockView!
    private var dateLabel: EffectLabel!
    private var progressView: CircularProgressView!
    private var numberView: PomoNumberView!

    private let timeFormatter: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss"; return f
    }()
    private let dateFormatter: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd EEEE"
        f.locale = Locale(identifier: "zh_CN"); return f
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        buildClockWindow()
        buildPomodoroWindow()
        buildStatusBar()
        tick()

        tickTimer = Timer.scheduledTimer(timeInterval: 0.2, target: self,
                                         selector: #selector(tick), userInfo: nil, repeats: true)
        RunLoop.main.add(tickTimer!, forMode: .common)

        // 彩虹流动 / 翻页动画的驱动：30fps
        animTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let rainbow = theme.textEffect == .rainbow || theme.ringEffect == .rainbow ||
                          theme.dateEffect == .rainbow
            if rainbow { self.phase = (self.phase + 0.008).truncatingRemainder(dividingBy: 1) }
            self.clockView.phase = self.phase
            self.dateLabel.phase = self.phase
            self.numberView.phase = self.phase
            self.progressView.phase = self.phase
            if theme.clockStyle == .flip { self.clockView.advanceFlip() }
            if rainbow || theme.clockStyle == .flip {
                self.clockView.needsDisplay = true
                self.dateLabel.needsDisplay = true
                self.numberView.needsDisplay = true
                self.progressView.needsDisplay = true
            }
        }
        RunLoop.main.add(animTimer!, forMode: .common)

        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(forName: NSWorkspace.didActivateApplicationNotification,
                       object: nil, queue: .main) { [weak self] _ in self?.bringToFront() }
        nc.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification,
                       object: nil, queue: .main) { [weak self] _ in self?.bringToFront() }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil, queue: .main) { [weak self] _ in self?.bringToFront() }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.savePreview()
        }

        // 自测 2：设置面板抓图
        if ProcessInfo.processInfo.environment["CLOCKS_SELFTEST"] == "2" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                guard let self = self else { return }
                self.openSettings()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    if let v = self.settings?.window?.contentView,
                       let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
                        v.cacheDisplay(in: v.bounds, to: rep)
                        if let data = rep.representation(using: .png, properties: [:]) {
                            try? data.write(to: URL(fileURLWithPath: "/tmp/clocks_preview_settings.png"))
                        }
                    }
                    print("SELFTEST clock=\(theme.showClock) pomo=\(theme.showPomodoro)")
                    exit(0)
                }
            }
        }

        // 自测 4：拖动 / 点击 / 层级
        if ProcessInfo.processInfo.environment["CLOCKS_SELFTEST"] == "4" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                guard let self = self,
                      let dv = self.pomoWindow.contentView as? DragView else { exit(9) }
                let f0 = self.pomoWindow.frame
                let start = NSPoint(x: f0.midX, y: f0.midY)
                dv.beginDrag(at: start)
                dv.moveDrag(to: NSPoint(x: start.x + 40, y: start.y + 30))
                dv.finishDrag(tap: false)
                let f1 = self.pomoWindow.frame
                print("DRAG dx=\(f1.origin.x - f0.origin.x) dy=\(f1.origin.y - f0.origin.y)")
                let r0 = self.isRunning
                dv.beginDrag(at: start)
                dv.finishDrag(tap: true)
                print("TAP running \(r0) -> \(self.isRunning)")
                print("LEVEL=\(kTopLevel.rawValue) clockVisible=\(self.clockWindow.isVisible) pomoVisible=\(self.pomoWindow.isVisible)")
                exit(0)
            }
        }

        // 自测 6：置顶属性
        if ProcessInfo.processInfo.environment["CLOCKS_SELFTEST"] == "6" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                guard let self = self, let w = self.clockWindow else { return }
                print("CHECK level=\(w.level.rawValue) hidesOnDeactivate=\(w.hidesOnDeactivate)")
                print("CHECK canBecomeVisibleWithoutLogin=\(w.canBecomeVisibleWithoutLogin)")
                print("CHECK collectionBehavior=\(w.collectionBehavior.rawValue) canJoinAllSpaces=\(w.collectionBehavior.contains(.canJoinAllSpaces)) stationary=\(w.collectionBehavior.contains(.stationary)) ignoresCycle=\(w.collectionBehavior.contains(.ignoresCycle)) fullScreenAuxiliary=\(w.collectionBehavior.contains(.fullScreenAuxiliary))")
                print("CHECK isVisible=\(w.isVisible) alpha=\(w.alphaValue)")
                exit(0)
            }
        }

        // 自测 5：持续记录窗口真实状态
        if ProcessInfo.processInfo.environment["CLOCKS_SELFTEST"] == "5" {
            let logPath = "/tmp/cw_watch.log"
            try? Data().write(to: URL(fileURLWithPath: logPath))
            var n = 0
            func state(_ w: NSWindow) -> String {
                let on = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
                var res = "onscreen=?"
                for d in on {
                    let num = d[kCGWindowNumber as String] as? Int ?? -1
                    if num == w.windowNumber {
                        res = "onscreen=\(d[kCGWindowIsOnscreen as String] as? Bool ?? false)"
                        break
                    }
                }
                return "visible=\(w.isVisible) level=\(w.level.rawValue) \(res)"
            }
            let watch = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
                n += 1
                let line = "t=\(n) clock[\(state(self.clockWindow))] pomo[\(state(self.pomoWindow))]"
                print(line)
                if let data = (line + "\n").data(using: .utf8),
                   let h = FileHandle(forWritingAtPath: logPath) {
                    h.seekToEndOfFile(); h.write(data); try? h.close()
                }
                if n >= 24 { exit(0) }
            }
            RunLoop.main.add(watch, forMode: .common)
        }

        if ProcessInfo.processInfo.environment["CLOCKS_SELFTEST"] == "3" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                guard let self = self else { return }
                print("initial visible: clock=\(self.clockWindow.isVisible) pomo=\(self.pomoWindow.isVisible)")
                self.toggleClock()
                self.togglePomodoro()
                print("after hide: clock=\(theme.showClock)/\(self.clockWindow.isVisible) pomo=\(theme.showPomodoro)/\(self.pomoWindow.isVisible)")
                self.toggleClock()
                self.togglePomodoro()
                print("after show: clock=\(theme.showClock)/\(self.clockWindow.isVisible) pomo=\(theme.showPomodoro)/\(self.pomoWindow.isVisible)")
                print("config: \(String(data: (try? Data(contentsOf: configURL())) ?? Data(), encoding: .utf8) ?? "none")")
                exit(0)
            }
        }
    }

    private func makePanel(size: NSSize) -> ClocksPanel {
        let w = ClocksPanel(contentRect: NSRect(origin: .zero, size: size),
                            styleMask: [.borderless], backing: .buffered, defer: false)
        w.isOpaque = false
        w.backgroundColor = .clear
        w.hasShadow = false
        w.level = kTopLevel
        w.hidesOnDeactivate = false
        w.canBecomeVisibleWithoutLogin = true
        w.isMovableByWindowBackground = false
        w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary,
                                .stationary, .ignoresCycle]
        w.contentView = DragView(frame: NSRect(origin: .zero, size: size))
        w.delegate = self
        return w
    }

    private func buildClockWindow() {
        let width: CGFloat = 260
        let pad: CGFloat = 6
        let dateH = theme.dateFontSize + 6
        let timeH = theme.clockFontSize + 12
        let size = NSSize(width: width, height: dateH + timeH + pad * 2)

        clockWindow = makePanel(size: size)
        let root = clockWindow.contentView!

        clockView = ClockView(frame: NSRect(x: 0, y: pad, width: width, height: timeH))
        clockView.fontSize = theme.clockFontSize
        clockView.style = theme.clockStyle
        clockView.effect = theme.textEffect
        clockView.textShadow = theme.shadow
        root.addSubview(clockView)

        dateLabel = EffectLabel(frame: NSRect(x: 0, y: pad + timeH, width: width, height: dateH))
        dateLabel.font = NSFont.systemFont(ofSize: theme.dateFontSize)
        dateLabel.effect = theme.dateEffect
        dateLabel.solid = theme.secondary
        dateLabel.textShadow = theme.shadow
        root.addSubview(dateLabel)

        root.menu = makeContextMenu()

        let f = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let defaultFrame = NSRect(x: f.maxX - size.width - 14,
                                  y: f.maxY - size.height - 14,
                                  width: size.width, height: size.height)
        clockWindow.setFrame(theme.clockFrame ?? defaultFrame, display: true)
        if theme.showClock { clockWindow.orderFrontRegardless() }
    }

    private func buildPomodoroWindow() {
        let s = theme.pomoRingSize
        let size = NSSize(width: s, height: s)
        pomoWindow = makePanel(size: size)
        let root = pomoWindow.contentView!

        let pad: CGFloat = 7
        progressView = CircularProgressView(frame: NSRect(x: pad, y: pad,
                                                          width: s - 2 * pad, height: s - 2 * pad))
        progressView.effect = theme.ringEffect
        root.addSubview(progressView)

        let inner = NSSize(width: s - 34, height: s - 34)
        numberView = PomoNumberView(frame: NSRect(x: (s - inner.width) / 2,
                                                  y: (s - inner.height) / 2,
                                                  width: inner.width, height: inner.height))
        numberView.fontSize = theme.pomoNumberFontSize
        numberView.effect = theme.textEffect
        root.addSubview(numberView)

        (root as? DragView)?.onTap = { [weak self] in self?.handleTap() }
        root.menu = makeContextMenu()

        let f = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let defaultFrame = NSRect(x: f.maxX - size.width - 14,
                                  y: f.maxY - size.height - 100,
                                  width: size.width, height: size.height)
        pomoWindow.setFrame(theme.pomodoroFrame ?? defaultFrame, display: true)
        if theme.showPomodoro { pomoWindow.orderFrontRegardless() }
        updateDisplay()
    }

    private func buildStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let b = statusItem.button {
            if let img = NSImage(systemSymbolName: "timer", accessibilityDescription: "SodaClock") {
                b.image = img
            } else {
                b.title = "⏱"
            }
        }
        let m = makeContextMenu()
        clockToggleItem = m.item(withTitle: clockToggleTitle)
        pomoToggleItem = m.item(withTitle: pomodoroToggleTitle)
        statusItem.menu = m
    }

    private var clockToggleTitle: String {
        theme.showClock ? "隐藏数字时钟" : "显示数字时钟"
    }
    private var pomodoroToggleTitle: String {
        theme.showPomodoro ? "隐藏番茄钟" : "显示番茄钟"
    }

    private func makeContextMenu() -> NSMenu {
        let m = NSMenu()
        let c = NSMenuItem(title: clockToggleTitle, action: #selector(toggleClock), keyEquivalent: "")
        c.target = self
        m.addItem(c)
        let p = NSMenuItem(title: pomodoroToggleTitle, action: #selector(togglePomodoro), keyEquivalent: "")
        p.target = self
        m.addItem(p)
        let all = NSMenuItem(title: "显示全部窗口", action: #selector(showAll), keyEquivalent: "")
        all.target = self
        m.addItem(all)
        m.addItem(NSMenuItem.separator())
        let s = NSMenuItem(title: "设置…", action: #selector(openSettings), keyEquivalent: ",")
        s.target = self
        m.addItem(s)
        m.addItem(NSMenuItem.separator())
        m.addItem(NSMenuItem(title: "退出", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        return m
    }

    // MARK: 置顶辅助

    /// 统一显隐入口：显示前先 orderOut 清掉系统可能残留的隐藏态，再强制置前。
    /// 不信任窗口的 isVisible —— hidesOnDeactivate 场景下它会撒谎。
    private func ensureVisible(_ w: NSWindow, show: Bool) {
        w.orderOut(nil)
        if show { w.orderFrontRegardless() }
    }

    private func bringToFront() {
        if theme.showClock {
            if clockWindow.isVisible { clockWindow.orderFrontRegardless() }
            else { ensureVisible(clockWindow, show: true) }
        }
        if theme.showPomodoro {
            if pomoWindow.isVisible { pomoWindow.orderFrontRegardless() }
            else { ensureVisible(pomoWindow, show: true) }
        }
    }

    @objc private func toggleClock() {
        theme.showClock = !theme.showClock
        ensureVisible(clockWindow, show: theme.showClock)
        theme.save()
        refreshMenus()
    }

    @objc private func togglePomodoro() {
        theme.showPomodoro = !theme.showPomodoro
        ensureVisible(pomoWindow, show: theme.showPomodoro)
        if theme.showPomodoro { updateDisplay() }
        theme.save()
        refreshMenus()
    }

    /// 兜底恢复：无论当前状态如何，强制两个窗口都出现。
    @objc private func showAll() {
        theme.showClock = true
        theme.showPomodoro = true
        bringToFront()
        updateDisplay()
        theme.save()
        refreshMenus()
    }

    private func refreshMenus() {
        clockToggleItem?.title = clockToggleTitle
        pomoToggleItem?.title = pomodoroToggleTitle
        clockWindow.contentView?.menu = makeContextMenu()
        pomoWindow.contentView?.menu = makeContextMenu()
    }

    func windowDidMove(_ notification: Notification) {
        guard let w = notification.object as? NSWindow else { return }
        if w === clockWindow { theme.clockFrame = w.frame }
        else if w === pomoWindow { theme.pomodoroFrame = w.frame }
        else { return }
        theme.save()
    }

    // MARK: 时钟与倒计时

    @objc private func tick() {
        let now = Date()
        clockView.setText(timeFormatter.string(from: now))
        dateLabel.string = dateFormatter.string(from: now)
        if isRunning, let end = endTime {
            remaining = max(0, end.timeIntervalSince(now))
            if remaining <= 0 {
                isRunning = false
                endTime = nil
                fireAlert()
            }
            updateDisplay()
        }
    }

    private func updateDisplay() {
        if remaining <= 0 {
            numberView.title = "开始"
            numberView.fontSize = max(16, theme.pomoNumberFontSize * 0.55)
            numberView.showSeconds = false
        } else {
            numberView.title = "\(Int(ceil(remaining / 60)))"
            numberView.fontSize = theme.pomoNumberFontSize
            numberView.showSeconds = true
            let secs = Int(ceil(remaining.truncatingRemainder(dividingBy: 60)))
            numberView.seconds = String(format: "%02d", secs % 60)
        }
        progressView.progress = CGFloat(max(0, min(1, remaining / duration)))
        numberView.needsDisplay = true
        progressView.needsDisplay = true
    }

    @objc private func handleTap() {
        if remaining <= 0 {
            duration = TimeInterval(theme.durationMinutes * 60)
            remaining = duration
            endTime = Date().addingTimeInterval(remaining)
            isRunning = true
        } else if isRunning {
            remaining = max(0, endTime?.timeIntervalSinceNow ?? remaining)
            isRunning = false
            endTime = nil
        } else {
            endTime = Date().addingTimeInterval(remaining)
            isRunning = true
        }
        updateDisplay()
    }

    @objc private func openSettings() {
        isSettingsOpen = true
        settings = SettingsWindowController(
            onSave: { [weak self] in
                guard let self = self else { return }
                self.duration = TimeInterval(theme.durationMinutes * 60)
                self.remaining = self.duration
                self.isRunning = false
                self.endTime = nil
                self.applyTheme()
                self.updateDisplay()
                self.isSettingsOpen = false
            },
            onLiveChange: { [weak self] in
                guard let self = self else { return }
                // 实时预览：只重绘，不重置倒计时、不写盘
                self.applyTheme()
            }
        )
        settings?.show()
    }

    private func applyTheme() {
        clockView.effect = theme.textEffect
        clockView.style = theme.clockStyle
        clockView.fontSize = theme.clockFontSize
        clockView.textShadow = theme.shadow
        dateLabel.effect = theme.dateEffect
        dateLabel.solid = theme.secondary
        dateLabel.font = NSFont.systemFont(ofSize: theme.dateFontSize)
        dateLabel.textShadow = theme.shadow
        numberView.effect = theme.textEffect
        progressView.effect = theme.ringEffect

        // 尺寸变化：就地重排，保持窗口左上角位置不变
        let cw = clockWindow.frame
        let newClockH = (theme.dateFontSize + 6) + (theme.clockFontSize + 12) + 12
        let clockTop = cw.origin.y + cw.height
        clockWindow.setFrame(NSRect(x: cw.origin.x, y: clockTop - newClockH,
                                    width: cw.width, height: newClockH), display: true)
        let pad: CGFloat = 6
        let timeH = theme.clockFontSize + 12
        let dateH = theme.dateFontSize + 6
        clockView.frame = NSRect(x: 0, y: pad, width: cw.width, height: timeH)
        dateLabel.frame = NSRect(x: 0, y: pad + timeH, width: cw.width, height: dateH)

        let pw = pomoWindow.frame
        let s = theme.pomoRingSize
        let pomoTop = pw.origin.y + pw.height
        pomoWindow.setFrame(NSRect(x: pw.origin.x, y: pomoTop - s,
                                   width: s, height: s), display: true)
        let rPad: CGFloat = 7
        progressView.frame = NSRect(x: rPad, y: rPad, width: s - 2 * rPad, height: s - 2 * rPad)
        let inner = s - 34
        numberView.frame = NSRect(x: (s - inner) / 2, y: (s - inner) / 2,
                                  width: inner, height: inner)
        clockView.needsDisplay = true
        dateLabel.needsDisplay = true
        numberView.needsDisplay = true
        progressView.needsDisplay = true
        updateDisplay()
    }

    private func fireAlert() {
        for delay in [0.0, 0.6, 1.2] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                if let s = NSSound(named: "Ping") { s.play() } else { NSSound.beep() }
            }
        }
        bringToFront()
    }

    private func savePreview() {
        capture(clockWindow, to: "/tmp/clocks_preview_clock.png")
        capture(pomoWindow, to: "/tmp/clocks_preview_pomo.png")
    }

    private func capture(_ w: NSWindow, to path: String) {
        guard let v = w.contentView,
              let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return }
        v.cacheDisplay(in: v.bounds, to: rep)
        if let data = rep.representation(using: .png, properties: [:]) {
            try? data.write(to: URL(fileURLWithPath: path))
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = ClocksAppDelegate()
app.delegate = delegate
app.run()
