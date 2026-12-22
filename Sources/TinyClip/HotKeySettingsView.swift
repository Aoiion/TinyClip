import AppKit
import Carbon
import SwiftUI

struct HotKeySettingsView: View {
    @ObservedObject var settings: HotKeySettings
    let onApply: (HotKeyCombination) -> Void

    @State private var recording = false
    @State private var monitor: Any?

    private let presets: [HotKeyCombination] = [
        HotKeyCombination(keyCode: UInt32(kVK_ANSI_V), modifiers: UInt32(cmdKey | shiftKey)),
        HotKeyCombination(keyCode: UInt32(kVK_ANSI_C), modifiers: UInt32(cmdKey | shiftKey)),
        HotKeyCombination(keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey)),
        HotKeyCombination(keyCode: UInt32(kVK_ANSI_V), modifiers: UInt32(cmdKey | optionKey)),
        HotKeyCombination(keyCode: UInt32(kVK_ANSI_V), modifiers: UInt32(controlKey | shiftKey))
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("自定义快捷键")
                .font(.headline)
            Text("全局呼出或收起 TinyClip 剪贴板面板，修改后即时生效。")
                .font(.caption)
                .foregroundColor(.secondary)

            HStack {
                Text("当前组合")
                Spacer()
                Text(recording ? "请按下组合键…" : settings.combo.displayString)
                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(recording ? Color.accentColor.opacity(0.16) : Color.secondary.opacity(0.12))
                    )
            }

            HStack(spacing: 10) {
                Button(recording ? "取消录制" : "录制新快捷键") {
                    recording ? stopRecording() : startRecording()
                }
                Button("恢复默认 ⌘⇧V") {
                    stopRecording()
                    onApply(.default)
                }
            }

            Divider()

            Text("常用预设")
                .font(.caption)
                .foregroundColor(.secondary)
            HStack(spacing: 8) {
                ForEach(presets, id: \.self) { combo in
                    Button(combo.displayString) {
                        stopRecording()
                        onApply(combo)
                    }
                    .buttonStyle(.bordered)
                }
            }

            if let error = settings.registrationError {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("录制时请至少按住一个修饰键（⌘ / ⌥ / ⌃ / ⇧），按 Esc 取消。")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(20)
        .frame(width: 370)
        .onDisappear { stopRecording() }
    }

    private func startRecording() {
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == UInt16(kVK_Escape) {
                self.stopRecording()
                return nil
            }
            let modifiers = HotKeyCombination.carbonModifiers(from: event.modifierFlags)
            guard modifiers != 0 else { return nil }
            let combo = HotKeyCombination(keyCode: UInt32(event.keyCode), modifiers: modifiers)
            self.stopRecording()
            self.onApply(combo)
            return nil
        }
    }

    private func stopRecording() {
        recording = false
        if let monitor = monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }
}
