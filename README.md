# TinyClip

一个轻量、开源、完全本地运行的 macOS 剪贴板历史工具。菜单栏常驻，不上传任何数据。

## 功能

- 自动记录复制过的文本内容，重复内容自动去重并置顶。
- 关键词搜索历史记录。
- 固定常用条目，不被历史清理移除。
- 全局快捷键 `⌘ ⇧ V` 呼出/收起历史面板；也可点击菜单栏图标。
- 点击条目即可复制回系统剪贴板。
- 未固定历史最多保留 200 条，可在源码中调整 `maxHistory`。

## 下载安装

在 [Releases](../../releases) 页面下载最新的 `TinyClip-vX.Y.Z.dmg`，双击打开磁盘映像后，将 `TinyClip.app` 拖入「应用程序」文件夹即可。发布包为 Universal 二进制，同时支持 Intel 与 Apple Silicon。

由于项目未进行 Apple Developer ID 签名与公证，macOS Gatekeeper 首次打开会提示「无法打开，因为来自身份不明的开发者」。两种处理方式：

- 在 Finder 中 **按住 Control 点击（或右键）`.dmg` 或 `TinyClip.app` → 打开**，在弹出的对话框中点「打开」；
- 或前往「系统偏好设置 → 安全性与隐私 → 通用」，在拦截提示旁点「仍要打开」。

以上操作只需一次，之后可正常双击启动。若你自行编译源码，请确认来源可信。

## 系统要求

- macOS 12.0 或更高版本
- Apple Silicon 或 Intel 处理器
- Swift 5.7+（仅构建时需要；运行不需要额外依赖）

## 构建

```bash
./build.sh
```

构建产物为当前目录下的 `TinyClip.app`，可直接拖入「应用程序」文件夹。

也可以直接用 SwiftPM 编译：

```bash
swift build -c release
```

## 使用

1. 首次运行后，菜单栏出现剪贴板图标。
2. 按 `⌘ ⇧ V` 或点击图标打开历史面板。
3. 在搜索框输入关键词过滤；点击条目复制；点击图钉固定/取消固定；点击垃圾桶删除。
4. 「清空未固定」只删除未固定条目，固定项会保留。
5. 点击「退出」结束运行。

## 数据存储

历史记录保存在：

```
~/Library/Application Support/TinyClip/history.json
```

格式为纯 JSON，可自行备份、查看或删除。TinyClip 不联网，不收集任何使用数据。

## 隐私说明

剪贴板工具能看到你复制过的文本。建议不要复制密码等敏感内容；如需记录，请自行评估风险。当前版本仅记录纯文本，不记录图片与文件。

## 发布新版本

每次发版按以下步骤操作，Release 会自动附带 Universal `.dmg` 与该版本的结构化中文更新说明：

1. 在 `Info.plist` 中更新 `CFBundleShortVersionString`（如 `1.0.4`）与 `CFBundleVersion`（递增 Build 号）。
2. 新建 `release-notes/v1.0.4.md`，按「修复 / 新增与优化 / 安装方式 / 已知限制」写明本次变更。
3. 提交并打标签推送：

```bash
git add -A
git commit -m "Release v1.0.4"
git tag v1.0.4
git push origin main
git push origin v1.0.4
```

若缺少 `release-notes/<版本号>.md`，工作流会回退为 GitHub 自动生成的 commit 列表。

## 许可证

MIT License，详见 [LICENSE](LICENSE)。
