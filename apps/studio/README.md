# Aether Studio · Windows 第一版

运行解压目录中的 `aether_studio.exe`。请保留同目录的 DLL 和 data 文件夹。手动编辑不需要 Codex、网络或 Node.js。首次进入会显示两页可编辑的工作站示例，示例中的数值均为模拟数据。

## 第一次试用

1. 从左边拖入一个按钮，双击它修改文本。单击选中后，可以拖动八个控制点，在右侧改坐标、尺寸和外观。数值输入按 Enter 或失焦提交。
2. 在右侧「点击跳转」选择另一页。按 F5 进入预览，试点按钮，按 Esc 返回。预览时开关、滑块等临时变化不会写回设计。
3. 点击顶部左上角菜单，选择「新建设计」。点画布空白处，在右侧选 1920×1080 或输入尺寸。底部加号新增页面，页签箭头可复制、移动、重命名和删除。
4. 按 Ctrl+S 保存为 .aether，Ctrl+Shift+S 另存。Ctrl+O 可打开 .aether 或导出的 JSON。通过「打开示例」可回到初始设计。

## 常用操作

| 操作 | 方法 |
| --- | --- |
| 多选 | 从空白处框选，或 Shift 点击。左侧切换到图层可单独选择组内元素 |
| 复制和微调 | Ctrl 拖动或 Ctrl+D，方向键移动 1 dp，Shift 加速到 10 dp |
| 对齐与分布 | 选一个对象相对页面对齐，选多个相对选区对齐，三个以上独立对象可等距分布 |
| 组合与层级 | Ctrl+G / Ctrl+Shift+G，右键置顶或置底，图层栏可上移下移 |
| 格式刷 | 选中源后点格式刷，选中目标，再点一次。Esc 可取消 |
| 视口 | 滚轮缩放，空格拖动或按住中键平移，Ctrl+0 适应画布，Alt 暂停吸附 |
| 历史 | Ctrl+Z / Ctrl+Y，顶部历史按钮可恢复最近 60 步和保留本地快照 |
| 锚点 | 在右侧设置水平、垂直的起点、居中、末端、拉伸。调整页面尺寸或开启「预览按锚点适配窗口」可检查效果 |

首批支持文本、图标、图片、矩形、卡片、分割线、按钮、开关、复选框、输入框、滑块、分段选择、标签、徽章和进度条。图片通过工具栏插入或双击图片占位框选择，嵌入文档。每张图片上限 6 MB、1600 万像素，累计约 18 MB。分段标签用 | 隔开，序号从 0 开始。颜色为 #RRGGBB。

## 与 Codex 协作

1. 选择要改的组件并右键「交给 Codex · 仅选区」，或从顶部进入「AI 协作」。
2. 点「启用本机协作」。建议保留「应用前由我审阅」。如需创建组件或复制页面，关闭「只允许修改当前选区」。点击「复制 Codex 提示」或完成并关闭对话框。
3. 在 Codex 里提出要求。例如「请用 aether_studio 把选中三条进度条左对齐、垂直等距，保留颜色和数值」。如果当前会话尚未加载服务，可以新开会话或使用下面的 CLI。
4. 在画布顶部检查变更清单，切换原稿和修改后，再接受或放弃。接受整批后一次 Ctrl+Z 即可撤销。直接模式跳过预审，重新开启协作会恢复审阅模式。

仅选区模式、禁止 AI 修改都是写入保护。协作开启后，能够访问本用户会话描述文件的本地进程可读取页面、画布和导出内容。AI 读取预览或文档时相应信息可进入模型上下文。不要在不希望共享的设计上开启协作。结束后关闭协作或退出应用。不会自动发送聊天消息。

### 存储目录和连接排查

从 0.1.1 起，Studio 会实际测试创建文件、写入、改名和删除。默认目录为 %LOCALAPPDATA%/AetherStudio。不可用时会尝试 %APPDATA%/AetherStudio，最后尝试当前用户的临时目录下的 AetherStudio。若多个位置存在恢复草稿，优先尝试最新草稿所在的目录。启用协作时如无法写入会话文件，Studio 会继续尝试其他候选位置。更新后的 MCP 和 CLI 会在这些目录中查找会话。

「AI 协作」弹窗显示数据目录。协作目录不同时单独显示。使用临时目录时，请尽早另存正式设计，因为系统可能清理临时文件。若所有目录都不可写，请先手动保存，再从文件资源管理器启动应用。无需更改系统目录权限。已在运行的旧 MCP 进程可能需要重新加载，才能发现备用目录。

每次提交新设计会刷新草稿，AI 提交前另存原稿。快照列表显示最近十个，旧文件保留在磁盘。恢复草稿需另存为正式文件。若同时打开多个窗口，第二个实例会使用独立的 snapshots 草稿。正式文件仍应避免在两个窗口同时覆盖保存。

## 导出与范围

菜单可以导出当前画布 PNG、整份 JSON 或 Flutter Dart 页面。Dart 导出包含可读的布局数据和 StudioPage 控件，默认从当前页开始。目标 Flutter 应用需要依赖本工作区 packages/aether_designer 和同一套 AetherUI，使用 MaterialApp 作为外层。StudioPage 支持 onAction 接收组件 ID，以及 responsive 参数选择是否按锚点重排。实际业务、遥测、三维组件和实时绑定需要另接。设计文件是编辑源，第一版不支持把任意 Dart 源码或 Figma 文件反向导入。

首版采用自由画布和单层组合。自动布局容器、嵌套组合和组件插件市场不在此版中。布局检查用于提醒越界、部分重叠与文字高度，不替代实际试用。图片文件与编辑器剪贴板均不会自动上传。

## 从源码运行

在 AetherUI-Flutter 根目录执行。此机已安装本地 MCP 依赖并注册 Codex 服务。迁移机器或移动仓库后需要更新注册路径。构建测试时采用 Flutter 3.50.3、Dart 3.14.3、Node 24。

~~~powershell
flutter pub get
npm ci --prefix tools/aether_mcp --ignore-scripts
codex mcp add aether_studio -- (Get-Command node.exe).Source (Resolve-Path tools/aether_mcp/studio.mjs).Path
node tools/aether_mcp/studio.mjs cli get_selection
Set-Location apps/studio
flutter run -d windows
~~~

CLI 最后一个参数可为 JSON 字符串，也可用 - 从 UTF-8 标准输入读取。先调 get_document 或 get_selection 获取 revision，写入时带 revision、label 和 edits。完整操作见 tools/aether_mcp/studio.mjs。取消注册可运行 codex mcp remove aether_studio。

在 apps/studio 下离屏验证时执行以下命令。桥接测试使用隔离临时会话，不接管用户窗口。CAPTURE 使用本机 Windows 字体。

~~~powershell
flutter test --dart-define=CAPTURE=true
Copy-Item tool/test_export.dart.in build/test_export_test.dart
flutter test build/test_export_test.dart
flutter build windows --release
~~~
