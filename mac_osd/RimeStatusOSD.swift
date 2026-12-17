// ============================================================================
// RimeStatusOSD - Lightweight Liquid Glass Pure-Text Status Pill for macOS
// 专为 macOS Fcitx5-Rime 复刻鼠须管 (Squirrel) 的纯文字毛玻璃状态胶囊
// （中 / en / EN / de / DE），鼠须管本身完全不触发、零影响。
//
// 特性：
//   * 5 级精确光标追踪：
//       1) 按需写入 AXManualAccessibility=true 唤醒 Chromium / Electron 无障碍树
//       2) WebKit / Chromium / Electron AXSelectedTextMarkerRange + AXBoundsForTextMarkerRange
//          （行尾零宽折叠光标自动向前取 1 字符包围盒右边缘 maxX）
//       3) AppKit / Cocoa kAXSelectedTextRangeAttribute + kAXBoundsForRangeParameterizedAttribute
//          （同样支持行尾 loc-1 前字符 maxX 补查）
//       4) 沿父节点向上回溯至 AXWebArea / AXTextArea / AXTextField 重试
//       5) 窄输入框贴框下方；宽输入框未取到精确光标时干净回退至当前屏幕中下方居中
//   * 连续快速切换零闪烁：胶囊已显示时原地平滑换字，不再归零重淡入，并防淡出竞态
//
// 通信协议：
//   Lua (german_keys.lua) 向 /tmp/rime_status_osd.msg 写入：
//     "<label>|<seq>\n" 或 "<label>\n"   -> 显示胶囊（中 / en / EN / de / DE）
//     "__HIDE__|<seq>\n" 或 "__HIDE__\n" -> 立即隐藏（防止与中文候选窗重叠）
//
// 编译（零第三方依赖，使用 macOS 内置 swiftc）：
//   swiftc -O -framework Cocoa -framework ApplicationServices \
//     mac_osd/RimeStatusOSD.swift -o RimeStatusOSD
// ============================================================================

import Cocoa
import ApplicationServices
import Darwin

private let kSignalFilePath   = "/tmp/rime_status_osd.msg"
private let kLockFilePath     = "/tmp/rime_status_osd.lock"
private let kAXStatusFilePath = "/tmp/rime_status_osd.ax"

// ============================================================================
// 5 级精确光标定位器（Chromium / Electron / WebKit / 原生 AppKit 全覆盖）
// ============================================================================
final class CaretLocator {
    private var awakenedPIDs = Set<pid_t>()

    func wakeFrontmostAppIfNeeded() {
        guard AXIsProcessTrusted() else { return }
        if let app = NSWorkspace.shared.frontmostApplication {
            ensureManualAccessibility(pid: app.processIdentifier)
        }
    }

