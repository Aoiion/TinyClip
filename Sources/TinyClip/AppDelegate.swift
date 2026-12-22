import AppKit
import Carbon
import SwiftUI

struct ClipItem: Codable, Identifiable, Equatable {
    let id: UUID
    let text: String
    var createdAt: Date
    var pinned: Bool
}

final class ClipboardStore: ObservableObject {
    @Published private(set) var items: [ClipItem] = []
    @Published var searchText: String = ""

    private let maxHistory = 200

    private let fileURL: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("TinyClip", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("history.json")
    }()

    init() {
        load()
    }

    var filteredItems: [ClipItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return items }
        return items.filter { $0.text.localizedCaseInsensitiveContains(query) }
    }

    func add(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if let index = items.firstIndex(where: { $0.text == trimmed }) {
            var item = items.remove(at: index)
            item.createdAt = Date()
            items.insert(item, at: 0)
        } else {
            let item = ClipItem(id: UUID(), text: trimmed, createdAt: Date(), pinned: false)
            items.insert(item, at: 0)
        }

        enforceLimit()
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

struct ClipboardPanel: View {
    @ObservedObject var store: ClipboardStore
    @ObservedObject var hotKeySettings: HotKeySettings
    let onOpenSettings: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("搜索历史…", text: $store.searchText)
                    .textFieldStyle(.plain)
                if !store.searchText.isEmpty {
                    Button {
                        store.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)

            Divider()

            if store.filteredItems.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "doc.on.doc").font(.system(size: 28)).foregroundColor(.secondary)
                    Text("暂无剪贴板记录").foregroundColor(.secondary)
                    Spacer()
                }
            } else {
                List {
                    ForEach(store.filteredItems) { item in
                        HStack(alignment: .top, spacing: 8) {
                            Button {
                                store.copy(item)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.text)
                                        .font(.system(size: 13))
                                        .lineLimit(3)
                                        .multilineTextAlignment(.leading)
                                    Text(item.createdAt, style: .relative)
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)

                            Button {
                                store.togglePin(item)
                            } label: {
                                Image(systemName: item.pinned ? "pin.fill" : "pin")
                            }
                            .buttonStyle(.plain)
                            .help(item.pinned ? "取消固定" : "固定")

                            Button {
                                store.remove(item)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.plain)
                            .help("删除")
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listStyle(.plain)
            }

            Divider()

            HStack(spacing: 8) {
                Button("清空未固定") { store.clearHistory() }
                Button("快捷键 \(hotKeySettings.combo.displayString)") { onOpenSettings() }
                    .help("自定义全局快捷键")
                Spacer()
                Text("\(store.items.count) 条")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Button("退出") { NSApp.terminate(nil) }
            }
            .padding(10)
        }
        .frame(width: 380, height: 460)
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
    private var escapeMonitor: Any?

    private let store = ClipboardStore()
    private let hotKeySettings = HotKeySettings()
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
                return NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: "TinyClip")
            }()
            button.image = icon
            button.toolTip = "TinyClip — 剪贴板历史（右键可设置快捷键）"
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.action = #selector(handleStatusItemAction)
            button.target = self
        }

        popover = NSPopover()
        popover.contentViewController = NSHostingController(
            rootView: ClipboardPanel(
                store: store,
                hotKeySettings: hotKeySettings,
                onOpenSettings: { [weak self] in self?.openSettings() }
            )
        )
        // 关键：macOS 14+ 下 .transient 弹窗由全局热键在 Cocoa 事件会话之外唤起时，
        // 会因激活态变化被系统立即自动关闭；改为 .applicationDefined 后自行管理关闭时机。
        popover.behavior = .applicationDefined
        popover.contentSize = NSSize(width: 380, height: 460)

        lastChangeCount = NSPasteboard.general.changeCount
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.readClipboard()
        }

        installDismissalMonitors()
        applyHotKey(hotKeySettings.combo)
    }

    // MARK: - 面板开关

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
        // 先激活应用再展示弹窗，避免展示后因焦点切换触发系统关闭。
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKeyAndOrderFront(nil)
    }

    private func closePanel() {
        // .applicationDefined 下 performClose 可能被窗口策略忽略，直接调用 close() 更可靠。
        popover.close()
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
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }
            if event.keyCode == UInt16(kVK_Escape), self.popover.isShown {
                self.closePanel()
                return nil
            }
            return event
        }
    }

    // MARK: - 菜单栏与快捷键设置

    private func showStatusMenu() {
        let menu = NSMenu()
        let openItem = NSMenuItem(title: "打开剪贴板", action: #selector(togglePanel), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let settingsItem = NSMenuItem(title: "自定义快捷键…", action: #selector(openSettings), keyEquivalent: "")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "退出 TinyClip", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        showingMenu = true
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
        showingMenu = false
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
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 370, height: 300),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "TinyClip 快捷键设置"
        window.contentView = NSHostingView(rootView: view)
        window.center()
        window.isReleasedWhenClosed = false
        window.level = .floating
        settingsWindow = window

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
        store.add(text)
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        if let monitor = outsideClickMonitor { NSEvent.removeMonitor(monitor) }
        if let monitor = escapeMonitor { NSEvent.removeMonitor(monitor) }
        hotKeyManager.unregister()
    }
}
