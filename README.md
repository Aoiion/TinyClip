# AoiClip

一个轻量、开源、完全本地运行的 macOS 剪贴板历史工具。菜单栏常驻，不上传任何数据。

> AoiClip 为原 TinyClip 的更名版本（自 v1.1.0 起），与原项目及其他同名软件均无关联。

## 功能

- 自动记录复制过的文本内容，重复内容自动去重并置顶。
- 关键词搜索历史记录。
- 固定常用条目，不被历史清理移除。
- 全局快捷键（默认 `⌘ ⇧ V`）呼出/收起历史面板，可自定义；也可点击菜单栏图标。
- 点击条目即可复制回系统剪贴板。
- 未固定历史最多保留 200 条，可在源码中调整 `maxHistory`。

## 下载安装

在 [Releases](../../releases) 页面下载最新的 `AoiClip-vX.Y.Z.dmg`，双击挂载后会看到「将 AoiClip.app 拖入『应用程序』」的引导界面。发布包为 Universal 二进制，同时支持 Intel 与 Apple Silicon。

**从 TinyClip v1.0.x 升级**：请先退出并删除 `/Applications/TinyClip.app`，再安装 AoiClip。首次启动时会自动把旧版历史记录（`~/Library/Application Support/TinyClip/history.json`）以及自定义快捷键、主题设置迁移到新位置，旧文件保留作为备份。

**正确安装顺序**（顺序错误会触发 Gatekeeper 拦截弹窗）：

1. 双击 `.dmg` 挂载磁盘映像；
2. **先把 `AoiClip.app` 从映像窗口拖到「应用程序」文件夹**（不要直接在挂载的映像里右键打开应用，只读卷无法完成放行）；
3. 在「应用程序」中按住 Control 点击（或右键）`AoiClip.app` →「打开」→ 二次确认点「打开」。

若右键菜单中没有「打开」选项，任选其一：

- 打开「系统设置 → 隐私与安全性 → 安全性」，点「已阻止使用 AoiClip.app」旁的「仍要打开」；
- 或在终端执行 `xattr -d com.apple.quarantine /Applications/AoiClip.app` 后双击启动。

以上放行只需一次，之后可正常双击启动。由于项目未进行 Apple Developer ID 签名与公证，macOS Gatekeeper 会拦截首次打开，属于系统安全机制而非应用故障。若你自行编译源码，请确认来源可信。

## 系统要求

- macOS 12.0 或更高版本
- Apple Silicon 或 Intel 处理器
- Swift 5.7+（仅构建时需要；运行不需要额外依赖）

## 构建

```bash
./build.sh
```

构建产物为当前目录下的 `AoiClip.app`，可直接拖入「应用程序」文件夹。

如需生成带「拖入应用程序」引导界面的安装包（需安装 `dmgbuild`）：

```bash
python3 -m pip install dmgbuild==1.6.7
swift make_dmg_background.swift DmgBackground.png 1
swift make_dmg_background.swift DmgBackground@2x.png 2
./make_dmg.sh AoiClip-v1.1.0.dmg
```

也可以直接用 SwiftPM 编译：

```bash
swift build -c release
```

重新生成应用图标与菜单栏图标：

```bash
swift make_icon.swift .
iconutil -c icns AoiClip.iconset -o AppIcon.icns
```

## 使用

1. 首次运行后，菜单栏出现剪贴板图标。
2. 按默认快捷键 `⌘ ⇧ V` 或点击图标打开历史面板。
3. 在搜索框输入关键词过滤；鼠标滑过或单击条目可选中，**双击条目**复制并平滑置顶；点击图钉固定/取消固定；点击垃圾桶删除。
4. 每条记录显示来源应用与内容特征（链接 / 行数 · 字数），替代无实际参考价值的时间倒计时；底部「只看固定 N」可切换仅显示固定条目。
5. 「清空未固定」只删除未固定条目，固定项会保留。
6. 点击「退出」结束运行。

### 外观主题

面板底部点击主题图标，或**右键菜单栏图标 →「外观」**，可在「跟随系统 / 浅色 / 深色」之间切换。界面采用 macOS 原生材质与语义色，选中态、圆角卡片与工具栏按浅/深色自动适配，设置即时生效并持久化。

### 面板内快捷键

| 按键 | 功能 |
| --- | --- |
| `↑` / `↓` | 移动选中项，列表平滑滚动跟随 |
| `⌘1`–`⌘9` | 直接选中并复制对应序号的历史记录 |
| `↩` | 复制当前选中项并平滑置顶（面板保持打开，便于确认与连续选取） |
| `⇧↩` | 复制并切回打开面板前所在的应用，可直接 `⌘V` 粘贴 |
| `⌘F` | 聚焦搜索框 |
| `⌘D` | 固定 / 取消固定当前选中项 |
| `⌘⌫` | 删除当前选中项 |
| `Esc` | 关闭面板 |

前 9 条记录右侧会显示 `⌘1`–`⌘9` 角标。鼠标在列表中滑动时，选中态会随指针平滑跟随，配合左侧强调条与弹簧过渡动画，可直观确认当前选中的记录。

**复制置顶反馈**：双击、↩ 或 ⌘1–9 复制后，该条以「抽出 → 顶部滑入」两段原生转场动画平滑移至首位，同时短暂显示「✓ 已复制」徽章；即使该条原本已在首位，也能通过徽章明确确认操作已生效。

### 自定义全局快捷键

两种方式打开设置：

- **右键点击菜单栏剪贴板图标** →「自定义快捷键…」；
- 或在历史面板底部点击键盘图标。

在设置窗口中点击「录制新快捷键」并按下想要的组合键（至少包含一个修饰键），也可以直接选常用预设或恢复默认。修改即时生效并保存在 `UserDefaults`；若目标组合已被其他应用占用，窗口会显示注册失败提示，换一个组合即可。按 `Esc` 可取消录制或关闭历史面板。

## 数据存储

历史记录保存在：

```
~/Library/Application Support/AoiClip/history.json
```

格式为纯 JSON，可自行备份、查看或删除。AoiClip 不联网，不收集任何使用数据。

## 图标与视觉资产版权声明

应用图标（`AppIcon.icns`）、菜单栏图标（`MenuBarIcon.png`）与 dmg 引导背景均由仓库内的 `make_icon.swift`、`make_dmg_background.swift` 以纯 CoreGraphics 几何图形原创绘制，未使用任何第三方图标、字体文件或图片素材，亦未截取或仿制其他产品界面。上述视觉资产的著作权完整归作者 Aoiion 所有；随项目按 MIT 许可证公开发布属于授权许可，不构成著作权转让。

## 隐私说明

剪贴板工具能看到你复制过的文本。建议不要复制密码等敏感内容；如需记录，请自行评估风险。当前版本仅记录纯文本，不记录图片与文件。

## 发布新版本

每次发版按以下步骤操作，Release 会自动附带 Universal `.dmg` 与该版本的结构化中文更新说明：

1. 在 `Info.plist` 中更新 `CFBundleShortVersionString`（如 `1.1.0`）与 `CFBundleVersion`（递增 Build 号）。
2. 新建 `release-notes/v1.1.0.md`，按「更名 / 新增 / 修复 / 安装方式 / 已知限制」写明本次变更。
3. 提交并打标签推送：

```bash
git add -A
git commit -m "Release v1.1.0"
git tag v1.1.0
git push origin main
git push origin v1.1.0
```

若缺少 `release-notes/<版本号>.md`，工作流会回退为 GitHub 自动生成的 commit 列表。

## 许可证

MIT License，详见 [LICENSE](LICENSE)。
