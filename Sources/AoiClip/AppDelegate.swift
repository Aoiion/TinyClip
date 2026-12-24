import AppKit
import Carbon
import SwiftUI

struct ClipItem: Codable, Identifiable, Equatable {
    let id: UUID
    let text: String
    var createdAt: Date
    var pinned: Bool
    var sourceApp: String? = nil
}

final class ClipboardStore: ObservableObject {
    @Published private(set) var items: [ClipItem] = []
    @Published var searchText: String = ""
    @Published var showPinnedOnly: Bool = false

    private let maxHistory = 200

    private let fileURL: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("AoiClip", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("history.json")
    }()

    private static let legacyFileURL: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("TinyClip", isDirectory: true)
            .appendingPathComponent("history.json")
    }()

    init() {
        migrateLegacyHistoryIfNeeded()
        load()
    }

    /// 从旧版 TinyClip 首次迁移历史记录，保留旧文件作为备份，不覆盖已有新数据。
    private func migrateLegacyHistoryIfNeeded() {
        let fm = FileManager.default
        guard !fm.fileExists(atPath: fileURL.path),
              fm.fileExists(atPath: Self.legacyFileURL.path) else { return }
        try? fm.copyItem(at: Self.legacyFileURL, to: fileURL)
    }

    var filteredItems: [ClipItem] {
        var result = showPinnedOnly ? items.filter { $0.pinned } : items
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !query.isEmpty {
            result = result.filter { $0.text.localizedCaseInsensitiveContains(query) }
        }
        return result
    }

    var pinnedCount: Int { items.filter { $0.pinned }.count }

    func add(_ text: String, sourceApp: String? = nil) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if let index = items.firstIndex(where: { $0.text == trimmed }) {
            var item = items.remove(at: index)
            item.createdAt = Date()
            item.sourceApp = sourceApp ?? item.sourceApp
            items.insert(item, at: 0)
        } else {
            let item = ClipItem(id: UUID(), text: trimmed, createdAt: Date(), pinned: false, sourceApp: sourceApp)
            items.insert(item, at: 0)
        }

        enforceLimit()
        save()
    }

    /// 置顶动画第一阶段：把记录从原位置抽出。
    func detach(_ item: ClipItem) -> ClipItem? {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return nil }
        return items.remove(at: index)
    }

    /// 置顶动画第二阶段：将抽出的记录刷新时间后插回首位。
    func insertAtTop(_ item: ClipItem) {
        var moved = item
        moved.createdAt = Date()
        items.insert(moved, at: 0)
        save()
    }

    /// 复制确认后将该条移至首位并刷新时间。
    func promoteToFront(_ item: ClipItem) {
        guard var moved = detach(item) else { return }
        moved.createdAt = Date()
        items.insert(moved, at: 0)
        save()
    }

    func togglePin(_ item: ClipItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].pinned.toggle()
        save()
    }

    func remove(_ item: ClipItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    func clearHistory() {
        items.removeAll { !$0.pinned }
        save()
    }

    func copy(_ item: ClipItem) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(item.text, forType: .string)
    }

    private func enforceLimit() {
        let unpinned = items.filter { !$0.pinned }
        guard unpinned.count > maxHistory else { return }
        let ids = Set(unpinned.dropFirst(maxHistory).map { $0.id })
        items.removeAll { ids.contains($0.id) }
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([ClipItem].self, from: data) else { return }
        items = decoded.sorted { $0.createdAt > $1.createdAt }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

/// macOS 原生材质背景（popover / 深色模式自动适配）。
private struct VisualEffectBackground: NSViewRepresentable {
    let material: NSVisualEffectView.Material

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
    }
}

private struct ClipboardRow: View {
    let item: ClipItem
    let shortcutIndex: Int?
    let isSelected: Bool
    let isCopied: Bool
    let isDark: Bool
    let onCopy: () -> Void
    let onCopyAndReturn: () -> Void
    let onTogglePin: () -> Void
    let onRemove: () -> Void

    @State private var hovering = false

    /// 用来源应用与内容特征替代无实际价值的相对时间。
    private var metaText: String {
        var parts: [String] = []
        if let app = item.sourceApp, !app.isEmpty { parts.append(app) }
        let lines = item.text.split(separator: "\n", omittingEmptySubsequences: false).count
        let chars = item.text.count
        if item.text.hasPrefix("http://") || item.text.hasPrefix("https://") {
            parts.append("链接")
        } else if lines > 1 {
            parts.append("\(lines) 行 · \(chars) 字")
        } else if chars > 60 {
            parts.append("\(chars) 字")
        }
        return parts.joined(separator: "  ·  ")
    }

