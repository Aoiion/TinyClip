import AppKit

// 由旧版 TinyClip（com.aoiion.tinyclip）迁移自定义快捷键与主题设置。
// 必须在 AppDelegate 属性初始化之前执行，保证新设置对象读到迁移后的值。
_ = {
    guard let legacy = UserDefaults(suiteName: "com.aoiion.tinyclip") else { return }
    let current = UserDefaults.standard
    for (oldKey, newKey) in [("TinyClip.hotkey", "AoiClip.hotkey"),
                             ("TinyClip.theme", "AoiClip.theme")] {
        guard current.object(forKey: newKey) == nil,
              let value = legacy.object(forKey: oldKey) else { continue }
        current.set(value, forKey: newKey)
    }
}()

// NSApplication.delegate 是弱引用，必须在全局作用域强持有委托对象，
// 否则 applicationDidFinishLaunching 不会被调用。
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
