import AppKit

// NSApplication.delegate 是弱引用，必须在全局作用域强持有委托对象，
// 否则 applicationDidFinishLaunching 不会被调用。
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