    func ensureManualAccessibility(pid: pid_t) {
        guard pid > 0, AXIsProcessTrusted() else { return }
        if awakenedPIDs.contains(pid) {
            return
        }
        // 清理已退出进程，避免集合增长
        if awakenedPIDs.count > 64 {
            awakenedPIDs = awakenedPIDs.filter { kill($0, 0) == 0 }
        }
        let appEl = AXUIElementCreateApplication(pid)
        _ = AXUIElementSetAttributeValue(appEl, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        awakenedPIDs.insert(pid)
    }

    func queryFocusedCaretRectAppKit(debug: Bool = false) -> NSRect? {
        guard AXIsProcessTrusted() else {
            if debug { print("[debug-ax] AXIsProcessTrusted = false") }
            return nil
        }
        guard let primaryMaxY = NSScreen.screens.first?.frame.maxY else { return nil }

        // 先对前台应用尝试唤醒 Chromium / Electron AX 树
        if let frontApp = NSWorkspace.shared.frontmostApplication {
            let pid = frontApp.processIdentifier
            ensureManualAccessibility(pid: pid)
            if debug {
                print("[debug-ax] frontmostApp = \(frontApp.localizedName ?? "?") (bundle=\(frontApp.bundleIdentifier ?? "?"), pid=\(pid))")
            }
        }

        let systemWide = AXUIElementCreateSystemWide()
        var focusedObj: CFTypeRef?
        let focusErr = AXUIElementCopyAttributeValue(
            systemWide, kAXFocusedUIElementAttribute as CFString, &focusedObj
        )
        guard focusErr == .success, let focused = focusedObj else {
            if debug { print("[debug-ax] kAXFocusedUIElementAttribute failed: err=\(focusErr.rawValue)") }
            return nil
        }
        let focusedElement = focused as! AXUIElement

        var focusedPID: pid_t = 0
        if AXUIElementGetPid(focusedElement, &focusedPID) == .success, focusedPID > 0 {
            ensureManualAccessibility(pid: focusedPID)
        }

        if debug {
            print("[debug-ax] focused element: role=\(axString(focusedElement, kAXRoleAttribute)) subrole=\(axString(focusedElement, kAXSubroleAttribute)) pid=\(focusedPID)")
        }

        // 构造候选查询元素链：focusedElement 自身 + 向上最多 5 层祖先（针对 AXStaticText / AXGroup 嵌套在 AXWebArea 内的场景）
        var candidates: [AXUIElement] = [focusedElement]
        var cursor = focusedElement
        for _ in 0..<5 {
            var parentObj: CFTypeRef?
            guard AXUIElementCopyAttributeValue(cursor, kAXParentAttribute as CFString, &parentObj) == .success,
                  let pObj = parentObj else {
                break
            }
            let parent = pObj as! AXUIElement
            let role = axString(parent, kAXRoleAttribute)
            if role == "AXWebArea" || role == "AXTextArea" || role == "AXTextField" || role == "AXComboBox" {
                candidates.append(parent)
            }
            if role == "AXWindow" || role == "AXApplication" {
                break
            }
            cursor = parent
        }

        // 获取聚焦元素的边界盒，用于校验 TextMarker 向前取字符时不会越界跳出当前输入框
        let focusedBox = copyElementFrameQuartz(focusedElement)

        // Tier 1 & Tier 2 & Tier 3：在元素链上依次尝试 TextMarker（Chromium/Electron/Safari）与 SelectedTextRange（AppKit）
        for (idx, el) in candidates.enumerated() {
            if let qRect = queryTextMarkerCaretQuartz(on: el, focusedElement: focusedElement, focusedBox: focusedBox, debug: debug, depth: idx) {
                return quartzToAppKit(qRect, primaryMaxY: primaryMaxY)
            }
            if let qRect = querySelectedRangeCaretQuartz(on: el, debug: debug, depth: idx) {
                return quartzToAppKit(qRect, primaryMaxY: primaryMaxY)
            }
        }

        // Tier 4：仅对窄单行输入框（如搜索框 width <= 320）贴框左下方；
        // 宽输入框（如聊天框 / 代码编辑器）不再死贴最左端 pt.x+8，而是返回 nil 回退至屏幕中下方居中
        if let boxRect = queryNarrowInputBoxQuartz(on: focusedElement, debug: debug) {
            return quartzToAppKit(boxRect, primaryMaxY: primaryMaxY)
        }

        if debug { print("[debug-ax] fallback -> screen lower-center") }
        return nil
    }

    // ------------------------------------------------------------------------
    // Tier 1: WebKit / Chromium / Electron AXSelectedTextMarkerRange
    // ------------------------------------------------------------------------
    private func queryTextMarkerCaretQuartz(
        on element: AXUIElement,
        focusedElement: AXUIElement,
        focusedBox: CGRect?,
        debug: Bool,
        depth: Int
    ) -> CGRect? {
        var markerRangeObj: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(
            element, "AXSelectedTextMarkerRange" as CFString, &markerRangeObj
        )
        guard err == .success, let markerRange = markerRangeObj else {
            if debug { print("[debug-ax] [depth=\(depth)] Tier1 AXSelectedTextMarkerRange err=\(err.rawValue)") }
            return nil
        }

        // 获取起止 marker，用于判定是否为折叠光标（未选中文本）
        var startMarkerObj: CFTypeRef?
        var endMarkerObj: CFTypeRef?
        let gotStart = AXUIElementCopyParameterizedAttributeValue(
            element, "AXStartTextMarkerForTextMarkerRange" as CFString, markerRange, &startMarkerObj
        ) == .success && startMarkerObj != nil
        let gotEnd = AXUIElementCopyParameterizedAttributeValue(
            element, "AXEndTextMarkerForTextMarkerRange" as CFString, markerRange, &endMarkerObj
        ) == .success && endMarkerObj != nil

        let isCollapsed: Bool = {
            if gotStart, gotEnd, let s = startMarkerObj, let e = endMarkerObj {
                return CFEqual(s, e)
            }
            // 若无法对比 marker，检查选区字符串长度是否为 0
            var selStrObj: CFTypeRef?
            if AXUIElementCopyParameterizedAttributeValue(
                element, "AXStringForTextMarkerRange" as CFString, markerRange, &selStrObj
            ) == .success, let selStr = selStrObj as? String {
                return selStr.isEmpty
            }
            return true
        }()

        // 1a. 直接查 AXBoundsForTextMarkerRange
        var directRect = CGRect.zero
        let gotDirect = copyBoundsForTextMarkerRange(element, markerRange, into: &directRect)
        if gotDirect {
            if debug {
                print("[debug-ax] [depth=\(depth)] Tier1 direct bounds = \(directRect) collapsed=\(isCollapsed)")
            }
            // 精确窄光标矩形（或短选区），且落在当前输入框范围内时立即采用
            if isValidCaretQuartzRect(directRect) && directRect.size.width <= 40 {
                if isRectInsideFocusedBox(directRect, focusedBox) {
                    return directRect
                }
            }
        }

        // 检查当前输入框是否完全为空（0 字符，如仅显示 placeholder）
        let isEmptyInput = isElementTextEmpty(focusedElement)

        // 1b. 非空输入框且零宽折叠光标返回了无效/过宽矩形时：
        //     取光标前 1 个字符的 MarkerRange，以该字符右边缘 maxX 为光标 X；
        //     严格校验前字符矩形必须落在当前聚焦输入框内，防止 AXPreviousTextMarker 越界跨出输入框！
        if !isEmptyInput, let endMarker = (gotEnd ? endMarkerObj : startMarkerObj) {
            var prevMarkerObj: CFTypeRef?
            if AXUIElementCopyParameterizedAttributeValue(
                element, "AXPreviousTextMarkerForTextMarker" as CFString, endMarker, &prevMarkerObj
            ) == .success, let prevMarker = prevMarkerObj {
                var charRangeObj: CFTypeRef?
                let pair: [AnyObject] = [prevMarker as AnyObject, endMarker as AnyObject]
                if AXUIElementCopyParameterizedAttributeValue(
                    element, "AXTextMarkerRangeForUnorderedTextMarkers" as CFString, pair as CFArray, &charRangeObj
                ) == .success, let charRange = charRangeObj {
                    var prevCharRect = CGRect.zero
                    if copyBoundsForTextMarkerRange(element, charRange, into: &prevCharRect),
                       isValidCaretQuartzRect(prevCharRect),
                       prevCharRect.size.width <= 60,
                       isRectInsideFocusedBox(prevCharRect, focusedBox) {
                        // 若 directRect 也有效，校验前字符在同一行附近（避免跨元素跳到上一块区域）
                        let sameBand = !gotDirect || !isValidCaretQuartzRect(directRect)
                            || abs(prevCharRect.midY - directRect.midY) <= max(40.0, directRect.size.height)
                        if sameBand {
                            if debug {
                                print("[debug-ax] [depth=\(depth)] Tier1 prev-char bounds = \(prevCharRect) -> caretX=\(prevCharRect.maxX)")
                            }
                            return CGRect(
                                x: prevCharRect.maxX,
                                y: prevCharRect.origin.y,
                                width: 2.0,
                                height: prevCharRect.size.height
                            )
                        }
                    }
                }
            }
        }

        // 1c. 若 directRect 有效但较宽（width > 40）：
        //     * 折叠光标 / 空输入框（如刚点进空聊天框，Electron 返回整行空盒）：光标在行首左缘 directRect.origin.x！
        //     * 真正的非折叠多字选区（!isCollapsed && !isEmptyInput）：取选区右缘 directRect.maxX。
        if gotDirect && isValidCaretQuartzRect(directRect) && isRectInsideFocusedBox(directRect, focusedBox) {
            let caretX = (isCollapsed || isEmptyInput) ? directRect.origin.x : directRect.maxX
            if debug {
                print("[debug-ax] [depth=\(depth)] Tier1 wide directRect -> isCollapsed=\(isCollapsed) isEmpty=\(isEmptyInput) caretX=\(caretX)")
            }
            return CGRect(
                x: caretX,
                y: directRect.origin.y,
                width: 2.0,
                height: directRect.size.height
            )
        }
        return nil
    }

    private func copyElementFrameQuartz(_ element: AXUIElement) -> CGRect? {
        var posObj: CFTypeRef?
        var sizeObj: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &posObj) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeObj) == .success,
              let pVal = posObj, let sVal = sizeObj,
              CFGetTypeID(pVal) == AXValueGetTypeID(), CFGetTypeID(sVal) == AXValueGetTypeID() else {
            return nil
        }
        var pt = CGPoint.zero
        var sz = CGSize.zero
        guard AXValueGetValue(pVal as! AXValue, .cgPoint, &pt),
              AXValueGetValue(sVal as! AXValue, .cgSize, &sz),
              sz.width > 4 && sz.height > 4 else {
            return nil
        }
        return CGRect(origin: pt, size: sz)
    }

    private func isRectInsideFocusedBox(_ rect: CGRect, _ box: CGRect?) -> Bool {
        guard let box = box else { return true }
        // 允许 12pt 轻微内边距/行高溢出，严格拦截越界跳到输入框外其他 DOM 节点的坐标
        let expanded = box.insetBy(dx: -12.0, dy: -12.0)
        return expanded.contains(CGPoint(x: rect.midX, y: rect.midY))
    }

    private func isElementTextEmpty(_ element: AXUIElement) -> Bool {
        var countObj: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXNumberOfCharactersAttribute as CFString, &countObj) == .success,
           let num = countObj as? NSNumber {
            return num.intValue == 0
        }
        var valObj: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &valObj) == .success,
           let str = valObj as? String {
            return str.trimmingCharacters(in: CharacterSet(charactersIn: "\n\r\u{200B}")).isEmpty
        }
        return false
    }

    private func copyBoundsForTextMarkerRange(_ element: AXUIElement, _ markerRange: CFTypeRef, into rect: inout CGRect) -> Bool {
        var boundsObj: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(
            element, "AXBoundsForTextMarkerRange" as CFString, markerRange, &boundsObj
        ) == .success, let boundsVal = boundsObj, CFGetTypeID(boundsVal) == AXValueGetTypeID() else {
            return false
        }
        return AXValueGetValue(boundsVal as! AXValue, .cgRect, &rect)
    }

    // ------------------------------------------------------------------------
    // Tier 2: 标准 AppKit / Cocoa kAXSelectedTextRangeAttribute
    // ------------------------------------------------------------------------
    private func querySelectedRangeCaretQuartz(on element: AXUIElement, debug: Bool, depth: Int) -> CGRect? {
        var rangeObj: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(
            element, kAXSelectedTextRangeAttribute as CFString, &rangeObj
        )
        guard err == .success, let rangeVal = rangeObj, CFGetTypeID(rangeVal) == AXValueGetTypeID() else {
            if debug { print("[debug-ax] [depth=\(depth)] Tier2 kAXSelectedTextRange err=\(err.rawValue)") }
            return nil
        }

        var cfRange = CFRange(location: 0, length: 0)
        guard AXValueGetValue(rangeVal as! AXValue, .cfRange, &cfRange) else {
            return nil
        }

        // 2a. 直接查当前 range 的包围盒
        var directRect = CGRect.zero
        let gotDirect = copyBoundsForCFRange(element, rangeVal, into: &directRect)
        if debug {
            print("[debug-ax] [depth=\(depth)] Tier2 range=(\(cfRange.location),\(cfRange.length)) direct=\(gotDirect ? "\(directRect)" : "nil")")
        }

        if gotDirect && isValidCaretQuartzRect(directRect) && (directRect.size.width <= 40 || cfRange.length > 0) {
            let x = (cfRange.length > 0) ? directRect.maxX : directRect.origin.x
            return CGRect(x: x, y: directRect.origin.y, width: 2.0, height: directRect.size.height)
        }

        // 2b. 行尾折叠选区 (loc, 0) 返回无效或过宽矩形时，查前 1 字符 (loc - 1, 1) 的右边缘 maxX
        if cfRange.location > 0 {
            var prevRange = CFRange(location: cfRange.location - 1, length: 1)
            if let prevRangeVal = AXValueCreate(.cfRange, &prevRange) {
                var prevRect = CGRect.zero
                if copyBoundsForCFRange(element, prevRangeVal, into: &prevRect),
                   isValidCaretQuartzRect(prevRect) {
                    if debug {
                        print("[debug-ax] [depth=\(depth)] Tier2 prev-char bounds = \(prevRect) -> caretX=\(prevRect.maxX)")
                    }
                    return CGRect(
                        x: prevRect.maxX,
                        y: prevRect.origin.y,
                        width: 2.0,
                        height: prevRect.size.height
                    )
                }
            }
        }

        if gotDirect && isValidCaretQuartzRect(directRect) {
            return directRect
        }
        return nil
    }

    private func copyBoundsForCFRange(_ element: AXUIElement, _ rangeVal: CFTypeRef, into rect: inout CGRect) -> Bool {
        var boundsObj: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(
            element, kAXBoundsForRangeParameterizedAttribute as CFString, rangeVal, &boundsObj
        ) == .success, let boundsVal = boundsObj, CFGetTypeID(boundsVal) == AXValueGetTypeID() else {
            return false
        }
        return AXValueGetValue(boundsVal as! AXValue, .cgRect, &rect)
    }

    // ------------------------------------------------------------------------
    // Tier 4: 仅对窄单行短输入框贴框；宽输入框交给屏幕中下方居中兜底
    // ------------------------------------------------------------------------
    private func queryNarrowInputBoxQuartz(on element: AXUIElement, debug: Bool) -> CGRect? {
        var posObj: CFTypeRef?
        var sizeObj: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &posObj) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeObj) == .success,
              let pVal = posObj, let sVal = sizeObj,
              CFGetTypeID(pVal) == AXValueGetTypeID(), CFGetTypeID(sVal) == AXValueGetTypeID() else {
            return nil
        }
        var pt = CGPoint.zero
        var sz = CGSize.zero
        guard AXValueGetValue(pVal as! AXValue, .cgPoint, &pt),
              AXValueGetValue(sVal as! AXValue, .cgSize, &sz) else {
            return nil
        }
        if debug { print("[debug-ax] Tier4 element box = (\(pt.x),\(pt.y),\(sz.width),\(sz.height))") }
        // 仅允许窄单行框（如 Spotlight / 导航栏搜索框），宽输入框返回 nil 走屏幕中下方居中
        guard sz.width > 10 && sz.width <= 320 && sz.height > 10 && sz.height < 60 else {
            return nil
        }
        return CGRect(x: pt.x + 8.0, y: pt.y, width: 2.0, height: sz.height)
    }

    private func quartzToAppKit(_ qRect: CGRect, primaryMaxY: CGFloat) -> NSRect {
        let appKitY = primaryMaxY - (qRect.origin.y + qRect.size.height)
        return NSRect(
            x: qRect.origin.x,
            y: appKitY,
            width: max(1.0, qRect.size.width),
            height: max(14.0, qRect.size.height)
        )
    }

    private func isValidCaretQuartzRect(_ rect: CGRect) -> Bool {
        if !rect.origin.x.isFinite || !rect.origin.y.isFinite
            || !rect.size.width.isFinite || !rect.size.height.isFinite {
            return false
        }
        // 排除 (0,0,0,0) 等哨兵值
        if rect.origin.x == 0 && rect.origin.y == 0 && rect.size.width == 0 && rect.size.height == 0 {
            return false
        }
        if rect.size.height <= 2 || rect.size.height > 200 {
            return false
        }
        // 排除明显落在屏幕之外的异常大坐标
        if rect.origin.x < -10000 || rect.origin.x > 20000 || rect.origin.y < -10000 || rect.origin.y > 20000 {
            return false
        }
        return true
    }

    private func axString(_ element: AXUIElement, _ attr: String) -> String {
        var obj: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, attr as CFString, &obj) == .success,
           let s = obj as? String {
            return s
        }
        return ""
    }
}

