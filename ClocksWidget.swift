import AppKit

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

// MARK: - 预设配色方案（SodaClock 汽水色系）
// 每套方案：主文字色 / 圆环进度色 / 辅助说明色，追求清爽通透的"汽水感"。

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
    var clockFontSize: CGFloat = 34     // 数字时钟时间字号
    var dateFontSize: CGFloat = 12      // 日期字号
    var pomoNumberFontSize: CGFloat = 38 // 番茄钟中心数字字号
    var pomoRingSize: CGFloat = 130     // 番茄钟窗口/圆环边长
    var pomoRingWidth: CGFloat = 5      // 圆环线宽

    /// 由 text/progress 派生的半透明色，保证任何配色下层次一致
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
        if let s = json["textColor"] as? String {
            t.text = color(from: s, fallback: t.text)
        }
        if let s = json["progressColor"] as? String {
            t.progress = color(from: s, fallback: t.progress)
        }
        t.rebuildDerivedColors()
        if let m = json["durationMinutes"] as? Int, m > 0 { t.durationMinutes = m }
        if let v = json["showClock"] as? Bool { t.showClock = v }
        if let v = json["showPomodoro"] as? Bool { t.showPomodoro = v }
        t.clockFrame = rectFrom(json["clockFrame"] as? String)
        t.pomodoroFrame = rectFrom(json["pomodoroFrame"] as? String)
        if let v = json["clockFontSize"] as? CGFloat, v >= 12 && v <= 80 { t.clockFontSize = v }
        if let v = json["dateFontSize"] as? CGFloat, v >= 8 && v <= 40 { t.dateFontSize = v }
        if let v = json["pomoNumberFontSize"] as? CGFloat, v >= 16 && v <= 90 { t.pomoNumberFontSize = v }
        if let v = json["pomoRingSize"] as? CGFloat, v >= 80 && v <= 400 { t.pomoRingSize = v }
        if let v = json["pomoRingWidth"] as? CGFloat, v >= 1 && v <= 20 { t.pomoRingWidth = v }
        return t
    }

    func save() {
        var dict: [String: Any] = [
            "textColor": hexString(text),
            "progressColor": hexString(progress),
            "durationMinutes": durationMinutes,
            "showClock": showClock,
            "showPomodoro": showPomodoro,
            "clockFontSize": clockFontSize,
            "dateFontSize": dateFontSize,
            "pomoNumberFontSize": pomoNumberFontSize,
            "pomoRingSize": pomoRingSize,
            "pomoRingWidth": pomoRingWidth,
            "说明": "SodaClock：两个时钟可分别拖动/开关，位置、配色与字号自动保存。"
        ]
        if let r = clockFrame { dict["clockFrame"] = rectString(r) }
        if let r = pomodoroFrame { dict["pomodoroFrame"] = rectString(r) }
        if let data = try? JSONSerialization.data(withJSONObject: dict, options: .prettyPrinted) {
            try? data.write(to: configURL())
        }
    }
}

var theme = Theme.load()

// MARK: - 置顶层级
// 屏幕保护层（1000，与屏保同级），可盖住普通 app 窗口。
// 注意：CGWindowLevelKey(rawValue: 14) 是 kCGMaximumWindowLevelKey（2147483631），
// 系统极限层会导致窗口不被正常合成，务必用屏保层（key 13 / .screenSaver = 1000）。
// 更关键的是：ClocksPanel 继承 NSPanel，其 hidesOnDeactivate 默认为 true，
// 点击别的 app 使本 app 失活时窗口会被系统自动隐藏——这才是"切换 app 就消失"的根因，
// 必须在 makePanel 里显式设为 false（开源 SkyLightWindow 用 NSWindow 规避了这一点）。
// CLOCKS_LEVEL 环境变量仅用于自测覆盖。
let kTopLevel: NSWindow.Level = {
    if let s = ProcessInfo.processInfo.environment["CLOCKS_LEVEL"], let v = Int(s) {
        return NSWindow.Level(rawValue: v)
    }
    return .screenSaver
}()

// MARK: - 视图

class ClocksPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { NSApp.terminate(nil) } // ESC
        else { super.keyDown(with: event) }
    }
}

/// 圆环进度条：缺口从 12 点起顺时针扩大，蓝色剩余部分随时间顺时针消退。
/// 用 clockwise:false + endAngle=90+360*progress，视觉上即"顺时针倒计时"。
class CircularProgressView: NSView {
    var progress: CGFloat = 1.0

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

        if progress > 0.001 {
            let sh = NSShadow()
            sh.shadowColor = theme.progress.withAlphaComponent(0.35)
            sh.shadowBlurRadius = 3
            sh.set()
            theme.progress.setStroke()
            let arc = NSBezierPath()
            // 顺时针：从 12 点起，缺口顺时针扩大 => 逆时针绘制剩余弧
            arc.appendArc(withCenter: center, radius: radius,
                          startAngle: 90, endAngle: 90 + 360 * progress, clockwise: false)
            arc.lineWidth = lw
            arc.lineCapStyle = .round
            arc.stroke()
            let noShadow = NSShadow()
            noShadow.shadowBlurRadius = 0
            noShadow.set()
        }
    }
}

/// 圆心数字：分钟大字居中，秒作为右上角小号上标（秒表风格）。
class NumberView: NSView {
    var title: String = "45"
    var fontSize: CGFloat = 38
    var showSeconds = true
    var seconds = "00"

    override func draw(_ dirtyRect: NSRect) {
        let mainAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .medium),
            .foregroundColor: theme.text, .shadow: theme.shadow
        ]
        let main = NSAttributedString(string: title, attributes: mainAttrs)
        let mainSize = main.size()
        let mainX = (bounds.width - mainSize.width) / 2
        let mainY = (bounds.height - mainSize.height) / 2
        main.draw(at: NSPoint(x: mainX, y: mainY))

        // 秒：贴在分钟右上角的小号上标，避免上下堆叠的怪异感
        if showSeconds {
            let secFont = max(10, fontSize * 0.34)
            let subAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: secFont, weight: .regular),
                .foregroundColor: theme.secondary, .shadow: theme.shadow
            ]
            let sub = NSAttributedString(string: ":\(seconds)", attributes: subAttrs)
            let subSize = sub.size()
            let subX = mainX + mainSize.width + 1
            let subY = mainY + mainSize.height - subSize.height - 2
            sub.draw(at: NSPoint(x: subX, y: subY))
        }
    }
}

/// 可拖动容器：按住拖动移动窗口；原地点击（未拖动）触发 onTap。
/// 直接监听 mouseDown/Dragged/Up 并显式 setFrameOrigin，绕开 accessory 窗口首鼠事件丢失。
class DragView: NSView {
    var onTap: (() -> Void)?
    private var dragStartMouse: NSPoint?
    private var dragStartOrigin: NSPoint?
    private var didDrag = false

    /// accessory app 中首鼠事件也要送达，保证点击/拖动在其他 app 激活时生效
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        beginDrag(at: NSEvent.mouseLocation)
    }

    override func mouseDragged(with event: NSEvent) {
        moveDrag(to: NSEvent.mouseLocation)
    }

    override func mouseUp(with event: NSEvent) {
        finishDrag(tap: !didDrag)
    }

    // 拖动核心（屏幕坐标）；抽出来便于自测与复用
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

    /// 所有鼠标事件都归 DragView，避免被子视图（文字/圆环）吞掉
    override func hitTest(_ point: NSPoint) -> NSView? {
        return self
    }

    override func rightMouseDown(with event: NSEvent) {
        // 让 AppKit 显示 view.menu
        super.rightMouseDown(with: event)
    }
}

// MARK: - 设置面板

