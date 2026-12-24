import AppKit
import Carbon
import SwiftUI

/// 面板内键盘操作产生的动作，由 AppDelegate 执行副作用（复制、关闭、固定等）。
enum PanelKeyAction {
    case none
    case consume
    case close
    case copyAndPromote(ClipItem)
    case copyAndReturn(ClipItem)
    case togglePin(ClipItem)
    case delete(ClipItem)
    case focusSearch
}

/// 面板选中态与平滑滚动请求。
final class PanelState: ObservableObject {
    struct ScrollRequest: Equatable {
        let id: UUID
        let nonce: Int
        let anchor: UnitPoint
    }

    @Published private(set) var selectedID: UUID?
    @Published private(set) var scrollRequest = ScrollRequest(id: UUID(), nonce: 0, anchor: .center)
    @Published private(set) var focusSearchNonce = 0
    @Published private(set) var copiedID: UUID?
    @Published private(set) var isPromoting = false

    private var copiedResetWorkItem: DispatchWorkItem?

    /// Carbon 虚拟键码：ANSI 1–9 对应顺序键位，显式列出以防布局差异。
    private static let digitKeyCodes: [UInt16] = [
        UInt16(kVK_ANSI_1), UInt16(kVK_ANSI_2), UInt16(kVK_ANSI_3),
        UInt16(kVK_ANSI_4), UInt16(kVK_ANSI_5), UInt16(kVK_ANSI_6),
        UInt16(kVK_ANSI_7), UInt16(kVK_ANSI_8), UInt16(kVK_ANSI_9)
    ]

    /// 置顶动画进行中冻结选中同步，避免抽出瞬间高亮跳到相邻条目。
    func beginPromotion() {
        isPromoting = true
    }

    func endPromotion() {
        isPromoting = false
    }

    /// 打开面板或列表变化时保证选中项始终有效。
    func syncSelection(with items: [ClipItem]) {
        guard !isPromoting else { return }
        guard !items.isEmpty else {
            if selectedID != nil { selectedID = nil }
            return
        }
        if let id = selectedID, items.contains(where: { $0.id == id }) { return }
        selectedID = items.first?.id
    }

    func reset(in items: [ClipItem]) {
        selectedID = items.first?.id
        copiedID = nil
        copiedResetWorkItem?.cancel()
        if let id = selectedID {
            scrollRequest = ScrollRequest(id: id, nonce: scrollRequest.nonce + 1, anchor: .top)
        }
    }

    func select(_ id: UUID, in items: [ClipItem], scroll: Bool = true, anchor: UnitPoint = .center) {
        guard items.contains(where: { $0.id == id }) else { return }
        if selectedID != id {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.88)) {
                selectedID = id
            }
        }
        if scroll {
            scrollRequest = ScrollRequest(id: id, nonce: scrollRequest.nonce + 1, anchor: anchor)
        }
    }

    /// 复制成功后短暂显示「已复制」反馈，即便该条已在首位也有明确确认。
    func markCopied(_ id: UUID) {
        copiedResetWorkItem?.cancel()
        withAnimation(.spring(response: 0.22, dampingFraction: 0.9)) {
            copiedID = id
        }
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeOut(duration: 0.2)) {
                self?.copiedID = nil
            }
        }
        copiedResetWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9, execute: work)
    }

    func move(by delta: Int, in items: [ClipItem]) {
        guard !items.isEmpty else { return }
        let currentIndex = selectedID.flatMap { id in
            items.firstIndex(where: { $0.id == id })
        } ?? -1
        let nextIndex: Int
        if currentIndex < 0 {
            nextIndex = delta > 0 ? 0 : items.count - 1
        } else {
            nextIndex = max(0, min(items.count - 1, currentIndex + delta))
        }
        select(items[nextIndex].id, in: items, scroll: true)
    }

    /// 解析面板内快捷键；返回 .none 表示不拦截，交由系统或搜索框处理。
    func handleKey(_ event: NSEvent, items: [ClipItem]) -> PanelKeyAction {
        let flags = event.modifierFlags
        let command = flags.contains(.command)
        let otherModifiers = flags.contains(.shift) || flags.contains(.option) || flags.contains(.control)

        switch Int(event.keyCode) {
        case Int(kVK_Escape):
            return .close
        case Int(kVK_UpArrow):
            move(by: -1, in: items)
            return .consume
        case Int(kVK_DownArrow):
            move(by: 1, in: items)
            return .consume
        case Int(kVK_Return), Int(kVK_ANSI_KeypadEnter):
            if let item = item(for: selectedID, in: items) {
                return flags.contains(.shift) ? .copyAndReturn(item) : .copyAndPromote(item)
            }
            return .consume
        default:
            break
        }

        guard command else { return .none }

        if !otherModifiers, let digitIndex = Self.digitKeyCodes.firstIndex(of: event.keyCode) {
            if digitIndex < items.count {
                let item = items[digitIndex]
                select(item.id, in: items, scroll: true)
                return .copyAndPromote(item)
            }
            return .consume
        }

        switch Int(event.keyCode) {
        case Int(kVK_ANSI_F):
            focusSearchNonce += 1
            return .consume
        case Int(kVK_ANSI_D):
            if let item = item(for: selectedID, in: items) {
                return .togglePin(item)
            }
            return .consume
        case Int(kVK_Delete):
            if let item = item(for: selectedID, in: items) {
                return .delete(item)
            }
            return .consume
        default:
            return .none
        }
    }

    private func item(for id: UUID?, in items: [ClipItem]) -> ClipItem? {
        guard let id = id else { return nil }
        return items.first { $0.id == id }
    }
}