// ============================================================================
// 液态玻璃纯文字胶囊浮窗
// ============================================================================
final class LiquidGlassPillPanel: NSPanel {
    private let blurView = NSVisualEffectView()
    private let tintView = NSView()
    private let label = NSTextField(labelWithString: "")

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 46, height: 32),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        level = .statusBar
        hasShadow = true
        ignoresMouseEvents = true
        isMovable = false
        hidesOnDeactivate = false
        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .transient,
            .ignoresCycle
        ]

        setupViews()
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    private func setupViews() {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 46, height: 32))
        root.wantsLayer = true
        root.layer?.cornerRadius = 10
        root.layer?.masksToBounds = true

        blurView.frame = root.bounds
        blurView.autoresizingMask = [.width, .height]
        blurView.material = .hudWindow
        blurView.blendingMode = .behindWindow
        blurView.state = .active
        blurView.wantsLayer = true
        blurView.layer?.cornerRadius = 10
        blurView.layer?.masksToBounds = true
        root.addSubview(blurView)

        tintView.frame = root.bounds
        tintView.autoresizingMask = [.width, .height]
        tintView.wantsLayer = true
        tintView.layer?.cornerRadius = 10
        tintView.layer?.masksToBounds = true
        tintView.layer?.borderWidth = 1.0
        root.addSubview(tintView)

        label.alignment = .center
        label.isEditable = false
        label.isSelectable = false
        label.isBezeled = false
        label.drawsBackground = false
        label.lineBreakMode = .byClipping
        label.maximumNumberOfLines = 1
        label.font = NSFont.systemFont(ofSize: 15, weight: .medium)
        root.addSubview(label)

        contentView = root
        applyAppearanceColors()
    }

    private func isDarkMode() -> Bool {
        let match = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
        return match == .darkAqua
    }

    func applyAppearanceColors() {
        if isDarkMode() {
            // 对齐 squirrel.custom.yaml liquid_glass_default_dark
            tintView.layer?.backgroundColor = NSColor(
                srgbRed: 0x16 / 255.0, green: 0x18 / 255.0, blue: 0x1e / 255.0, alpha: 0.42
            ).cgColor
            tintView.layer?.borderColor = NSColor(
                srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.22
            ).cgColor
            label.textColor = NSColor(
                srgbRed: 0xf5 / 255.0, green: 0xf6 / 255.0, blue: 0xfa / 255.0, alpha: 0.92
            )
        } else {
            // 对齐 squirrel.custom.yaml liquid_glass_default_light
            tintView.layer?.backgroundColor = NSColor(
                srgbRed: 0xf7 / 255.0, green: 0xf8 / 255.0, blue: 0xfa / 255.0, alpha: 0.45
            ).cgColor
            tintView.layer?.borderColor = NSColor(
                srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.86
            ).cgColor
            label.textColor = NSColor(
                srgbRed: 0x12 / 255.0, green: 0x12 / 255.0, blue: 0x16 / 255.0, alpha: 0.90
            )
        }
    }

    func updateText(_ text: String) -> NSSize {
        applyAppearanceColors()
        label.stringValue = text
        label.sizeToFit()

        let textSize = label.frame.size
        // 统一最小宽度 44pt，避免 中 / en / EN / de / DE 连续切换时胶囊宽度抖动
        let pillWidth = max(44.0, ceil(textSize.width) + 22.0)
        let pillHeight: CGFloat = 32.0

        setContentSize(NSSize(width: pillWidth, height: pillHeight))
        let labelY = floor((pillHeight - textSize.height) / 2.0) + 0.5
        label.frame = NSRect(x: 0, y: labelY, width: pillWidth, height: textSize.height)
        return NSSize(width: pillWidth, height: pillHeight)
    }
}

