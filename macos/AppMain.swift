import AppKit
import CoreGraphics
import Foundation

extension NSColor {
    static func from(hex: String, fallback: NSColor) -> NSColor {
        let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else { return fallback }
        return NSColor(srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
                       green: CGFloat((value >> 8) & 0xFF) / 255,
                       blue: CGFloat(value & 0xFF) / 255,
                       alpha: 1)
    }

    var hexString: String {
        guard let color = usingColorSpace(.sRGB) else { return "#000000" }
        return String(format: "#%02X%02X%02X",
                      Int((color.redComponent * 255).rounded()),
                      Int((color.greenComponent * 255).rounded()),
                      Int((color.blueComponent * 255).rounded()))
    }
}

@MainActor
final class InteractiveButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class WidgetView: NSView {
    struct ResizeEdges: OptionSet {
        let rawValue: Int
        static let left = ResizeEdges(rawValue: 1)
        static let right = ResizeEdges(rawValue: 2)
        static let top = ResizeEdges(rawValue: 4)
        static let bottom = ResizeEdges(rawValue: 8)
    }

    var menuProvider: (() -> NSMenu)?
    var layoutHandler: ((NSSize) -> Void)?
    var minimumSizeProvider: ((NSSize) -> NSSize)?
    var resizingAllowed: (() -> Bool)?
    private var trackingArea: NSTrackingArea?
    private(set) var edgeCursorRectCount = 0
    private var resizingEdges: ResizeEdges = []
    private var initialWindowFrame = NSRect.zero
    private var initialMouseLocation = NSPoint.zero
    private lazy var horizontalCursor: NSCursor = .resizeLeftRight
    private lazy var verticalCursor: NSCursor = .resizeUpDown
    private lazy var risingCursor = Self.resizeCursor(angle: .pi / 4)
    private lazy var fallingCursor = Self.resizeCursor(angle: .pi * 3 / 4)

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor(calibratedWhite: 0.02, alpha: 0.80).cgColor
        layer?.cornerRadius = 10
        layer?.borderWidth = 0.5
        layer?.borderColor = NSColor(calibratedWhite: 1, alpha: 0.22).cgColor
        toolTip = "拖动空白处移动；解锁后拖动边缘或四角调整大小"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        super.resetCursorRects()
        edgeCursorRectCount = 0
        guard resizingAllowed?() == true, bounds.width >= 24, bounds.height >= 24 else { return }
        let margin: CGFloat = 12
        addCursorRect(NSRect(x: 0, y: margin, width: margin, height: bounds.height - margin * 2), cursor: horizontalCursor)
        addCursorRect(NSRect(x: bounds.width - margin, y: margin, width: margin, height: bounds.height - margin * 2), cursor: horizontalCursor)
        addCursorRect(NSRect(x: margin, y: 0, width: bounds.width - margin * 2, height: margin), cursor: verticalCursor)
        addCursorRect(NSRect(x: margin, y: bounds.height - margin, width: bounds.width - margin * 2, height: margin), cursor: verticalCursor)
        addCursorRect(NSRect(x: 0, y: 0, width: margin, height: margin), cursor: risingCursor)
        addCursorRect(NSRect(x: bounds.width - margin, y: 0, width: margin, height: margin), cursor: fallingCursor)
        addCursorRect(NSRect(x: 0, y: bounds.height - margin, width: margin, height: margin), cursor: fallingCursor)
        addCursorRect(NSRect(x: bounds.width - margin, y: bounds.height - margin, width: margin, height: margin), cursor: risingCursor)
        edgeCursorRectCount = 8
    }

    func refreshResizeCursorRects() {
        window?.invalidateCursorRects(for: self)
        resetCursorRects()
        resetCursor()
    }

    override func layout() {
        super.layout()
        layoutHandler?(bounds.size)
        window?.invalidateCursorRects(for: self)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area)
        trackingArea = area
    }

    private func edges(at point: NSPoint) -> ResizeEdges {
        let margin: CGFloat = 12
        var edges: ResizeEdges = []
        if point.x <= margin { edges.insert(.left) }
        if point.x >= bounds.width - margin { edges.insert(.right) }
        if point.y <= margin { edges.insert(.bottom) }
        if point.y >= bounds.height - margin { edges.insert(.top) }
        return edges
    }

    private static func resizeCursor(angle: Double) -> NSCursor {
        let size = NSSize(width: 22, height: 22)
        let image = NSImage(size: size, flipped: false) { _ in
            let center = NSPoint(x: 11, y: 11)
            let vector = NSPoint(x: cos(angle), y: sin(angle))
            let perpendicular = NSPoint(x: -vector.y, y: vector.x)
            let first = NSPoint(x: center.x - vector.x * 7, y: center.y - vector.y * 7)
            let second = NSPoint(x: center.x + vector.x * 7, y: center.y + vector.y * 7)
            let path = NSBezierPath()
            path.move(to: first)
            path.line(to: second)
            for (point, direction) in [(first, -1.0), (second, 1.0)] {
                let base = NSPoint(x: point.x - vector.x * 4 * direction, y: point.y - vector.y * 4 * direction)
                path.move(to: NSPoint(x: base.x + perpendicular.x * 3, y: base.y + perpendicular.y * 3))
                path.line(to: point)
                path.line(to: NSPoint(x: base.x - perpendicular.x * 3, y: base.y - perpendicular.y * 3))
            }
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            NSColor.white.setStroke()
            path.lineWidth = 5
            path.stroke()
            NSColor.black.setStroke()
            path.lineWidth = 2.2
            path.stroke()
            return true
        }
        return NSCursor(image: image, hotSpot: NSPoint(x: 11, y: 11))
    }

    private func updateCursor(for point: NSPoint) {
        guard resizingAllowed?() == true else {
            NSCursor.arrow.set()
            return
        }
        let edges = edges(at: point)
        let horizontal = edges.contains(.left) || edges.contains(.right)
        let vertical = edges.contains(.top) || edges.contains(.bottom)
        if horizontal && vertical {
            let rising = (edges.contains(.right) && edges.contains(.top)) || (edges.contains(.left) && edges.contains(.bottom))
            (rising ? risingCursor : fallingCursor).set()
        } else if horizontal {
            horizontalCursor.set()
        } else if vertical {
            verticalCursor.set()
        } else {
            NSCursor.arrow.set()
        }
    }

    func resetCursor() {
        if resizingAllowed?() != true { NSCursor.arrow.set() }
    }

    override func mouseMoved(with event: NSEvent) {
        updateCursor(for: convert(event.locationInWindow, from: nil))
    }

    override func mouseEntered(with event: NSEvent) {
        updateCursor(for: convert(event.locationInWindow, from: nil))
    }

    override func mouseExited(with event: NSEvent) {
        if resizingEdges.isEmpty { NSCursor.arrow.set() }
    }

    override func mouseDown(with event: NSEvent) {
        window?.ignoresMouseEvents = false
        window?.orderFrontRegardless()
        let edges = edges(at: convert(event.locationInWindow, from: nil))
        if !edges.isEmpty, resizingAllowed?() == true, let window {
            resizingEdges = edges
            initialWindowFrame = window.frame
            initialMouseLocation = NSEvent.mouseLocation
        } else {
            window?.performDrag(with: event)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard !resizingEdges.isEmpty, resizingAllowed?() == true, let window else { return }
        let mouse = NSEvent.mouseLocation
        let dx = mouse.x - initialMouseLocation.x
        let dy = mouse.y - initialMouseLocation.y
        var frame = initialWindowFrame
        var width = initialWindowFrame.width
        var height = initialWindowFrame.height
        if resizingEdges.contains(.right) { width = initialWindowFrame.width + dx }
        if resizingEdges.contains(.left) { width = initialWindowFrame.width - dx }
        if resizingEdges.contains(.top) { height = initialWindowFrame.height + dy }
        if resizingEdges.contains(.bottom) { height = initialWindowFrame.height - dy }
        let minimum = minimumSizeProvider?(NSSize(width: width, height: height)) ?? NSSize(width: 120, height: 90)
        width = min(500, max(minimum.width, width))
        height = min(360, max(minimum.height, height))
        if resizingEdges.contains(.left) { frame.origin.x = initialWindowFrame.maxX - width }
        if resizingEdges.contains(.bottom) { frame.origin.y = initialWindowFrame.maxY - height }
        frame.size.width = width
        frame.size.height = height
        window.setFrame(frame, display: true)
    }

    override func mouseUp(with event: NSEvent) {
        resizingEdges = []
        updateCursor(for: convert(event.locationInWindow, from: nil))
    }

    override func rightMouseDown(with event: NSEvent) {
        if let menu = menuProvider?() {
            menu.popUp(positioning: nil, at: .zero, in: self)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var config = SalaryConfig()
    private var holidays = HolidayCalendar()
    private var panel: NSPanel!
    private var widgetView: WidgetView!
    private var brandLabel: NSTextField!
    private var todayValue: NSTextField!
    private var monthValue: NSTextField!
    private var todayTitleLabel: NSTextField!
    private var monthTitleLabel: NSTextField!
    private var statusLabel: NSTextField!
    private var lockButton: NSButton!
    private var settingsButton: NSButton!
    private var settingsWindow: NSWindow?
    private var modeControl: NSSegmentedControl!
    private var salaryLabel: NSTextField!
    private var salaryField: NSTextField!
    private var startField: NSTextField!
    private var endField: NSTextField!
    private var workdayButtons: [NSButton] = []
    private var cornerPopup: NSPopUpButton!
    private var lockCheckbox: NSButton!
    private var backgroundColorWell: NSColorWell!
    private var generalTextColorWell: NSColorWell!
    private var todayTextColorWell: NSColorWell!
    private var todayNumberColorWell: NSColorWell!
    private var monthTextColorWell: NSColorWell!
    private var monthNumberColorWell: NSColorWell!
    private var backgroundOpacitySlider: NSSlider!
    private var textOpacitySlider: NSSlider!
    private var todayTextSizeSlider: NSSlider!
    private var todayNumberSizeSlider: NSSlider!
    private var monthTextSizeSlider: NSSlider!
    private var monthNumberSizeSlider: NSSlider!
    private var backgroundOpacityValue: NSTextField!
    private var textOpacityValue: NSTextField!
    private var todayTextSizeValue: NSTextField!
    private var todayNumberSizeValue: NSTextField!
    private var monthTextSizeValue: NSTextField!
    private var monthNumberSizeValue: NSTextField!
    private var mealCheckbox: NSButton!
    private var mealField: NSTextField!
    private var mealTimeField: NSTextField!
    private var leaveField: NSTextField!
    private var leavePaidControl: NSSegmentedControl!
    private var statusTextField: NSTextField!
    private var statusTextColorWell: NSColorWell!
    private var holidayStatusLabel: NSTextField!
    private var ignoreMovement = false
    private var positionDirty = false
    private var lastPositionSave = Date.distantPast

    private var applicationSupportDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("WorkMotivator", isDirectory: true)
    }

    private var configURL: URL {
        applicationSupportDirectory.appendingPathComponent("config.json")
    }

    private var legacyConfigURLs: [URL] {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return [
            base.appendingPathComponent("牛马打气站", isDirectory: true).appendingPathComponent("config.json"),
            Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("config.json"),
        ]
    }

    private func loadConfiguration() -> SalaryConfig {
        try? FileManager.default.createDirectory(at: applicationSupportDirectory, withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: configURL.path) {
            return SalaryConfig.load(from: configURL)
        }
        for legacyURL in legacyConfigURLs where FileManager.default.fileExists(atPath: legacyURL.path) {
            let config = SalaryConfig.load(from: legacyURL)
            try? config.save(to: configURL)
            return config
        }
        return SalaryConfig()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        config = loadConfiguration()
        let currentYear = SalaryEngine.calendar.component(.year, from: Date())
        holidays = HolidayStore.bundled()
        holidays.merge(HolidayStore.cached(years: [currentYear, currentYear + 1]))
        buildPanel()
        positionPanel()
        constrainPanelToMinimum()
        applyLockState()
        panel.orderFrontRegardless()
        updateAmounts()
        let timer = Timer(timeInterval: 0.1, target: self, selector: #selector(updateAmounts), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        refreshHolidays()
        if CommandLine.arguments.contains("--self-test") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                self.openSettings()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    self.verifyInterfaceAndExit()
                }
            }
        } else if !config.configured {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                self.openSettings()
            }
        }
    }

    private func verifyInterfaceAndExit() {
        var inputs = 0
        var colorWells = 0
        var sliders = 0
        func inspect(_ view: NSView) {
            for subview in view.subviews {
                if let field = subview as? NSTextField, field.isEditable { inputs += 1 }
                if subview is NSColorWell { colorWells += 1 }
                if subview is NSSlider { sliders += 1 }
                inspect(subview)
            }
        }
        if let content = settingsWindow?.contentView {
            if let tabs = content.subviews.compactMap({ $0 as? NSTabView }).first {
                for item in tabs.tabViewItems {
                    if let view = item.view { inspect(view) }
                }
            } else {
                inspect(content)
            }
        }
        let amountFormatIsValid = todayValue.stringValue.range(of: #"\.[0-9]{2}$"#, options: .regularExpression) != nil
            && monthValue.stringValue.range(of: #"\.[0-9]{2}$"#, options: .regularExpression) != nil
        let todayColorFixed = todayValue.textColor?.hexString == config.todayNumberHex
        let monthColorFixed = monthValue.textColor?.hexString == config.monthNumberHex
        let statusColorFixed = statusLabel.textColor?.hexString == config.statusTextHex
        let colorsAreFixed = todayColorFixed && monthColorFixed && statusColorFixed
        let labelsUpdated = todayTitleLabel.stringValue == "今日已到账" && monthTitleLabel.stringValue == "本月已到账"
        func groupIsVerticallyCentered(_ views: [NSView], headerOffset: CGFloat) -> Bool {
            let minimumY = views.map { $0.frame.minY }.min() ?? 0
            let maximumY = views.map { $0.frame.maxY }.max() ?? 0
            let actualCenter = (minimumY + maximumY) / 2
            let expectedCenter = (statusLabel.frame.maxY + widgetView.bounds.height - headerOffset) / 2
            return abs(actualCenter - expectedCenter) < 1
        }
        func blockIsCentered(_ views: [NSView], upperHalf: Bool, headerOffset: CGFloat) -> Bool {
            let minimumY = views.map { $0.frame.minY }.min() ?? 0
            let maximumY = views.map { $0.frame.maxY }.max() ?? 0
            let actualCenter = (minimumY + maximumY) / 2
            let statusTop = statusLabel.frame.maxY
            let headerBottom = widgetView.bounds.height - headerOffset
            let midpoint = (headerBottom + statusTop) / 2
            let expectedCenter = upperHalf ? (midpoint + headerBottom) / 2 : (statusTop + midpoint) / 2
            return abs(actualCenter - expectedCenter) < 1
        }
        let originalFrame = panel.frame
        let originalConfig = config
        config.corner = "custom"
        config.x = -99999
        config.y = -99999
        positionPanel()
        let visible = NSScreen.main?.visibleFrame ?? NSRect.zero
        let offscreenRecoveryValid = panel.frame.minX >= visible.minX && panel.frame.minY >= visible.minY
            && panel.frame.maxX <= visible.maxX && panel.frame.maxY <= visible.maxY
        panel.setFrame(originalFrame, display: false)
        config = originalConfig
        try? originalConfig.save(to: configURL)
        var testFrame = originalFrame
        testFrame.size = NSSize(width: 210, height: 160)
        panel.setFrame(testFrame, display: false)
        let resizeLayoutValid = widgetView.bounds.width == 210 && widgetView.bounds.height == 160
            && settingsButton.frame.maxX <= widgetView.bounds.width && lockButton.frame.maxX <= widgetView.bounds.width
            && todayValue.frame.minX >= todayTitleLabel.frame.maxX && todayValue.frame.maxX <= widgetView.bounds.width
            && statusLabel.frame.width == 190
        let normalUpperCentered = blockIsCentered([todayTitleLabel!, todayValue!], upperHalf: true, headerOffset: 32)
        let normalLowerCentered = blockIsCentered([monthTitleLabel!, monthValue!], upperHalf: false, headerOffset: 32)
        let normalContentCentered = normalUpperCentered && normalLowerCentered
            && layoutMode(for: testFrame.size) == .inlineRows
        let defaultWidth: CGFloat = 200
        let defaultHeight = twoRowMinimumSize(forWidth: defaultWidth).height
        let defaultUsesTwoRows = layoutMode(for: NSSize(width: defaultWidth, height: defaultHeight)) == .inlineRows
        let narrowWidth = max(80, sideBySideMinimumSize(forWidth: 210).width - 10)
        let narrowUsesStacked = layoutMode(for: NSSize(width: narrowWidth, height: 120)) == .stackedRows
        let stackedMinimum = stackedMinimumSize(forWidth: brandMinimumWidth)
        let stackedSize = NSSize(width: brandMinimumWidth, height: max(160, stackedMinimum.height + 10))
        var stackedFrame = originalFrame
        stackedFrame.size = stackedSize
        panel.setFrame(stackedFrame, display: false)
        let stackedHeaderOffset = headerMetrics(forWidth: stackedSize.width).contentOffset
        let stackedLayoutValid = layoutMode(for: stackedSize) == .stackedRows
            && todayTitleLabel.frame.minY >= todayValue.frame.maxY
            && monthTitleLabel.frame.minY >= monthValue.frame.maxY
            && todayTitleLabel.frame.maxX <= widgetView.bounds.width
            && monthValue.frame.maxX <= widgetView.bounds.width
            && blockIsCentered([todayTitleLabel!, todayValue!], upperHalf: true, headerOffset: stackedHeaderOffset)
            && blockIsCentered([monthTitleLabel!, monthValue!], upperHalf: false, headerOffset: stackedHeaderOffset)
        var compactFrame = originalFrame
        let compactWidth = max(240, sideBySideMinimumSize(forWidth: 240).width + 10)
        compactFrame.size = NSSize(width: compactWidth, height: max(140, sideBySideMinimumSize(forWidth: compactWidth).height))
        panel.setFrame(compactFrame, display: false)
        let compactLayoutValid = layoutMode(for: compactFrame.size) == .sideBySide
            && todayTitleLabel.frame.maxX <= monthTitleLabel.frame.minX
            && todayValue.frame.maxX <= monthValue.frame.minX
            && todayValue.frame.minY >= statusLabel.frame.maxY - 1
            && minimumWidgetSize(for: compactFrame.size).height <= compactFrame.size.height
        let compactHeaderOffset = headerMetrics(forWidth: compactFrame.size.width).contentOffset
        let compactContentCentered = groupIsVerticallyCentered([todayTitleLabel!, todayValue!, monthTitleLabel!, monthValue!], headerOffset: compactHeaderOffset)
        let wrappedSize = NSSize(width: brandMinimumWidth, height: max(180, stackedMinimum.height + 40))
        var wrappedFrame = originalFrame
        wrappedFrame.size = wrappedSize
        panel.setFrame(wrappedFrame, display: false)
        let wrappedHeaderValid = headerMetrics(forWidth: wrappedSize.width).wrapped
            && settingsButton.frame.minY < brandLabel.frame.minY
            && lockButton.frame.minY == settingsButton.frame.minY
            && lockButton.frame.maxX <= wrappedSize.width
            && minimumWidgetSize(for: NSSize(width: wrappedSize.width, height: wrappedSize.height)).width == brandMinimumWidth
        let defaultHeaderInline = !headerMetrics(forWidth: 200).wrapped
        let exactMinimum = stackedMinimumSize(forWidth: brandMinimumWidth)
        var exactMinFrame = originalFrame
        exactMinFrame.size = NSSize(width: brandMinimumWidth, height: exactMinimum.height)
        panel.setFrame(exactMinFrame, display: false)
        let contentViews: [NSView] = [todayTitleLabel!, todayValue!, monthTitleLabel!, monthValue!]
        let contentTopEdge = contentViews.map { $0.frame.maxY }.max() ?? 0
        let contentBottomEdge = contentViews.map { $0.frame.minY }.min() ?? 0
        let todayBottomEdge = min(todayTitleLabel.frame.minY, todayValue.frame.minY)
        let monthTopEdge = max(monthTitleLabel.frame.maxY, monthValue.frame.maxY)
        let minimumLayoutNoOverlap = contentTopEdge <= settingsButton.frame.minY - 6
            && contentBottomEdge >= statusLabel.frame.maxY + 6
            && todayBottomEdge >= monthTopEdge + 4
        panel.setFrame(originalFrame, display: false)
        config = originalConfig
        config.locked = true
        let lockedResizeDisabled = widgetView.resizingAllowed?() == false
        widgetView.resetCursorRects()
        let lockedCursorRectsRemoved = widgetView.edgeCursorRectCount == 0
        config.locked = false
        let unlockedResizeEnabled = widgetView.resizingAllowed?() == true
        widgetView.resetCursorRects()
        let unlockedCursorRectsAdded = widgetView.edgeCursorRectCount == 8
        config = originalConfig
        widgetView.refreshResizeCursorRects()
        positionDirty = false
        let passed = inputs == 7 && colorWells == 7 && sliders == 6
            && settingsWindow?.isVisible == true && panel.isVisible
            && settingsButton.acceptsFirstMouse(for: nil) && lockButton.acceptsFirstMouse(for: nil)
            && !panel.ignoresMouseEvents && amountFormatIsValid && statusLabel.stringValue == config.statusText
            && colorsAreFixed && labelsUpdated && resizeLayoutValid && compactLayoutValid && panel.styleMask.contains(.resizable) && !widgetView.trackingAreas.isEmpty
            && config.monthTextSize > config.todayTextSize && config.monthNumberSize > config.todayNumberSize
            && lockedResizeDisabled && unlockedResizeEnabled && offscreenRecoveryValid
            && lockedCursorRectsRemoved && unlockedCursorRectsAdded && defaultUsesTwoRows && narrowUsesStacked
            && normalContentCentered && stackedLayoutValid && compactContentCentered
            && wrappedHeaderValid && defaultHeaderInline && minimumLayoutNoOverlap
        print("屏幕外恢复：\(offscreenRecoveryValid)")
        print("布局规则：默认两行 \(defaultUsesTwoRows)，窄版数字下置 \(narrowUsesStacked && stackedLayoutValid)，并排 \(compactLayoutValid)，上下半区居中 \(normalContentCentered)，并排居中 \(compactContentCentered)，窄宽度按钮换行 \(wrappedHeaderValid)，默认标题同排 \(defaultHeaderInline)，最小尺寸无重叠 \(minimumLayoutNoOverlap)")
        print("缩放权限：锁定禁止 \(lockedResizeDisabled)，解锁允许 \(unlockedResizeEnabled)，边缘热区 \(widgetView.edgeCursorRectCount)/8")
        print("颜色核对：今日 \(todayValue.textColor?.hexString ?? "nil")/\(config.todayNumberHex) = \(todayColorFixed)，本月 \(monthValue.textColor?.hexString ?? "nil")/\(config.monthNumberHex) = \(monthColorFixed)，文案 \(statusLabel.textColor?.hexString ?? "nil")/\(config.statusTextHex) = \(statusColorFixed)")
        print("界面自检：输入框 \(inputs)/7，颜色选择器 \(colorWells)/7，滑块 \(sliders)/6，两位小数 \(amountFormatIsValid)，自定义文案 \(statusLabel.stringValue == config.statusText)，刷新后颜色固定 \(colorsAreFixed)，边缘缩放布局 \(resizeLayoutValid)")
        exit(passed ? 0 : 1)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if panel.isMiniaturized {
            panel.deminiaturize(nil)
        }
        positionPanel()
        panel.orderFrontRegardless()
        return true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        config.locked ? .terminateCancel : .terminateNow
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func makeLabel(_ text: String, frame: NSRect, size: CGFloat, color: NSColor, bold: Bool = false, numeric: Bool = false) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.frame = frame
        label.textColor = color
        label.drawsBackground = false
        label.backgroundColor = .clear
        label.alignment = .left
        label.font = numeric
            ? NSFont.monospacedDigitSystemFont(ofSize: size, weight: bold ? .bold : .medium)
            : NSFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular)
        return label
    }

    private func makeWidgetButton(_ title: String, frame: NSRect, action: Selector) -> NSButton {
        let button = InteractiveButton(frame: frame)
        button.wantsLayer = true
        button.layer?.cornerRadius = 4
        button.isBordered = false
        button.target = self
        button.action = action
        button.attributedTitle = NSAttributedString(string: title, attributes: [
            .foregroundColor: NSColor.white,
            .font: NSFont.systemFont(ofSize: 9, weight: .medium),
        ])
        return button
    }

    private func buildPanel() {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: CGFloat(config.panelWidth), height: CGFloat(config.panelHeight)),
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered,
            defer: false
        )
        panel.title = "Work Motivator"
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.alphaValue = 1.0
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.contentMinSize = NSSize(width: 80, height: 90)
        panel.contentMaxSize = NSSize(width: 500, height: 360)
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isExcludedFromWindowsMenu = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .auxiliary]
        panel.acceptsMouseMovedEvents = true
        panel.ignoresMouseEvents = false
        panel.becomesKeyOnlyIfNeeded = false
        panel.isMovable = true
        panel.isMovableByWindowBackground = true
        panel.delegate = self

        widgetView = WidgetView(frame: NSRect(x: 0, y: 0, width: CGFloat(config.panelWidth), height: CGFloat(config.panelHeight)))
        widgetView.autoresizingMask = [.width, .height]
        widgetView.menuProvider = { [weak self] in self?.makeContextMenu() ?? NSMenu() }
        widgetView.layoutHandler = { [weak self] size in self?.layoutWidgetViews(for: size) }
        widgetView.minimumSizeProvider = { [weak self] size in
            self?.minimumWidgetSize(for: size) ?? NSSize(width: 120, height: 100)
        }
        widgetView.resizingAllowed = { [weak self] in self?.config.locked == false }
        panel.contentView = widgetView

        brandLabel = makeLabel("Work Motivator", frame: NSRect(x: 11, y: 108, width: 120, height: 16), size: 10, color: .white, bold: true)
        brandLabel.autoresizingMask = [.minYMargin]
        widgetView.addSubview(brandLabel)
        settingsButton = makeWidgetButton("设置", frame: NSRect(x: 137, y: 108, width: 30, height: 17), action: #selector(openSettings))
        settingsButton.autoresizingMask = [.minXMargin, .minYMargin]
        settingsButton.toolTip = "填写薪资、工时和外观"
        widgetView.addSubview(settingsButton)
        lockButton = makeWidgetButton("解锁", frame: NSRect(x: 172, y: 108, width: 30, height: 17), action: #selector(toggleLock))
        lockButton.autoresizingMask = [.minXMargin, .minYMargin]
        lockButton.toolTip = "解锁后可最小化或退出"
        widgetView.addSubview(lockButton)

        todayTitleLabel = makeLabel("今日已到账", frame: NSRect(x: 11, y: 77, width: 62, height: 16), size: 10, color: .white)
        todayTitleLabel.autoresizingMask = [.minYMargin]
        widgetView.addSubview(todayTitleLabel)
        todayValue = makeLabel("¥0.00", frame: NSRect(x: 76, y: 68, width: CGFloat(config.panelWidth) - 87, height: 26), size: 18, color: .systemOrange, bold: true, numeric: true)
        todayValue.autoresizingMask = [.minYMargin, .width]
        widgetView.addSubview(todayValue)

        monthTitleLabel = makeLabel("本月已到账", frame: NSRect(x: 11, y: 43, width: 62, height: 18), size: 12, color: .white)
        monthTitleLabel.autoresizingMask = [.minYMargin]
        widgetView.addSubview(monthTitleLabel)
        monthValue = makeLabel("¥0.00", frame: NSRect(x: 76, y: 36, width: CGFloat(config.panelWidth) - 87, height: 23), size: 15, color: .systemOrange, bold: true, numeric: true)
        monthValue.autoresizingMask = [.minYMargin, .width]
        widgetView.addSubview(monthValue)

        statusLabel = makeLabel(config.statusText, frame: NSRect(x: 10, y: 7, width: 190, height: 17), size: 9, color: .white)
        statusLabel.alignment = .center
        statusLabel.autoresizingMask = [.width, .maxYMargin]
        widgetView.addSubview(statusLabel)

        layoutWidgetViews()
        NotificationCenter.default.addObserver(self, selector: #selector(panelDidMove), name: NSWindow.didMoveNotification, object: panel)
        NotificationCenter.default.addObserver(self, selector: #selector(panelDidMove), name: NSWindow.didResizeNotification, object: panel)
    }

    private enum WidgetLayout {
        case inlineRows
        case stackedRows
        case sideBySide
    }

    private func layoutMode(for size: NSSize) -> WidgetLayout {
        let sideBySideMinimum = sideBySideMinimumSize(forWidth: size.width)
        let inlineMinimum = twoRowMinimumSize(forWidth: size.width)
        if size.width >= sideBySideMinimum.width
            && (size.height < inlineMinimum.height || size.width > max(210, sideBySideMinimum.width)) {
            return .sideBySide
        }
        if size.width < inlineMinimum.width || size.height < inlineMinimum.height {
            return .stackedRows
        }
        return .inlineRows
    }

    private func textWidth(_ text: String, font: NSFont) -> CGFloat {
        ceil((text as NSString).size(withAttributes: [.font: font]).width)
    }

    private func fontHeight(_ font: NSFont) -> CGFloat {
        ceil(font.ascender - font.descender + font.leading + 8)
    }

    private var labelNumberGap: CGFloat { 8 }
    private var bottomReserved: CGFloat { 48 }

    private var brandMinimumWidth: CGFloat {
        ceil(22 + textWidth("Work Motivator", font: NSFont.systemFont(ofSize: 10, weight: .semibold)))
    }

    private func headerMetrics(forWidth width: CGFloat) -> (wrapped: Bool, contentOffset: CGFloat) {
        let brandWidth = textWidth("Work Motivator", font: NSFont.systemFont(ofSize: 10, weight: .semibold))
        let requiredWidth = 22 + brandWidth + 8 + 30 + 4 + 30
        let wrapped = width < requiredWidth
        return (wrapped, wrapped ? 58 : 32)
    }

    private func sideBySideMinimumSize(forWidth width: CGFloat? = nil) -> NSSize {
        let todayTextFont = NSFont.systemFont(ofSize: config.todayTextSize)
        let monthTextFont = NSFont.systemFont(ofSize: config.monthTextSize, weight: .medium)
        let todayNumberFont = NSFont.monospacedDigitSystemFont(ofSize: config.todayNumberSize, weight: .bold)
        let monthNumberFont = NSFont.monospacedDigitSystemFont(ofSize: config.monthNumberSize, weight: .bold)
        let leftColumn = max(textWidth("今日已到账", font: todayTextFont), textWidth(todayValue?.stringValue ?? "¥0.00", font: todayNumberFont))
        let rightColumn = max(textWidth("本月已到账", font: monthTextFont), textWidth(monthValue?.stringValue ?? "¥0.00", font: monthNumberFont))
        let labelHeight = max(fontHeight(todayTextFont), fontHeight(monthTextFont))
        let numberHeight = max(fontHeight(todayNumberFont), fontHeight(monthNumberFont))
        let headerOffset = headerMetrics(forWidth: width ?? widgetView.bounds.width).contentOffset
        return NSSize(width: ceil(22 + leftColumn + 12 + rightColumn), height: max(140, headerOffset + labelHeight + labelNumberGap + numberHeight + bottomReserved))
    }

    private func twoRowMinimumSize(forWidth width: CGFloat? = nil) -> NSSize {
        let todayTextFont = NSFont.systemFont(ofSize: config.todayTextSize)
        let monthTextFont = NSFont.systemFont(ofSize: config.monthTextSize, weight: .medium)
        let todayNumberFont = NSFont.monospacedDigitSystemFont(ofSize: config.todayNumberSize, weight: .bold)
        let monthNumberFont = NSFont.monospacedDigitSystemFont(ofSize: config.monthNumberSize, weight: .bold)
        let labelWidth = max(textWidth("今日已到账", font: todayTextFont), textWidth("本月已到账", font: monthTextFont))
        let numberWidth = max(textWidth(todayValue?.stringValue ?? "¥0.00", font: todayNumberFont), textWidth(monthValue?.stringValue ?? "¥0.00", font: monthNumberFont))
        let todayRowHeight = max(fontHeight(todayTextFont), fontHeight(todayNumberFont))
        let monthRowHeight = max(fontHeight(monthTextFont), fontHeight(monthNumberFont))
        let headerOffset = headerMetrics(forWidth: width ?? widgetView.bounds.width).contentOffset
        return NSSize(width: ceil(22 + labelWidth + 8 + numberWidth), height: max(144, headerOffset + todayRowHeight + 8 + monthRowHeight + bottomReserved))
    }

    private func stackedMinimumSize(forWidth width: CGFloat? = nil) -> NSSize {
        let todayTextFont = NSFont.systemFont(ofSize: config.todayTextSize)
        let monthTextFont = NSFont.systemFont(ofSize: config.monthTextSize, weight: .medium)
        let todayNumberFont = NSFont.monospacedDigitSystemFont(ofSize: config.todayNumberSize, weight: .bold)
        let monthNumberFont = NSFont.monospacedDigitSystemFont(ofSize: config.monthNumberSize, weight: .bold)
        let labelHeight = max(fontHeight(todayTextFont), fontHeight(monthTextFont))
        let numberHeight = max(fontHeight(todayNumberFont), fontHeight(monthNumberFont))
        let headerOffset = headerMetrics(forWidth: width ?? brandMinimumWidth).contentOffset
        return NSSize(width: brandMinimumWidth, height: max(144, headerOffset + 2 * (labelHeight + labelNumberGap + numberHeight) + bottomReserved))
    }

    private func minimumWidgetSize(for size: NSSize) -> NSSize {
        switch layoutMode(for: size) {
        case .sideBySide:
            return sideBySideMinimumSize(forWidth: size.width)
        case .stackedRows:
            return stackedMinimumSize(forWidth: size.width)
        case .inlineRows:
            return twoRowMinimumSize(forWidth: size.width)
        }
    }

    private func layoutWidgetViews() {
        layoutWidgetViews(for: widgetView.bounds.size)
    }

    private func layoutWidgetViews(for size: NSSize) {
        let header = headerMetrics(forWidth: size.width)
        brandLabel.frame = NSRect(x: 11, y: size.height - 24, width: header.wrapped ? brandMinimumWidth - 22 : max(40, size.width - 90), height: 16)
        if header.wrapped {
            settingsButton.frame = NSRect(x: 11, y: size.height - 47, width: 30, height: 17)
            lockButton.frame = NSRect(x: 45, y: size.height - 47, width: 30, height: 17)
        } else {
            settingsButton.frame = NSRect(x: size.width - 73, y: size.height - 24, width: 30, height: 17)
            lockButton.frame = NSRect(x: size.width - 38, y: size.height - 24, width: 30, height: 17)
        }
        statusLabel.frame = NSRect(x: 10, y: 5, width: size.width - 20, height: 17)
        let contentTop = size.height - header.contentOffset

        let todayTextFont = NSFont.systemFont(ofSize: config.todayTextSize)
        let monthTextFont = NSFont.systemFont(ofSize: config.monthTextSize, weight: .medium)
        let todayNumberFont = NSFont.monospacedDigitSystemFont(ofSize: config.todayNumberSize, weight: .bold)
        let monthNumberFont = NSFont.monospacedDigitSystemFont(ofSize: config.monthNumberSize, weight: .bold)
        switch layoutMode(for: size) {
        case .sideBySide:
            let columnWidth = (size.width - 34) / 2
            let rightX = 11 + columnWidth + 12
            let labelHeight = max(fontHeight(todayTextFont), fontHeight(monthTextFont))
            let numberHeight = max(fontHeight(todayNumberFont), fontHeight(monthNumberFont))
            let contentHeight = labelHeight + labelNumberGap + numberHeight
            let headerBottom = contentTop
            let statusTop = statusLabel.frame.maxY
            let availableHeight = headerBottom - statusTop
            let numberY = max(statusTop, statusTop + (availableHeight - contentHeight) / 2)
            let labelY = numberY + numberHeight + labelNumberGap
            todayTitleLabel.alignment = .center
            monthTitleLabel.alignment = .center
            todayValue.alignment = .center
            monthValue.alignment = .center
            todayTitleLabel.frame = NSRect(x: 11, y: labelY, width: columnWidth, height: labelHeight)
            monthTitleLabel.frame = NSRect(x: rightX, y: labelY, width: columnWidth, height: labelHeight)
            todayValue.frame = NSRect(x: 11, y: numberY, width: columnWidth, height: numberHeight)
            monthValue.frame = NSRect(x: rightX, y: numberY, width: columnWidth, height: numberHeight)
        case .stackedRows:
            let contentX: CGFloat = 11
            let contentWidth = size.width - 22
            let labelHeight = max(fontHeight(todayTextFont), fontHeight(monthTextFont))
            let numberHeight = max(fontHeight(todayNumberFont), fontHeight(monthNumberFont))
            let blockHeight = labelHeight + labelNumberGap + numberHeight
            let headerBottom = contentTop
            let statusTop = statusLabel.frame.maxY
            let midpoint = (headerBottom + statusTop) / 2
            let todayBlockBottom = (midpoint + headerBottom) / 2 - blockHeight / 2
            let monthBlockBottom = (statusTop + midpoint) / 2 - blockHeight / 2
            todayTitleLabel.alignment = .center
            monthTitleLabel.alignment = .center
            todayValue.alignment = .center
            monthValue.alignment = .center
            todayTitleLabel.frame = NSRect(x: contentX, y: todayBlockBottom + numberHeight + labelNumberGap, width: contentWidth, height: labelHeight)
            todayValue.frame = NSRect(x: contentX, y: todayBlockBottom, width: contentWidth, height: numberHeight)
            monthTitleLabel.frame = NSRect(x: contentX, y: monthBlockBottom + numberHeight + labelNumberGap, width: contentWidth, height: labelHeight)
            monthValue.frame = NSRect(x: contentX, y: monthBlockBottom, width: contentWidth, height: numberHeight)
        case .inlineRows:
            todayTitleLabel.alignment = .left
            monthTitleLabel.alignment = .left
            todayValue.alignment = .left
            monthValue.alignment = .left
            let labelWidth = max(60, max(textWidth("今日已到账", font: todayTextFont), textWidth("本月已到账", font: monthTextFont)))
            let valueX = 11 + labelWidth + 8
            let valueWidth = size.width - valueX - 11
            let todayLabelHeight = fontHeight(todayTextFont)
            let monthLabelHeight = fontHeight(monthTextFont)
            let todayNumberHeight = fontHeight(todayNumberFont)
            let monthNumberHeight = fontHeight(monthNumberFont)
            let todayRowHeight = max(todayLabelHeight, todayNumberHeight)
            let monthRowHeight = max(monthLabelHeight, monthNumberHeight)
            let headerBottom = contentTop
            let statusTop = statusLabel.frame.maxY
            let midpoint = (headerBottom + statusTop) / 2
            let todayRowBottom = (midpoint + headerBottom) / 2 - todayRowHeight / 2
            let monthRowBottom = (statusTop + midpoint) / 2 - monthRowHeight / 2
            todayTitleLabel.frame = NSRect(x: 11, y: todayRowBottom + (todayRowHeight - todayLabelHeight) / 2, width: labelWidth, height: todayLabelHeight)
            todayValue.frame = NSRect(x: valueX, y: todayRowBottom + (todayRowHeight - todayNumberHeight) / 2, width: valueWidth, height: todayNumberHeight)
            monthTitleLabel.frame = NSRect(x: 11, y: monthRowBottom + (monthRowHeight - monthLabelHeight) / 2, width: labelWidth, height: monthLabelHeight)
            monthValue.frame = NSRect(x: valueX, y: monthRowBottom + (monthRowHeight - monthNumberHeight) / 2, width: valueWidth, height: monthNumberHeight)
        }
    }

    private func constrainPanelToMinimum() {
        let minimum = minimumWidgetSize(for: panel.frame.size)
        var frame = panel.frame
        frame.size.width = min(500, max(minimum.width, frame.width))
        frame.size.height = min(360, max(minimum.height, frame.height))
        panel.setFrame(frame, display: true)
    }

    private func makeContextMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: "工作设置", action: #selector(openSettings), keyEquivalent: "")
        menu.items.last?.target = self
        menu.addItem(withTitle: config.locked ? "解锁窗口" : "锁定到桌面", action: #selector(toggleLock), keyEquivalent: "")
        menu.items.last?.target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "最小化", action: #selector(minimizePanel), keyEquivalent: "")
        menu.items.last?.target = self
        menu.addItem(withTitle: "退出", action: #selector(quitApp), keyEquivalent: "")
        menu.items.last?.target = self
        for item in menu.items where item.action == #selector(minimizePanel) || item.action == #selector(quitApp) {
            item.isEnabled = !config.locked
        }
        return menu
    }

    private func applyLockState() {
        let desktopLevel = Int(CGWindowLevelForKey(.desktopIconWindow)) + 1
        panel.level = config.locked ? NSWindow.Level(rawValue: desktopLevel) : .floating
        panel.ignoresMouseEvents = false
        if config.locked {
            panel.styleMask.remove(.miniaturizable)
            panel.styleMask.remove(.closable)
        } else {
            panel.styleMask.insert(.miniaturizable)
        }
        updateLockUI()
    }

    private func updateLockUI() {
        lockButton.title = config.locked ? "解锁" : "锁定"
        lockButton.toolTip = config.locked ? "点击解锁，之后才能最小化或退出" : "点击重新锁定到桌面"
        applyAppearance()
    }

    private func applyAppearance() {
        let generalTextColor = NSColor.from(hex: config.textHex, fallback: .white)
        let backgroundColor = NSColor.from(hex: config.backgroundHex, fallback: .black)
        widgetView.layer?.backgroundColor = backgroundColor.withAlphaComponent(config.backgroundOpacity).cgColor
        for subview in widgetView.subviews {
            if let label = subview as? NSTextField {
                label.textColor = generalTextColor
                label.alphaValue = config.textOpacity
            }
            if let button = subview as? NSButton {
                button.alphaValue = config.textOpacity
                button.layer?.backgroundColor = generalTextColor.withAlphaComponent(0.12).cgColor
                button.attributedTitle = NSAttributedString(string: button.title, attributes: [
                    .foregroundColor: generalTextColor,
                    .font: NSFont.systemFont(ofSize: 8, weight: .semibold),
                ])
            }
        }
        todayTitleLabel.textColor = NSColor.from(hex: config.todayTextHex, fallback: generalTextColor)
        monthTitleLabel.textColor = NSColor.from(hex: config.monthTextHex, fallback: generalTextColor)
        todayValue.textColor = NSColor.from(hex: config.todayNumberHex, fallback: .systemOrange)
        monthValue.textColor = NSColor.from(hex: config.monthNumberHex, fallback: .systemOrange)
        todayTitleLabel.font = NSFont.systemFont(ofSize: config.todayTextSize, weight: .regular)
        monthTitleLabel.font = NSFont.systemFont(ofSize: config.monthTextSize, weight: .medium)
        todayValue.font = NSFont.monospacedDigitSystemFont(ofSize: config.todayNumberSize, weight: .bold)
        monthValue.font = NSFont.monospacedDigitSystemFont(ofSize: config.monthNumberSize, weight: .bold)
        statusLabel.textColor = NSColor.from(hex: config.statusTextHex, fallback: generalTextColor)
        statusLabel.font = NSFont.systemFont(ofSize: 9, weight: .regular)
        for case let label as NSTextField in widgetView.subviews {
            (label.cell as? NSTextFieldCell)?.textColor = label.textColor
        }
    }

    @objc private func toggleLock() {
        config.locked.toggle()
        try? config.save(to: configURL)
        applyLockState()
        widgetView.refreshResizeCursorRects()
        if !config.locked {
            panel.orderFrontRegardless()
        }
    }

    @objc private func minimizePanel() {
        if !config.locked {
            panel.miniaturize(nil)
        }
    }

    @objc private func quitApp() {
        if !config.locked {
            try? config.save(to: configURL)
            NSApp.terminate(nil)
        }
    }

    @objc private func updateAmounts() {
        let snapshot = SalaryEngine.calculate(config, now: Date(), holidays: holidays)
        todayValue.stringValue = String(format: "¥%.2f", snapshot.today)
        monthValue.stringValue = String(format: "¥%.2f", snapshot.month)
        statusLabel.stringValue = config.statusText
        applyAppearance()
        if positionDirty, Date().timeIntervalSince(lastPositionSave) > 0.5 {
            try? config.save(to: configURL)
            lastPositionSave = Date()
            positionDirty = false
        }
    }

    @objc private func refreshHolidays() {
        let currentYear = SalaryEngine.calendar.component(.year, from: Date())
        holidayStatusLabel?.stringValue = "节假日数据更新中…"
        for year in [currentYear, currentYear + 1] {
            HolidayStore.refresh(year: year) { calendar in
                guard let calendar else {
                    self.updateHolidayStatus()
                    return
                }
                self.holidays.merge(calendar)
                self.updateHolidayStatus()
                self.updateAmounts()
            }
        }
    }

    private func updateHolidayStatus() {
        let years = holidays.availableYears.sorted().map(String.init).joined(separator: "、")
        holidayStatusLabel?.stringValue = "已加载：\(years)，包含调休"
    }

    @objc private func panelDidMove() {
        guard !ignoreMovement else { return }
        config.corner = "custom"
        config.x = Int(panel.frame.origin.x.rounded())
        config.y = Int(panel.frame.origin.y.rounded())
        config.panelWidth = Double(panel.frame.width)
        config.panelHeight = Double(panel.frame.height)
        positionDirty = true
    }

    private func positionPanel() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let visible = screen.visibleFrame
        let panelWidth = panel.frame.width
        let panelHeight = panel.frame.height
        var origin: NSPoint
        switch config.corner {
        case "top_left":
            origin = NSPoint(x: visible.minX + 18, y: visible.maxY - panelHeight - 18)
        case "bottom_right":
            origin = NSPoint(x: visible.maxX - panelWidth - 18, y: visible.minY + 18)
        case "bottom_left":
            origin = NSPoint(x: visible.minX + 18, y: visible.minY + 18)
        case "custom" where config.x >= 0 && config.y >= 0:
            origin = NSPoint(x: config.x, y: config.y)
        default:
            origin = NSPoint(x: visible.maxX - panelWidth - 18, y: visible.maxY - panelHeight - 18)
        }
        origin.x = max(visible.minX, min(origin.x, visible.maxX - panelWidth))
        origin.y = max(visible.minY, min(origin.y, visible.maxY - panelHeight))
        if config.corner == "custom" {
            let correctedX = Int(origin.x.rounded())
            let correctedY = Int(origin.y.rounded())
            if config.x != correctedX || config.y != correctedY {
                config.x = correctedX
                config.y = correctedY
                try? config.save(to: configURL)
            }
        }
        ignoreMovement = true
        panel.setFrameOrigin(origin)
        ignoreMovement = false
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender === panel ? !config.locked : true
    }

    func windowWillClose(_ notification: Notification) {
        if notification.object as? NSWindow === settingsWindow {
            settingsWindow = nil
        }
    }

    private func settingsLabel(_ text: String, frame: NSRect, size: CGFloat = 12, bold: Bool = false) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.frame = frame
        label.font = NSFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular)
        label.textColor = NSColor(calibratedWhite: 0.08, alpha: 1)
        return label
    }

    private func settingsInput(_ value: String, placeholder: String, frame: NSRect) -> NSTextField {
        let field = NSTextField(frame: frame)
        field.stringValue = value
        field.placeholderString = placeholder
        field.isEditable = true
        field.isSelectable = true
        field.isBezeled = true
        field.bezelStyle = .roundedBezel
        field.drawsBackground = true
        field.backgroundColor = .white
        field.textColor = .black
        field.font = NSFont.systemFont(ofSize: 14)
        field.focusRingType = .exterior
        return field
    }

    private func appearanceSlider(frame: NSRect, minimum: Double, maximum: Double, value: Double) -> NSSlider {
        let slider = NSSlider(frame: frame)
        slider.minValue = minimum
        slider.maxValue = maximum
        slider.doubleValue = value
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(opacityChanged)
        return slider
    }

    @objc private func openSettings() {
        if let settingsWindow {
            settingsWindow.makeKeyAndOrderFront(nil)
            settingsWindow.orderFrontRegardless()
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 610),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "工作设置"
        window.level = .floating
        window.hidesOnDeactivate = false
        window.collectionBehavior = [.moveToActiveSpace]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        window.contentView?.wantsLayer = true
        window.contentView?.layer?.backgroundColor = NSColor.white.cgColor
        guard let content = window.contentView else { return }

        let tabs = NSTabView(frame: NSRect(x: 12, y: 62, width: 536, height: 530))
        let salaryItem = NSTabViewItem(identifier: "salary")
        salaryItem.label = "工资与假期"
        let salaryTab = NSView(frame: NSRect(x: 0, y: 0, width: 536, height: 500))
        salaryItem.view = salaryTab
        tabs.addTabViewItem(salaryItem)
        let appearanceItem = NSTabViewItem(identifier: "appearance")
        appearanceItem.label = "外观"
        let appearanceTab = NSView(frame: NSRect(x: 0, y: 0, width: 536, height: 500))
        appearanceItem.view = appearanceTab
        tabs.addTabViewItem(appearanceItem)
        content.addSubview(tabs)

        salaryTab.addSubview(settingsLabel("工资与工时", frame: NSRect(x: 24, y: 445, width: 200, height: 26), size: 19, bold: true))
        salaryTab.addSubview(settingsLabel("计薪方式", frame: NSRect(x: 24, y: 400, width: 100, height: 22)))
        modeControl = NSSegmentedControl(labels: ["月薪", "日薪"], trackingMode: .selectOne, target: self, action: #selector(modeChanged))
        modeControl.frame = NSRect(x: 352, y: 396, width: 150, height: 28)
        modeControl.selectedSegment = config.salaryMode == "monthly" ? 0 : 1
        salaryTab.addSubview(modeControl)

        salaryLabel = settingsLabel(config.salaryMode == "monthly" ? "月薪（元）" : "日薪（元）", frame: NSRect(x: 24, y: 350, width: 110, height: 24))
        salaryTab.addSubview(salaryLabel)
        salaryField = settingsInput(String(format: "%g", config.salary), placeholder: "例如 10000", frame: NSRect(x: 140, y: 346, width: 362, height: 28))
        salaryTab.addSubview(salaryField)

        salaryTab.addSubview(settingsLabel("上班时间", frame: NSRect(x: 24, y: 300, width: 90, height: 22)))
        startField = settingsInput(config.startTime, placeholder: "09:00", frame: NSRect(x: 100, y: 296, width: 100, height: 28))
        salaryTab.addSubview(startField)
        salaryTab.addSubview(settingsLabel("下班时间", frame: NSRect(x: 220, y: 300, width: 90, height: 22)))
        endField = settingsInput(config.endTime, placeholder: "18:00", frame: NSRect(x: 300, y: 296, width: 202, height: 28))
        salaryTab.addSubview(endField)

        salaryTab.addSubview(settingsLabel("每周工作日", frame: NSRect(x: 24, y: 256, width: 130, height: 22)))
        workdayButtons = []
        let names = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]
        for index in names.indices {
            let button = NSButton(checkboxWithTitle: names[index], target: nil, action: nil)
            button.frame = NSRect(x: 22 + index * 69, y: 222, width: 65, height: 26)
            button.font = NSFont.systemFont(ofSize: 11)
            button.state = config.workdays.contains(index) ? .on : .off
            workdayButtons.append(button)
            salaryTab.addSubview(button)
        }

        mealCheckbox = NSButton(checkboxWithTitle: "工作日餐补", target: nil, action: nil)
        mealCheckbox.frame = NSRect(x: 22, y: 177, width: 112, height: 26)
        mealCheckbox.state = config.mealEnabled ? .on : .off
        salaryTab.addSubview(mealCheckbox)
        mealField = settingsInput(String(format: "%g", config.mealAllowance), placeholder: "20", frame: NSRect(x: 140, y: 176, width: 70, height: 28))
        salaryTab.addSubview(mealField)
        salaryTab.addSubview(settingsLabel("元，到账", frame: NSRect(x: 216, y: 180, width: 72, height: 22)))
        mealTimeField = settingsInput(config.mealTime, placeholder: "12:00", frame: NSRect(x: 288, y: 176, width: 90, height: 28))
        salaryTab.addSubview(mealTimeField)

        let monthKey = SalaryEngine.monthKey(for: Date())
        salaryTab.addSubview(settingsLabel("本月休假（\(monthKey)）", frame: NSRect(x: 24, y: 132, width: 160, height: 22)))
        leaveField = settingsInput(String(format: "%g", config.monthlyLeaveDays[monthKey] ?? 0), placeholder: "0 或 0.5", frame: NSRect(x: 180, y: 128, width: 65, height: 28))
        salaryTab.addSubview(leaveField)
        leavePaidControl = NSSegmentedControl(labels: ["带薪", "无薪"], trackingMode: .selectOne, target: nil, action: nil)
        leavePaidControl.frame = NSRect(x: 265, y: 128, width: 130, height: 28)
        leavePaidControl.selectedSegment = (config.monthlyLeavePaid[monthKey] ?? true) ? 0 : 1
        salaryTab.addSubview(leavePaidControl)
        salaryTab.addSubview(settingsLabel("餐补按实际出勤", frame: NSRect(x: 405, y: 132, width: 105, height: 22), size: 10))
        salaryTab.addSubview(settingsLabel("法定节假日：中国大陆（含调休）", frame: NSRect(x: 24, y: 89, width: 360, height: 22)))
        holidayStatusLabel = settingsLabel("", frame: NSRect(x: 24, y: 57, width: 340, height: 22), size: 11)
        salaryTab.addSubview(holidayStatusLabel)
        let refreshButton = NSButton(title: "更新节假日", target: self, action: #selector(refreshHolidays))
        refreshButton.frame = NSRect(x: 380, y: 53, width: 122, height: 30)
        salaryTab.addSubview(refreshButton)

        appearanceTab.addSubview(settingsLabel("外观个性化", frame: NSRect(x: 24, y: 445, width: 200, height: 26), size: 19, bold: true))
        appearanceTab.addSubview(settingsLabel("窗口位置", frame: NSRect(x: 24, y: 400, width: 100, height: 24)))
        cornerPopup = NSPopUpButton(frame: NSRect(x: 332, y: 396, width: 170, height: 28), pullsDown: false)
        cornerPopup.addItems(withTitles: ["右上角", "左上角", "右下角", "左下角", "拖动的位置"])
        let cornerNames = ["top_right", "top_left", "bottom_right", "bottom_left", "custom"]
        cornerPopup.selectItem(at: cornerNames.firstIndex(of: config.corner) ?? 0)
        appearanceTab.addSubview(cornerPopup)
        lockCheckbox = NSButton(checkboxWithTitle: "锁定在桌面（解锁后才能最小化或退出）", target: nil, action: nil)
        lockCheckbox.frame = NSRect(x: 22, y: 359, width: 470, height: 24)
        lockCheckbox.state = config.locked ? .on : .off
        appearanceTab.addSubview(lockCheckbox)

        appearanceTab.addSubview(settingsLabel("背景颜色", frame: NSRect(x: 24, y: 315, width: 100, height: 24)))
        backgroundColorWell = NSColorWell(frame: NSRect(x: 128, y: 309, width: 46, height: 30))
        backgroundColorWell.color = NSColor.from(hex: config.backgroundHex, fallback: .black)
        appearanceTab.addSubview(backgroundColorWell)
        appearanceTab.addSubview(settingsLabel("透明度", frame: NSRect(x: 190, y: 315, width: 58, height: 24)))
        backgroundOpacitySlider = appearanceSlider(frame: NSRect(x: 250, y: 312, width: 190, height: 28), minimum: 0.15, maximum: 1, value: config.backgroundOpacity)
        appearanceTab.addSubview(backgroundOpacitySlider)
        backgroundOpacityValue = settingsLabel("", frame: NSRect(x: 448, y: 315, width: 54, height: 24))
        appearanceTab.addSubview(backgroundOpacityValue)

        appearanceTab.addSubview(settingsLabel("通用汉字", frame: NSRect(x: 24, y: 271, width: 100, height: 24)))
        generalTextColorWell = NSColorWell(frame: NSRect(x: 128, y: 265, width: 46, height: 30))
        generalTextColorWell.color = NSColor.from(hex: config.textHex, fallback: .white)
        appearanceTab.addSubview(generalTextColorWell)
        appearanceTab.addSubview(settingsLabel("透明度", frame: NSRect(x: 190, y: 271, width: 58, height: 24)))
        textOpacitySlider = appearanceSlider(frame: NSRect(x: 250, y: 268, width: 190, height: 28), minimum: 0.2, maximum: 1, value: config.textOpacity)
        appearanceTab.addSubview(textOpacitySlider)
        textOpacityValue = settingsLabel("", frame: NSRect(x: 448, y: 271, width: 54, height: 24))
        appearanceTab.addSubview(textOpacityValue)

        let fontRows = [
            (title: "今日汉字", y: 227, color: config.todayTextHex, size: config.todayTextSize, maximum: 22.0),
            (title: "今日数字", y: 187, color: config.todayNumberHex, size: config.todayNumberSize, maximum: 30.0),
            (title: "本月汉字", y: 147, color: config.monthTextHex, size: config.monthTextSize, maximum: 22.0),
            (title: "本月数字", y: 107, color: config.monthNumberHex, size: config.monthNumberSize, maximum: 30.0),
        ]
        for row in fontRows {
            appearanceTab.addSubview(settingsLabel(row.title, frame: NSRect(x: 24, y: row.y, width: 100, height: 24)))
            let colorWell = NSColorWell(frame: NSRect(x: 128, y: row.y - 6, width: 46, height: 30))
            colorWell.color = NSColor.from(hex: row.color, fallback: .white)
            appearanceTab.addSubview(colorWell)
            appearanceTab.addSubview(settingsLabel("字号", frame: NSRect(x: 190, y: row.y, width: 58, height: 24)))
            let slider = appearanceSlider(frame: NSRect(x: 250, y: row.y - 3, width: 190, height: 28), minimum: row.maximum == 22 ? 8 : 12, maximum: row.maximum, value: row.size)
            appearanceTab.addSubview(slider)
            let value = settingsLabel("", frame: NSRect(x: 448, y: row.y, width: 54, height: 24))
            appearanceTab.addSubview(value)
            switch row.title {
            case "今日汉字":
                todayTextColorWell = colorWell; todayTextSizeSlider = slider; todayTextSizeValue = value
            case "今日数字":
                todayNumberColorWell = colorWell; todayNumberSizeSlider = slider; todayNumberSizeValue = value
            case "本月汉字":
                monthTextColorWell = colorWell; monthTextSizeSlider = slider; monthTextSizeValue = value
            default:
                monthNumberColorWell = colorWell; monthNumberSizeSlider = slider; monthNumberSizeValue = value
            }
        }
        appearanceTab.addSubview(settingsLabel("下方文案", frame: NSRect(x: 24, y: 65, width: 72, height: 24)))
        statusTextField = settingsInput(config.statusText, placeholder: "例如：今天也要加油", frame: NSRect(x: 100, y: 61, width: 240, height: 28))
        appearanceTab.addSubview(statusTextField)
        statusTextColorWell = NSColorWell(frame: NSRect(x: 352, y: 59, width: 46, height: 30))
        statusTextColorWell.color = NSColor.from(hex: config.statusTextHex, fallback: .white)
        statusTextColorWell.toolTip = "下方文案颜色"
        appearanceTab.addSubview(statusTextColorWell)

        let cancel = NSButton(title: "取消", target: self, action: #selector(closeSettings))
        cancel.frame = NSRect(x: 24, y: 16, width: 110, height: 34)
        content.addSubview(cancel)
        let save = NSButton(title: "保存并应用", target: self, action: #selector(saveSettings))
        save.frame = NSRect(x: 362, y: 16, width: 174, height: 34)
        save.keyEquivalent = "\r"
        save.bezelStyle = .rounded
        content.addSubview(save)

        opacityChanged()
        updateHolidayStatus()
        settingsWindow = window
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        NSApp.unhide(nil)
        NSApp.activate(ignoringOtherApps: true)
        window.makeFirstResponder(salaryField)
    }

    @objc private func opacityChanged() {
        backgroundOpacityValue.stringValue = String(format: "%.0f%%", backgroundOpacitySlider.doubleValue * 100)
        textOpacityValue.stringValue = String(format: "%.0f%%", textOpacitySlider.doubleValue * 100)
        todayTextSizeValue.stringValue = String(format: "%.0f pt", todayTextSizeSlider.doubleValue)
        todayNumberSizeValue.stringValue = String(format: "%.0f pt", todayNumberSizeSlider.doubleValue)
        monthTextSizeValue.stringValue = String(format: "%.0f pt", monthTextSizeSlider.doubleValue)
        monthNumberSizeValue.stringValue = String(format: "%.0f pt", monthNumberSizeSlider.doubleValue)
    }

    @objc private func modeChanged() {
        salaryLabel.stringValue = modeControl.selectedSegment == 0 ? "月薪（元）" : "日薪（元）"
    }

    @objc private func closeSettings() {
        settingsWindow?.close()
    }

    @objc private func saveSettings() {
        var updated = config
        updated.salaryMode = modeControl.selectedSegment == 0 ? "monthly" : "daily"
        updated.salary = Double(salaryField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)) ?? -1
        updated.startTime = startField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.endTime = endField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.workdays = workdayButtons.indices.filter { workdayButtons[$0].state == .on }
        let corners = ["top_right", "top_left", "bottom_right", "bottom_left", "custom"]
        updated.corner = corners[cornerPopup.indexOfSelectedItem]
        if updated.corner == "custom" {
            updated.x = Int(panel.frame.origin.x.rounded())
            updated.y = Int(panel.frame.origin.y.rounded())
        }
        updated.locked = lockCheckbox.state == .on
        updated.panelWidth = Double(panel.frame.width)
        updated.panelHeight = Double(panel.frame.height)
        updated.backgroundHex = backgroundColorWell.color.hexString
        updated.backgroundOpacity = backgroundOpacitySlider.doubleValue
        updated.textHex = generalTextColorWell.color.hexString
        updated.textOpacity = textOpacitySlider.doubleValue
        updated.todayTextHex = todayTextColorWell.color.hexString
        updated.todayNumberHex = todayNumberColorWell.color.hexString
        updated.monthTextHex = monthTextColorWell.color.hexString
        updated.monthNumberHex = monthNumberColorWell.color.hexString
        updated.todayTextSize = todayTextSizeSlider.doubleValue
        updated.todayNumberSize = todayNumberSizeSlider.doubleValue
        updated.monthTextSize = monthTextSizeSlider.doubleValue
        updated.monthNumberSize = monthNumberSizeSlider.doubleValue
        updated.statusText = statusTextField.stringValue
        updated.statusTextHex = statusTextColorWell.color.hexString
        updated.numberHex = todayNumberColorWell.color.hexString
        updated.mealEnabled = mealCheckbox.state == .on
        updated.mealAllowance = Double(mealField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)) ?? -1
        updated.mealTime = mealTimeField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let monthKey = SalaryEngine.monthKey(for: Date())
        updated.monthlyLeaveDays[monthKey] = Double(leaveField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)) ?? -1
        updated.monthlyLeavePaid[monthKey] = leavePaidControl.selectedSegment == 0
        updated.configured = true
        do {
            try updated.validate()
            try updated.save(to: configURL)
            config = updated
            constrainPanelToMinimum()
            positionPanel()
            applyLockState()
            updateAmounts()
            settingsWindow?.close()
        } catch {
            let alert = NSAlert()
            alert.messageText = "请检查设置"
            alert.informativeText = error.localizedDescription
            alert.alertStyle = .warning
            alert.addButton(withTitle: "知道了")
            alert.runModal()
        }
    }
}

@main
@MainActor
final class AppMain {
    static func main() {
        if CommandLine.arguments.contains("--logic-test") {
            LogicTests.runAll()
            return
        }
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        application.setActivationPolicy(.accessory)
        application.run()
        _ = delegate
    }
}
