import AppKit
import Carbon
import Foundation

/// 全局快捷键组合：keyCode 使用 Carbon 虚拟键码，modifiers 使用 Carbon 修饰键掩码。
struct HotKeyCombination: Codable, Equatable, Hashable {
    var keyCode: UInt32
    var modifiers: UInt32

    static let `default` = HotKeyCombination(
        keyCode: UInt32(kVK_ANSI_V),
        modifiers: UInt32(cmdKey | shiftKey)
    )

    /// 至少需要一个修饰键，避免独占普通按键影响正常输入。
    var isValid: Bool {
        (modifiers & UInt32(cmdKey | shiftKey | optionKey | controlKey)) != 0
    }

    var displayString: String {
        var parts: [String] = []
        if modifiers & UInt32(cmdKey) != 0 { parts.append("⌘") }
        if modifiers & UInt32(shiftKey) != 0 { parts.append("⇧") }
        if modifiers & UInt32(optionKey) != 0 { parts.append("⌥") }
        if modifiers & UInt32(controlKey) != 0 { parts.append("⌃") }
        parts.append(HotKeyCombination.keyName(for: keyCode))
        return parts.joined()
    }

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var value: UInt32 = 0
        if flags.contains(.command) { value |= UInt32(cmdKey) }
        if flags.contains(.shift) { value |= UInt32(shiftKey) }
        if flags.contains(.option) { value |= UInt32(optionKey) }
        if flags.contains(.control) { value |= UInt32(controlKey) }
        return value
    }

    /// 注意：Carbon 的 F1–F12 虚拟键码并非递增连续（F1=122, F12=111），
    /// 因此不能使用范围表达式，需用显式映射。
    private static let specialKeyNames: [UInt32: String] = [
        UInt32(kVK_Space): "Space",
        UInt32(kVK_Return): "↩",
        UInt32(kVK_Tab): "⇥",
        UInt32(kVK_Delete): "⌫",
        UInt32(kVK_ForwardDelete): "⌦",
        UInt32(kVK_Escape): "⎋",
        UInt32(kVK_LeftArrow): "←",
        UInt32(kVK_RightArrow): "→",
        UInt32(kVK_UpArrow): "↑",
        UInt32(kVK_DownArrow): "↓",
        UInt32(kVK_Home): "↖",
        UInt32(kVK_End): "↘",
        UInt32(kVK_PageUp): "⇞",
        UInt32(kVK_PageDown): "⇟",
        UInt32(kVK_F1): "F1",
        UInt32(kVK_F2): "F2",
        UInt32(kVK_F3): "F3",
        UInt32(kVK_F4): "F4",
        UInt32(kVK_F5): "F5",
        UInt32(kVK_F6): "F6",
        UInt32(kVK_F7): "F7",
        UInt32(kVK_F8): "F8",
        UInt32(kVK_F9): "F9",
        UInt32(kVK_F10): "F10",
        UInt32(kVK_F11): "F11",
        UInt32(kVK_F12): "F12"
    ]

    static func keyName(for code: UInt32) -> String {
        if let name = specialKeyNames[code] { return name }

        // 依据当前键盘布局将虚拟键码转换为可读字符。
        let inputSource = TISCopyCurrentKeyboardLayoutInputSource().takeRetainedValue()
        guard let property = TISGetInputSourceProperty(inputSource, kTISPropertyUnicodeKeyLayoutData) else {
            return "键 \(code)"
        }
        let layoutData = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue()
        guard let bytes = CFDataGetBytePtr(layoutData) else { return "键 \(code)" }
        let layout = UnsafeRawPointer(bytes).assumingMemoryBound(to: UCKeyboardLayout.self)

        var deadKeyState: UInt32 = 0
        var chars = [UniChar](repeating: 0, count: 4)
        var length = 0
        let status = UCKeyTranslate(
            layout,
            UInt16(code),
            UInt16(kUCKeyActionDown),
            0,
            UInt32(LMGetKbdType()),
            UInt32(kUCKeyTranslateNoDeadKeysBit),
            &deadKeyState,
            chars.count,
            &length,
            &chars
        )
        guard status == noErr, length > 0 else { return "键 \(code)" }
        return String(utf16CodeUnits: chars, count: length).uppercased()
    }
}

/// 快捷键配置持久化与注册状态。
final class HotKeySettings: ObservableObject {
    private static let storageKey = "TinyClip.hotkey"

    @Published var combo: HotKeyCombination {
        didSet {
            if let data = try? JSONEncoder().encode(combo) {
                UserDefaults.standard.set(data, forKey: Self.storageKey)
            }
        }
    }
    @Published var registrationError: String?

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(HotKeyCombination.self, from: data),
           decoded.isValid {
            combo = decoded
        } else {
            combo = .default
        }
    }
}

/// 封装 Carbon 全局热键注册与事件分发。
final class HotKeyManager {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private let onTrigger: () -> Void
    private var lastFire: TimeInterval = 0

    init(onTrigger: @escaping () -> Void) {
        self.onTrigger = onTrigger
        installEventHandler()
    }

    deinit {
        unregister()
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
            eventHandlerRef = nil
        }
    }

    @discardableResult
    func register(_ combo: HotKeyCombination) -> OSStatus {
        unregister()
        let hotKeyID = EventHotKeyID(signature: OSType(0x54494E59), id: 1)
        return RegisterEventHotKey(
            combo.keyCode,
            combo.modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }

    func unregister() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
    }

    private func installEventHandler() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let context = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData -> OSStatus in
                guard let userData = userData else { return noErr }
                let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
                manager.handlePress()
                return noErr
            },
            1,
            &eventType,
            context,
            &eventHandlerRef
        )
    }

    private func handlePress() {
        // 部分环境下 Carbon 热键可能被重复投递，直接转发会导致「显示→立刻关闭」的闪烁。
        let now = Date.timeIntervalSinceReferenceDate
        guard now - lastFire > 0.2 else { return }
        lastFire = now
        DispatchQueue.main.async { [weak self] in
            self?.onTrigger()
        }
    }
}