// ============================================================================
// 主控制器：监听信号文件 + 无闪烁平滑渲染 + 实时写回 AX 授权状态
// ============================================================================
final class OSDController: NSObject, NSApplicationDelegate {
    private let panel = LiquidGlassPillPanel()
    private let locator = CaretLocator()
    private var hideWorkItem: DispatchWorkItem?
    private var fileSource: DispatchSourceFileSystemObject?
    private var watchedFD: Int32 = -1
    private var lastSeq: String?
    private var animationGeneration: UInt64 = 0
    private var appearanceObserver: NSKeyValueObservation?
    private var workspaceObserver: NSObjectProtocol?
    var initialFlashText: String?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        appearanceObserver = NSApp.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async {
                self?.panel.applyAppearanceColors()
            }
        }

        // 每次切换前台应用时，提前异步唤醒 Chromium / Electron 的 AX 树并刷新实时授权状态
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self = self else { return }
            self.writeLiveAXStatus()
            if let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication {
                self.locator.ensureManualAccessibility(pid: app.processIdentifier)
            }
        }

        writeLiveAXStatus()
        locator.wakeFrontmostAppIfNeeded()
        ensureSignalFileExists()
        startWatchingSignalFile()

        if let text = initialFlashText, !text.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
                self?.showPill(text: text)
            }
        }
    }

    private func writeLiveAXStatus() {
        let status = AXIsProcessTrusted() ? "trusted\n" : "untrusted\n"
        try? status.write(toFile: kAXStatusFilePath, atomically: true, encoding: .utf8)
    }

    private func ensureSignalFileExists() {
        let fm = FileManager.default
        if !fm.fileExists(atPath: kSignalFilePath) {
            fm.createFile(atPath: kSignalFilePath, contents: Data(), attributes: [
                .posixPermissions: 0o600
            ])
        }
    }

    private func startWatchingSignalFile() {
        stopWatchingSignalFile()
        ensureSignalFileExists()

        let fd = open(kSignalFilePath, O_EVTONLY)
        if fd < 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.startWatchingSignalFile()
            }
            return
        }
        watchedFD = fd

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .attrib, .rename, .delete],
            queue: DispatchQueue.main
        )

        source.setEventHandler { [weak self, weak source] in
            guard let self = self, let source = source else { return }
            let flags = source.data
            if flags.contains(.delete) || flags.contains(.rename) {
                self.startWatchingSignalFile()
                self.readAndDispatch(retryIfEmpty: true)
            } else {
                self.readAndDispatch(retryIfEmpty: true)
            }
        }

        source.setCancelHandler {
            if fd >= 0 {
                close(fd)
            }
        }

        fileSource = source
        source.resume()
    }

    private func stopWatchingSignalFile() {
        if let src = fileSource {
            src.cancel()
            fileSource = nil
            watchedFD = -1
        } else if watchedFD >= 0 {
            close(watchedFD)
            watchedFD = -1
        }
    }

    private func readAndDispatch(retryIfEmpty: Bool) {
        guard let raw = try? String(contentsOfFile: kSignalFilePath, encoding: .utf8) else {
            return
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            // io.open(..., "wb") 先截断再写入的微秒级窗口，延迟 4ms 补读一次
            if retryIfEmpty {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.004) { [weak self] in
                    self?.readAndDispatch(retryIfEmpty: false)
                }
            }
            return
        }

        let parts = trimmed.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
        let payload = String(parts[0]).trimmingCharacters(in: .whitespacesAndNewlines)
        let seq = parts.count > 1 ? String(parts[1]) : nil

        if let s = seq {
            if s == lastSeq {
                return
            }
            lastSeq = s
        }

        guard !payload.isEmpty else { return }
        if payload == "__HIDE__" {
            hideImmediately()
        } else {
            showPill(text: payload)
        }
    }

    // ------------------------------------------------------------------------
    // 无闪烁显示：胶囊已可见时原地平滑换字（不重置 alphaValue=0），仅从隐藏态淡入
    // ------------------------------------------------------------------------
    private func showPill(text: String) {
        writeLiveAXStatus()
        hideWorkItem?.cancel()
        hideWorkItem = nil
        animationGeneration &+= 1

        let wasVisible = panel.isVisible && panel.alphaValue > 0.05
        let size = panel.updateText(text)
        let origin = resolveOrigin(for: size)
        panel.setFrameOrigin(origin)

        if wasVisible {
            // 已显示或正在淡出途中：直接稳定保持不透明，彻底消除连续切换时的闪烁感
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.04
                panel.animator().alphaValue = 1.0
            }
            panel.orderFrontRegardless()
        } else {
            panel.alphaValue = 0.0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.08
                panel.animator().alphaValue = 1.0
            }
        }

        let expectedGen = animationGeneration
        let item = DispatchWorkItem { [weak self] in
            self?.fadeOut(expectedGeneration: expectedGen)
        }
        hideWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85, execute: item)
    }

    private func fadeOut(expectedGeneration: UInt64) {
        guard animationGeneration == expectedGeneration else { return }
        let fadeGen = expectedGeneration
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.16
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            guard let self = self, self.animationGeneration == fadeGen else { return }
            self.panel.orderOut(nil)
        })
    }

    private func hideImmediately() {
        hideWorkItem?.cancel()
        hideWorkItem = nil
        animationGeneration &+= 1
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.0
            panel.animator().alphaValue = 0.0
        }
        panel.orderOut(nil)
    }

    private func resolveOrigin(for pillSize: NSSize) -> NSPoint {
        if let caretRect = locator.queryFocusedCaretRectAppKit() {
            let screen = screenContaining(point: NSPoint(x: caretRect.midX, y: caretRect.midY))
                ?? NSScreen.main
                ?? NSScreen.screens.first
            let bounds = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

            var x = caretRect.minX
            var y = caretRect.minY - pillSize.height - 6.0
            // 底部放不下时自动翻到光标上方
            if y < bounds.minY + 4.0 {
                y = caretRect.maxY + 6.0
            }
            x = min(max(x, bounds.minX + 6.0), bounds.maxX - pillSize.width - 6.0)
            y = min(max(y, bounds.minY + 6.0), bounds.maxY - pillSize.height - 6.0)
            return NSPoint(x: floor(x), y: floor(y))
        }

        // 兜底：当前鼠标所在屏幕（或主屏幕）中下方居中
        let mouse = NSEvent.mouseLocation
        let screen = screenContaining(point: mouse) ?? NSScreen.main ?? NSScreen.screens.first
        let bounds = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let x = bounds.midX - pillSize.width / 2.0
        let y = bounds.minY + bounds.height * 0.16
        return NSPoint(x: floor(x), y: floor(y))
    }

    private func screenContaining(point: NSPoint) -> NSScreen? {
        for s in NSScreen.screens where s.frame.contains(point) {
            return s
        }
        return nil
    }
}

