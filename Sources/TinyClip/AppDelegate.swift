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

            HStack {
                Button("清空未固定") { store.clearHistory() }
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
    private var timer: Timer!
    private var lastChangeCount: Int = 0
    private let store = ClipboardStore()
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?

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
            button.toolTip = "TinyClip — 剪贴板历史"
            button.action = #selector(togglePanel)
            button.target = self
        }

        popover = NSPopover()
        popover.contentViewController = NSHostingController(rootView: ClipboardPanel(store: store))
        popover.behavior = .transient
        popover.contentSize = NSSize(width: 380, height: 460)

        lastChangeCount = NSPasteboard.general.changeCount
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.readClipboard()
        }

        registerHotKey()
    }

    @objc private func togglePanel() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func readClipboard() {
        let pasteboard = NSPasteboard.general
        guard pasteboard.changeCount != lastChangeCount else { return }
        lastChangeCount = pasteboard.changeCount
        guard let text = pasteboard.string(forType: .string) else { return }
        store.add(text)
    }

    private func registerHotKey() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let context = Unmanaged.passUnretained(self).toOpaque()

        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData -> OSStatus in
                guard let userData = userData else { return noErr }
                let app = Unmanaged<AppDelegate>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async { app.togglePanel() }
                return noErr
            },
            1,
            &eventType,
            context,
            &eventHandlerRef
        )

        let hotKeyID = EventHotKeyID(signature: OSType(0x54494E59), id: 1)
        RegisterEventHotKey(
            UInt32(kVK_ANSI_V),
            UInt32(cmdKey | shiftKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        if let hotKeyRef = hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
    }
}