class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let presetPopup = NSPopUpButton(frame: NSRect(x: 135, y: 501, width: 180, height: 26), pullsDown: false)
    private let textWell = NSColorWell(frame: NSRect(x: 135, y: 461, width: 80, height: 28))
    private let progressWell = NSColorWell(frame: NSRect(x: 135, y: 421, width: 80, height: 28))
    private let durationField = NSTextField(frame: NSRect(x: 155, y: 381, width: 60, height: 24))
    private let clockFontField = NSTextField(frame: NSRect(x: 155, y: 341, width: 60, height: 24))
    private let dateFontField = NSTextField(frame: NSRect(x: 155, y: 301, width: 60, height: 24))
    private let pomoFontField = NSTextField(frame: NSRect(x: 175, y: 261, width: 60, height: 24))
    private let ringSizeField = NSTextField(frame: NSRect(x: 175, y: 221, width: 60, height: 24))
    private var onSave: (() -> Void)?
    private var updating = false

    convenience init(onSave: @escaping () -> Void) {
        let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 340, height: 540),
                           styleMask: [.titled, .closable, .miniaturizable],
                           backing: .buffered, defer: false)
        win.title = "SodaClock · 设置"
        self.init(window: win)
        self.onSave = onSave
        win.delegate = self
        buildUI()
    }

    private func buildUI() {
        guard let root = window?.contentView else { return }

        root.addSubview(makeLabel("预设方案", NSRect(x: 20, y: 505, width: 110, height: 20)))
        presetPopup.addItems(withTitles: ["自定义"] + colorPresets.map { $0.name })
        presetPopup.target = self
        presetPopup.action = #selector(presetChanged)
        root.addSubview(presetPopup)

        root.addSubview(makeLabel("文字颜色", NSRect(x: 20, y: 465, width: 110, height: 20)))
        root.addSubview(makeLabel("圆环颜色", NSRect(x: 20, y: 425, width: 110, height: 20)))
        root.addSubview(makeLabel("倒计时(分钟)", NSRect(x: 20, y: 385, width: 130, height: 20)))
        root.addSubview(makeLabel("时钟字号", NSRect(x: 20, y: 345, width: 130, height: 20)))
        root.addSubview(makeLabel("日期字号", NSRect(x: 20, y: 305, width: 130, height: 20)))
        root.addSubview(makeLabel("番茄钟字号", NSRect(x: 20, y: 265, width: 150, height: 20)))
        root.addSubview(makeLabel("圆环大小", NSRect(x: 20, y: 225, width: 150, height: 20)))

        textWell.color = theme.text
        progressWell.color = theme.progress
        textWell.target = self
        textWell.action = #selector(colorChanged)
        progressWell.target = self
        progressWell.action = #selector(colorChanged)
        root.addSubview(textWell)
        root.addSubview(progressWell)
        selectMatchingPreset()

        durationField.stringValue = String(theme.durationMinutes)
        clockFontField.stringValue = String(Int(theme.clockFontSize))
        dateFontField.stringValue = String(Int(theme.dateFontSize))
        pomoFontField.stringValue = String(Int(theme.pomoNumberFontSize))
        ringSizeField.stringValue = String(Int(theme.pomoRingSize))
        for f in [durationField, clockFontField, dateFontField, pomoFontField, ringSizeField] {
            f.font = NSFont.systemFont(ofSize: 13)
            root.addSubview(f)
        }

        let save = NSButton(title: "保存", target: self, action: #selector(save))
        save.frame = NSRect(x: 60, y: 150, width: 90, height: 28)
        save.bezelStyle = .rounded
        root.addSubview(save)

        let cancel = NSButton(title: "取消", target: self, action: #selector(cancel))
        cancel.frame = NSRect(x: 190, y: 150, width: 90, height: 28)
        cancel.bezelStyle = .rounded
        root.addSubview(cancel)
    }

    private func makeLabel(_ text: String, _ frame: NSRect) -> NSTextField {
        let l = NSTextField(frame: frame)
        l.stringValue = text
        l.isBezeled = false
        l.drawsBackground = false
        l.isEditable = false
        l.isSelectable = false
        l.font = NSFont.systemFont(ofSize: 13)
        l.textColor = .labelColor
        return l
    }

    private func selectMatchingPreset() {
        updating = true
        var idx = 0
        for (i, p) in colorPresets.enumerated() {
            if hexString(p.text) == hexString(textWell.color) &&
               hexString(p.progress) == hexString(progressWell.color) {
                idx = i + 1
                break
            }
        }
        presetPopup.selectItem(at: idx)
        updating = false
    }

    @objc private func presetChanged() {
        guard !updating, presetPopup.indexOfSelectedItem > 0 else { return }
        let p = colorPresets[presetPopup.indexOfSelectedItem - 1]
        updating = true
        textWell.color = p.text
        progressWell.color = p.progress
        updating = false
    }

    @objc private func colorChanged() {
        guard !updating else { return }
        updating = true
        presetPopup.selectItem(at: 0)
        updating = false
    }

    func show() {
        window?.center()
        // 时钟已用系统最高层，设置面板取同级并 orderFrontRegardless 显示在前面
        window?.level = kTopLevel
        window?.orderFrontRegardless()
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        onSave = nil
    }

    @objc private func save() {
        theme.text = textWell.color
        theme.progress = progressWell.color
        theme.rebuildDerivedColors()
        if let m = Int(durationField.stringValue), m > 0 { theme.durationMinutes = m }
        if let v = Double(clockFontField.stringValue) { theme.clockFontSize = min(80, max(12, CGFloat(v))) }
        if let v = Double(dateFontField.stringValue) { theme.dateFontSize = min(40, max(8, CGFloat(v))) }
        if let v = Double(pomoFontField.stringValue) { theme.pomoNumberFontSize = min(90, max(16, CGFloat(v))) }
        if let v = Double(ringSizeField.stringValue) { theme.pomoRingSize = min(400, max(80, CGFloat(v))) }
        theme.save()
        onSave?()
        window?.close()
    }

    @objc private func cancel() {
        window?.close()
    }
}

// MARK: - 主逻辑

class ClocksAppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var clockWindow: ClocksPanel!   // 数字时钟（独立窗口）
    private var pomoWindow: ClocksPanel!    // 番茄钟（独立窗口）
    private var settings: SettingsWindowController?
    private var statusItem: NSStatusItem!
    private var clockToggleItem: NSMenuItem?
    private var pomoToggleItem: NSMenuItem?
    private var tickTimer: Timer?
    private var isSettingsOpen = false

    private var duration: TimeInterval = TimeInterval(theme.durationMinutes * 60)
    private var remaining: TimeInterval = TimeInterval(theme.durationMinutes * 60)
    private var endTime: Date?
    private var isRunning = false

    private var clockLabel: NSTextField!
    private var dateLabel: NSTextField!
    private var progressView: CircularProgressView!
    private var numberView: NumberView!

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

        // 一致性置顶：app 被激活 / 切换 Space 时重新把两个窗口提到最前（事件驱动，非定时器）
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

        // 自测：CLOCKS_SELFTEST=2 打开设置面板并抓图，验证预设方案下拉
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

        // 自测 4：验证拖动位移 / 原地点击切换 / 置顶层级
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

        // 自测 6：验证置顶相关窗口属性（尤其 hidesOnDeactivate 必须为 false）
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

        // 自测 5：持续记录自身窗口真实状态，用于诊断"切换 app 后消失"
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
        // 核心修复：NSPanel 默认 hidesOnDeactivate=true，本 app 一旦失活
        // （点击别的 app）窗口就被系统 orderOut，这正是"切换 app 就消失"的根因。
        w.hidesOnDeactivate = false
        // 参考 SkyLightWindow：允许登录前显示，且不被"循环窗口/切换 app"带走
        w.canBecomeVisibleWithoutLogin = true
        // 拖动交给 DragView 显式处理，避免与系统背景拖动冲突
        w.isMovableByWindowBackground = false
        w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary,
                                .stationary, .ignoresCycle]
        w.contentView = DragView(frame: NSRect(origin: .zero, size: size))
        w.delegate = self
        return w
    }

    private func buildClockWindow() {
        // 布局：日期在上、时间在下，两者水平居中；尺寸随字号自适应
        let width: CGFloat = 260
        let pad: CGFloat = 6
        let dateH = theme.dateFontSize + 6
        let timeH = theme.clockFontSize + 12
        let size = NSSize(width: width, height: dateH + timeH + pad * 2)

        clockWindow = makePanel(size: size)
        let root = clockWindow.contentView!

        // AppKit 坐标原点在左下：时间行在下(靠近底)，日期行在上
        clockLabel = makeLabel(frame: NSRect(x: 0, y: pad, width: width, height: timeH),
                               fontSize: theme.clockFontSize, mono: true, color: theme.text)
        clockLabel.alignment = .center
        root.addSubview(clockLabel)

        dateLabel = makeLabel(frame: NSRect(x: 0, y: pad + timeH, width: width, height: dateH),
                              fontSize: theme.dateFontSize, mono: false, color: theme.secondary)
        dateLabel.alignment = .center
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
        root.addSubview(progressView)

        let inner = NSSize(width: s - 34, height: s - 34)
        numberView = NumberView(frame: NSRect(x: (s - inner.width) / 2,
                                              y: (s - inner.height) / 2,
                                              width: inner.width, height: inner.height))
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
        m.addItem(NSMenuItem.separator())
        let s = NSMenuItem(title: "设置…", action: #selector(openSettings), keyEquivalent: ",")
        s.target = self
        m.addItem(s)
        m.addItem(NSMenuItem.separator())
        m.addItem(NSMenuItem(title: "退出", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        return m
    }

    private func makeLabel(frame: NSRect, fontSize: CGFloat,
                           mono: Bool, color: NSColor) -> NSTextField {
        let label = NSTextField(frame: frame)
        label.font = mono
            ? NSFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .light)
            : NSFont.systemFont(ofSize: fontSize, weight: .regular)
        label.textColor = color
        label.isBezeled = false
        label.drawsBackground = false
        label.isEditable = false
        label.isSelectable = false
        label.shadow = theme.shadow
        return label
    }

    // MARK: 置顶辅助

    private func bringToFront() {
        if theme.showClock { clockWindow.orderFrontRegardless() }
        if theme.showPomodoro { pomoWindow.orderFrontRegardless() }
    }

    // MARK: 开关与位置保存

    @objc private func toggleClock() {
        theme.showClock = !theme.showClock
        if theme.showClock { clockWindow.orderFrontRegardless() }
        else { clockWindow.orderOut(nil) }
        theme.save()
        refreshMenus()
    }

    @objc private func togglePomodoro() {
        theme.showPomodoro = !theme.showPomodoro
        if theme.showPomodoro {
            pomoWindow.orderFrontRegardless()
            updateDisplay()
        } else {
            pomoWindow.orderOut(nil)
        }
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
        clockLabel.stringValue = timeFormatter.string(from: now)
        dateLabel.stringValue = dateFormatter.string(from: now)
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
        settings = SettingsWindowController { [weak self] in
            guard let self = self else { return }
            self.duration = TimeInterval(theme.durationMinutes * 60)
            self.remaining = self.duration
            self.isRunning = false
            self.endTime = nil
            self.applyTheme()
            self.updateDisplay()
            self.isSettingsOpen = false
        }
        settings?.show()
    }

    private func applyTheme() {
        // 颜色
        clockLabel.textColor = theme.text
        dateLabel.textColor = theme.secondary
        clockLabel.shadow = theme.shadow
        dateLabel.shadow = theme.shadow

        // 字号 / 尺寸变化：就地重排，保持窗口左上角位置不变
        let cw = clockWindow.frame
        let newClockH = (theme.dateFontSize + 6) + (theme.clockFontSize + 12) + 12
        let clockTop = cw.origin.y + cw.height
        clockWindow.setFrame(NSRect(x: cw.origin.x, y: clockTop - newClockH,
                                    width: cw.width, height: newClockH), display: true)
        let pad: CGFloat = 6
        let timeH = theme.clockFontSize + 12
        let dateH = theme.dateFontSize + 6
        clockLabel.frame = NSRect(x: 0, y: pad, width: cw.width, height: timeH)
        dateLabel.frame = NSRect(x: 0, y: pad + timeH, width: cw.width, height: dateH)
        clockLabel.font = NSFont.monospacedDigitSystemFont(ofSize: theme.clockFontSize, weight: .medium)
        dateLabel.font = NSFont.systemFont(ofSize: theme.dateFontSize)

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