// ============================================================================
// 入口：CLI 工具模式 / 单实例文件锁 / AppKit 主循环
// ============================================================================
private var gLockFD: Int32 = -1

private func acquireSingleInstanceLock() -> Bool {
    let fd = open(kLockFilePath, O_CREAT | O_RDWR, 0o600)
    if fd < 0 { return false }
    if flock(fd, LOCK_EX | LOCK_NB) != 0 {
        close(fd)
        return false
    }
    gLockFD = fd
    return true
}

private func sendFeedbackPillToRunningDaemon(_ label: String) {
    let ts = Int(Date().timeIntervalSince1970 * 1000)
    let line = "\(label)|manual-\(ts)\n"
    try? line.write(toFile: kSignalFilePath, atomically: false, encoding: .utf8)
}

if CommandLine.arguments.contains("--check-ax") {
    print(AXIsProcessTrusted() ? "trusted" : "untrusted")
    exit(AXIsProcessTrusted() ? 0 : 1)
}

if CommandLine.arguments.contains("--debug-ax") {
    let locator = CaretLocator()
    let rect = locator.queryFocusedCaretRectAppKit(debug: true)
    print("[debug-ax] resolved AppKit rect = \(String(describing: rect))")
    exit(0)
}

if CommandLine.arguments.contains("--request-ax") {
    let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
    let trusted = AXIsProcessTrustedWithOptions(opts)
    print(trusted ? "trusted" : "prompted")
    exit(0)
}

let isDaemon = CommandLine.arguments.contains("--daemon")
var flashOnLaunch: String? = nil

if !isDaemon {
    // 用户直接双击 RimeStatusOSD.app（访达 / Spotlight / open）：
    //   * 未授权辅助功能 -> 唤起系统原生授权引导框并注册进「辅助功能」列表
    //   * 已授权 -> 给用户闪现一次 ✓ 胶囊反馈，确认光标追踪已就绪
    if !AXIsProcessTrusted() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
    } else {
        flashOnLaunch = "✓"
    }
}

guard acquireSingleInstanceLock() else {
    // 后台常驻进程已在运行：若是已授权状态下的双击，通知后台闪现 ✓ 后干净退出
    if let text = flashOnLaunch {
        sendFeedbackPillToRunningDaemon(text)
    }
    exit(0)
}

let app = NSApplication.shared
let controller = OSDController()
controller.initialFlashText = flashOnLaunch
app.delegate = controller
app.run()