    private var rowBackground: Color {
        if isSelected {
            return Color.accentColor.opacity(isDark ? 0.26 : 0.13)
        }
        if hovering {
            return Color.primary.opacity(isDark ? 0.06 : 0.045)
        }
        return Color.primary.opacity(isDark ? 0.025 : 0.018)
    }

    private var rowBorder: Color {
        if isSelected {
            return Color.accentColor.opacity(isDark ? 0.42 : 0.28)
        }
        return Color.primary.opacity(isDark ? 0.06 : 0.055)
    }

    var body: some View {
        HStack(spacing: 0) {
            // 固定宽度的强调指示条：只变透明度与纵向缩放，避免布局位移引发 hover 抖动。
            ZStack {
                Capsule()
                    .fill(Color.accentColor)
                    .frame(width: 3, height: 26)
                    .scaleEffect(y: isSelected ? 1 : 0.4, anchor: .center)
                    .opacity(isSelected ? 1 : 0)
            }
            .frame(width: 3, height: 26)
            .padding(.trailing, 9)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.text)
                    .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if !metaText.isEmpty || item.pinned {
                    HStack(spacing: 6) {
                        if !metaText.isEmpty {
                            Text(metaText)
                                .font(.system(size: 10.5))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        if item.pinned {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 9))
                                .foregroundColor(Color.accentColor)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture(count: 2, perform: onCopy)

            HStack(spacing: 4) {
                // 固定宽度容器 + 纯透明度切换，避免「已复制」与序号角标在转场瞬间重叠或推动按钮。
                ZStack(alignment: .trailing) {
                    if let index = shortcutIndex {
                        Text("⌘\(index)")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(
                                Capsule()
                                    .fill(isSelected
                                          ? Color.accentColor
                                          : Color.primary.opacity(isDark ? 0.08 : 0.06))
                            )
                            .foregroundColor(isSelected ? .white : .secondary)
                            .opacity(isCopied ? 0 : 1)
                    }
                    HStack(spacing: 3) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                        Text("已复制")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.accentColor))
                    .opacity(isCopied ? 1 : 0)
                }
                .frame(width: 54, alignment: .trailing)

                Button(action: onCopyAndReturn) {
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
                .help("复制并切回原应用 (⇧↩)")

                Button(action: onTogglePin) {
                    Image(systemName: item.pinned ? "pin.fill" : "pin")
                        .font(.system(size: 11))
                        .foregroundColor(item.pinned ? Color.accentColor : .secondary)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
                .help(item.pinned ? "取消固定 (⌘D)" : "固定 (⌘D)")

                Button(action: onRemove) {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
                .help("删除 (⌘⌫)")
            }
            .opacity(isSelected || hovering ? 1 : 0.55)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(rowBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(rowBorder, lineWidth: isSelected ? 1 : 0.5)
                )
        )
        .animation(.spring(response: 0.24, dampingFraction: 0.88), value: isSelected)
        .animation(.easeOut(duration: 0.12), value: hovering)
        .animation(.spring(response: 0.22, dampingFraction: 0.9), value: isCopied)
        .onHover { hovering = $0 }
        .transition(
            .asymmetric(
                insertion: .move(edge: .top).combined(with: .opacity),
                removal: .opacity.combined(with: .scale(scale: 0.97))
            )
        )
    }
}

struct ClipboardPanel: View {
    @ObservedObject var store: ClipboardStore
    @ObservedObject var hotKeySettings: HotKeySettings
    @ObservedObject var themeSettings: ThemeSettings
    @ObservedObject var panelState: PanelState
    let onCopy: (ClipItem) -> Void
    let onCopyAndReturn: (ClipItem) -> Void
    let onOpenSettings: () -> Void
    let onThemeChange: (PanelTheme) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var searchFocused: Bool

    private var isDark: Bool { colorScheme == .dark }
    private var items: [ClipItem] { store.filteredItems }

    var body: some View {
        VStack(spacing: 0) {
            // 搜索栏
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)
                TextField("搜索剪贴板历史…", text: $store.searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .focused($searchFocused)
                if !store.searchText.isEmpty {
                    Button {
                        store.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("清空搜索")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.primary.opacity(isDark ? 0.075 : 0.055))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(searchFocused
                                    ? Color.accentColor.opacity(0.35)
                                    : Color.primary.opacity(0.04),
                                    lineWidth: searchFocused ? 1 : 0.5)
                    )
            )
            .animation(.easeOut(duration: 0.15), value: searchFocused)
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 10)

            Divider()
                .background(Color.primary.opacity(0.08))

            // 历史列表
            if items.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: store.searchText.isEmpty ? "doc.on.doc" : "magnifyingglass")
                        .font(.system(size: 28, weight: .light))
                        .foregroundColor(.secondary.opacity(0.7))
                    Text(store.searchText.isEmpty ? "暂无剪贴板记录" : "没有匹配的记录")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: true) {
                        // 使用 VStack 而非 LazyVStack：SwiftUI 对 ForEach 数据源重排的
                        // 位置插值动画在 VStack 中更稳定，确保「置顶」过程丝滑可见。
                        VStack(spacing: 4) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                                ClipboardRow(
                                    item: item,
                                    shortcutIndex: index < 9 ? index + 1 : nil,
                                    isSelected: panelState.selectedID == item.id,
                                    isCopied: panelState.copiedID == item.id,
                                    isDark: isDark,
                                    onCopy: { onCopy(item) },
                                    onCopyAndReturn: { onCopyAndReturn(item) },
                                    onTogglePin: { store.togglePin(item) },
                                    onRemove: { store.remove(item) }
                                )
                                .contentShape(Rectangle())
                                .onHover { hovering in
                                    if hovering {
                                        panelState.select(item.id, in: items, scroll: false)
                                    }
                                }
                                .id(item.id)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                    }
                    .onReceive(panelState.$scrollRequest) { request in
                        withAnimation(.easeOut(duration: 0.18)) {
                            proxy.scrollTo(request.id, anchor: request.anchor)
                        }
                    }
                }
            }

            Divider()
                .background(Color.primary.opacity(0.08))

            // 底部工具栏
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Text("↑↓ 移动  ·  ⌘1–9 直达  ·  双击 / ↩ 复制置顶  ·  ⇧↩ 切回原应用")
                        .font(.system(size: 9.5, weight: .regular))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Text("\(store.items.count) 条")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 10) {
                    Button("清空未固定") { store.clearHistory() }
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .buttonStyle(.plain)
                        .help("仅删除未固定的历史记录")

                    Button {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.88)) {
                            store.showPinnedOnly.toggle()
                        }
                    } label: {
                        Text(store.showPinnedOnly ? "固定 \(store.pinnedCount)" : "只看固定 \(store.pinnedCount)")
                            .font(.system(size: 11))
                            .foregroundColor(store.showPinnedOnly ? Color.accentColor : .secondary)
                    }
                    .buttonStyle(.plain)
                    .help("切换仅显示已固定的记录")

                    Spacer()

                    Menu {
                        ForEach(PanelTheme.allCases) { theme in
                            Button {
                                onThemeChange(theme)
                            } label: {
                                Label(theme.title, systemImage: theme.iconName)
                                if themeSettings.theme == theme {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    } label: {
                        Image(systemName: themeSettings.theme.iconName)
                            .font(.system(size: 12.5))
                            .foregroundColor(.secondary)
                            .frame(width: 22, height: 22)
                    }
                    .help("外观主题")

                    Button {
                        onOpenSettings()
                    } label: {
                        Image(systemName: "keyboard")
                            .font(.system(size: 12.5))
                            .foregroundColor(.secondary)
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.plain)
                    .help("自定义全局快捷键：\(hotKeySettings.combo.displayString)")

                    Button("退出") { NSApp.terminate(nil) }
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
        }
        .frame(width: 400, height: 500)
        .background(VisualEffectBackground(material: .popover))
        .preferredColorScheme(themeSettings.theme.colorScheme)
        .onChange(of: store.items) { _ in panelState.syncSelection(with: items) }
        .onChange(of: store.searchText) { _ in panelState.syncSelection(with: items) }
        .onChange(of: store.showPinnedOnly) { _ in panelState.syncSelection(with: items) }
        .onReceive(panelState.$focusSearchNonce) { _ in searchFocused = true }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var settingsWindow: NSWindow?
    private var timer: Timer!
    private var lastChangeCount: Int = 0
    private var lastToggleAt: TimeInterval = 0
    private var showingMenu = false
    private var outsideClickMonitor: Any?
    private var keyMonitor: Any?
    private var previousApp: NSRunningApplication?

    private let store = ClipboardStore()
    private let hotKeySettings = HotKeySettings()
    private let themeSettings = ThemeSettings()
    private let panelState = PanelState()
    private lazy var hotKeyManager = HotKeyManager { [weak self] in
        self?.togglePanel()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            // macOS 12 不含 SF Symbol "clipboard"，使用自定义模板图标以兼容并统一视觉。
            let icon: NSImage? = {
                if let url = Bundle.main.url(forResource: "MenuBarIcon", withExtension: "png"),
                   let image = NSImage(contentsOf: url) {
                    image.isTemplate = true
                    image.size = NSSize(width: 18, height: 18)
                    return image
                }
                return NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: "AoiClip")
            }()
            button.image = icon
            button.toolTip = "AoiClip — 剪贴板历史（右键可设置外观与快捷键）"
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.action = #selector(handleStatusItemAction)
            button.target = self
        }

        popover = NSPopover()
        popover.contentViewController = NSHostingController(rootView: makePanelView())
        // 关键：macOS 14+ 下 .transient 弹窗由全局热键在 Cocoa 事件会话之外唤起时，
        // 会因激活态变化被系统立即自动关闭；改为 .applicationDefined 后自行管理关闭时机。
        popover.behavior = .applicationDefined
        popover.contentSize = NSSize(width: 400, height: 500)

        lastChangeCount = NSPasteboard.general.changeCount
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.readClipboard()
        }

        installDismissalMonitors()
        applyHotKey(hotKeySettings.combo)
        applyAppearance()
    }

    // MARK: - 面板开关

    private func makePanelView() -> ClipboardPanel {
        ClipboardPanel(
            store: store,
            hotKeySettings: hotKeySettings,
            themeSettings: themeSettings,
            panelState: panelState,
            onCopy: { [weak self] in self?.copyAndPromote($0) },
            onCopyAndReturn: { [weak self] in self?.copyAndReturnToPreviousApp($0) },
            onOpenSettings: { [weak self] in self?.openSettings() },
            onThemeChange: { [weak self] in self?.setTheme($0) }
        )
    }

    @objc private func handleStatusItemAction() {
        if showingMenu { return }
        if let event = NSApp.currentEvent, event.type == .rightMouseUp {
            showStatusMenu()
        } else {
            togglePanel()
        }
    }

    @objc private func togglePanel() {
        let now = Date.timeIntervalSinceReferenceDate
        guard now - lastToggleAt > 0.15 else { return }
        lastToggleAt = now

        if popover.isShown {
            closePanel()
        } else {
            openPanel()
        }
    }

    private func openPanel() {
        guard let button = statusItem.button else { return }
        settingsWindow?.orderOut(nil)
        applyAppearance()
        panelState.reset(in: store.filteredItems)
        // 在激活自身前记下用户原本所在的应用，供「复制并切回原应用」使用。
        let frontmost = NSWorkspace.shared.frontmostApplication
        if frontmost?.bundleIdentifier != Bundle.main.bundleIdentifier {
            previousApp = frontmost
        }
        // 先激活应用再展示弹窗，避免展示后因焦点切换触发系统关闭。
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        if let window = popover.contentViewController?.view.window {
            // 弹窗显示后窗口对象才存在，此时同步 appearance 才能保证深浅主题与窗口材质一致。
            applyAppearance()
            window.level = .floating
            window.makeKeyAndOrderFront(nil)
        }
    }

    private func closePanel() {
        // .applicationDefined 下 performClose 可能被窗口策略忽略，直接调用 close() 更可靠。
        popover.close()
    }

    /// 复制确认：写入剪贴板后，以「抽出 → 顶部滑入」两段原生转场将记录平滑置顶。
    private func copyAndPromote(_ item: ClipItem) {
        store.copy(item)
        // 同步剪贴板计数，避免把「面板内主动复制」误判为外部新复制。
        lastChangeCount = NSPasteboard.general.changeCount
        panelState.beginPromotion()
        panelState.markCopied(item.id)
        withAnimation(.easeOut(duration: 0.14)) {
            _ = store.detach(item)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self = self else { return }
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                if self.store.showPinnedOnly && !item.pinned {
                    self.store.showPinnedOnly = false
                }
                self.store.insertAtTop(item)
            }
            self.panelState.endPromotion()
            self.panelState.select(item.id, in: self.store.filteredItems, scroll: true, anchor: .top)
        }
    }

    /// 复制并切回打开面板前所在的应用，用户可直接 ⌘V 粘贴。
    private func copyAndReturnToPreviousApp(_ item: ClipItem) {
        copyAndPromote(item)
        closePanel()
        if let app = previousApp, !app.isTerminated,
           app.bundleIdentifier != Bundle.main.bundleIdentifier {
            app.activate()
        }
    }

    private func installDismissalMonitors() {
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self = self, self.popover.isShown else { return }
            // 点击状态栏图标本身时交给按钮 action 处理，避免先关闭再打开造成闪烁。
            if let frame = self.statusItem.button?.window?.frame, frame.contains(NSEvent.mouseLocation) {
                return
            }
            self.closePanel()
        }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self, self.popover.isShown else { return event }
            switch self.panelState.handleKey(event, items: self.store.filteredItems) {
            case .none:
                return event
            case .close:
                self.closePanel()
                return nil
            case .consume, .focusSearch:
                return nil
            case .copyAndPromote(let item):
                self.copyAndPromote(item)
                return nil
            case .copyAndReturn(let item):
                self.copyAndReturnToPreviousApp(item)
                return nil
            case .togglePin(let item):
                self.store.togglePin(item)
                return nil
            case .delete(let item):
                self.store.remove(item)
                self.panelState.syncSelection(with: self.store.filteredItems)
                return nil
            }
        }
    }

    // MARK: - 外观与菜单栏

    private func setTheme(_ theme: PanelTheme) {
        themeSettings.theme = theme
        applyAppearance()
    }

    private func applyAppearance() {
        let appearance = themeSettings.theme.appearance
        popover.contentViewController?.view.window?.appearance = appearance
        settingsWindow?.appearance = appearance
    }

    private func showStatusMenu() {
        let menu = NSMenu()
        let openItem = NSMenuItem(title: "打开剪贴板", action: #selector(togglePanel), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let settingsItem = NSMenuItem(title: "自定义快捷键…", action: #selector(openSettings), keyEquivalent: "")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let themeMenu = NSMenu()
        for (index, theme) in PanelTheme.allCases.enumerated() {
            let item = NSMenuItem(title: theme.title, action: #selector(selectTheme(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            item.state = themeSettings.theme == theme ? .on : .off
            themeMenu.addItem(item)
        }
        let appearanceItem = NSMenuItem(title: "外观", action: nil, keyEquivalent: "")
        appearanceItem.submenu = themeMenu
        menu.addItem(appearanceItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "退出 AoiClip", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        showingMenu = true
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
        showingMenu = false
    }

    @objc private func selectTheme(_ sender: NSMenuItem) {
        guard sender.tag >= 0, sender.tag < PanelTheme.allCases.count else { return }
        setTheme(PanelTheme.allCases[sender.tag])
    }

    @objc private func openSettings() {
        closePanel()
        if let window = settingsWindow, window.isVisible {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let view = HotKeySettingsView(settings: hotKeySettings) { [weak self] combo in
            self?.applyHotKey(combo)
        }
        .environment(\.colorScheme, themeSettings.theme.colorScheme ?? .light)
        .preferredColorScheme(themeSettings.theme.colorScheme)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 370, height: 300),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "AoiClip 快捷键设置"
        window.contentView = NSHostingView(rootView: view)
        window.center()
        window.isReleasedWhenClosed = false
        window.level = .floating
        settingsWindow = window
        applyAppearance()

        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    private func applyHotKey(_ combo: HotKeyCombination) {
        hotKeySettings.combo = combo
        let status = hotKeyManager.register(combo)
        hotKeySettings.registrationError = status == noErr
            ? nil
            : "快捷键注册失败（错误码 \(status)）：可能已被其他应用占用，请更换组合。"
    }

    private func readClipboard() {
        let pasteboard = NSPasteboard.general
        guard pasteboard.changeCount != lastChangeCount else { return }
        lastChangeCount = pasteboard.changeCount
        guard let text = pasteboard.string(forType: .string) else { return }
        let sourceApp = NSWorkspace.shared.frontmostApplication?.localizedName
        store.add(text, sourceApp: sourceApp)
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        if let monitor = outsideClickMonitor { NSEvent.removeMonitor(monitor) }
        if let monitor = keyMonitor { NSEvent.removeMonitor(monitor) }
        hotKeyManager.unregister()
    }
}
