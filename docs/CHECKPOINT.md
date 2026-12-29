# AetherUI-Flutter 进度检查点

## Aether Studio 0.2.1+5 · 排版与协作整合

- 基于 9174665 及 AetherStudio-overnight-10.patch。原补丁共 20 个文件，已在临时索引校验并合入工作区。初次合并后 Studio 61 项测试通过。
- 保留 24 个组件、6 个组合块、拖动测距、基准对齐、指定间距与网格。在此基础上整合持续流式布局、图层和页面拖排、跨文档剪贴板、按页视口、批量 PNG 导出、外部文件变更保护及中文命令面板。
- 修正固定间距组合缩放和等宽时的尺寸漂移，长按方向键合并为一次撤销。MCP 的 apply_edits 可提交 flow 指令，仍受完整选区、版本、图层保护和人工审阅约束。变更清单展示前后数值。
- Flutter 离屏实测截图使用模拟数据：[流式布局](studio-flow-editor.png)、[间距](studio-measurement.png)、[审阅](studio-changes.png)、[命令搜索](studio-commands.png)。示例文件见 apps/studio/examples。
- 验证通过：工作区静态分析，Studio 66 项，导出 Dart 独立测试 2 项，aether_ui 1463 项、aether_window 16 项、Gallery 42 项。Studio Windows x64 Release、Gallery Windows Debug 构建通过。未接管真实桌面，系统剪贴板和文件选择器采用测试替身。未在实机验证触控板或多显示器。单层自动布局不支持嵌套或换行。


## Aether Studio 0.1.2+3 · 删除与剪切修复

- 已复现单选删除时的 Concurrent modification during iteration。无显式 ids 时，操作目标与选区原先共用同一集合。现先复制目标 ID，再更新图层和选区。
- 新增单选删除、局部删除、多选清空、AI 成组删除和快捷键剪贴回归覆盖，含撤销、重做与原稿保护。Studio 24 项测试、静态分析及 Windows x64 Release 通过。
- [删除后画布](studio-after-delete.png) 为 Flutter 离屏测试截图，工作站数据为模拟值。构建基于 b3ebffb 加未提交修复，未接管真实窗口。


## Aether Studio 0.1.1+2 · 存储与协作修复

- 现场错误为创建 Local/AetherStudio 失败，系统错误 5。目录最初不存在，当前账户已能创建、写入和清理文件。原出错进程的权限原因未复现。
- 通过 storage.dart 选取实际可写目录。桥接写入时可再次回退。Node MCP / CLI 和 Studio 使用相同的候选目录。协作弹窗显示生效路径。
- 20 项 Studio 测试通过，覆盖目录冲突、失败重试、旧草稿优先、默认和备用目录下的 MCP/CLI 实际通信。当前 Codex 已另用 get_selection 读到运行在真实用户数据目录的临时测试实例。静态分析和 Windows x64 Release 构建通过。
- [协作弹窗](studio-collaboration.png) 为 Flutter 离屏测试截图，显示测试目录和模拟工作站。未操作用户窗口。无 Git 提交号。


## Aether Studio 0.1.0+1 · 首版（2026-12-26）

- apps/studio 为独立 Windows 应用。packages/aether_designer 提供 15 种组件、设计文档、批量指令、历史、预览和导出运行时。tools/aether_mcp 实现 stdio MCP 和本机 CLI。原 Gallery 与 WOD Client 业务逻辑未作改动。
- 当前使用自由布局、锚点和单层组合。MCP 仅在应用内手动开启协作时可访问文档，使用会话密钥、revision、图层保护、限定选区和默认审阅。AI 提案不写入原稿，接受后可撤销。
- 校验通过：Windows x64 Release、工作区静态分析、Studio 17 项、生成 Dart 页面独立导航 1 项、Gallery 42 项、aether_window 15 项和 aether_ui 1431 项。MCP SDK 客户端 / CLI 通过测试进程访问真实 StudioBridge，使用隔离的临时目录，验证 PNG、批处理、权限、冲突、提案和撤销。
- 实际 Flutter 离屏界面使用模拟工作站数据：[设计](studio-editor.png)、[审阅](studio-review.png)、[预览](studio-play.png)。未直接启动真实窗口操作，原生另存为、显示器 DPI 和真机全屏切换待验证。当前为非 Git 目录，无提交号。
- 后续优先验证交互手感，按实际设计需要扩展自动容器、绑定和专用组件。详情见 [使用说明](../apps/studio/README.md)。


## `AetherTabBar` / `AetherTabButton` 紧凑浮岛增强（2026-12-24）

- **紧凑尺寸 `size`**（[destinations.dart](../packages/aether_ui/lib/src/navigation/destinations.dart)、[strip.dart](../packages/aether_ui/lib/src/navigation/strip.dart)）：`AetherTabBar` 新增 `size = AetherControlSize.standard`（`AetherTabButton` 亦支持可选 `size`）。`AetherControlSize.small` 在标准密度下总高度 `32 dp`（compact `28 dp` / touch `40 dp`），自动切换 `labelMedium` 字号、15 dp 图标、紧凑滑块圆角（8 dp）与 4 dp 抓取膨胀，直接嵌入 `36 dp` `AetherFloatingBar` 浮岛无裁切且不撑高容器。
- **双击回调 `onDoubleTap`**（[destinations.dart](../packages/aether_ui/lib/src/navigation/destinations.dart)、[strip.dart](../packages/aether_ui/lib/src/navigation/strip.dart)）：`AetherTabButton` 新增 `onDoubleTap`，`_Strip` 使用 `GestureBinding.instance.samplingClock` 在 `onTapUp` 中判定连续双击，单击切换保持 0 ms 零延迟且不与横向拖拽滑块或关闭按钮冲突。
- **最大标签宽度限制 `maxWidth` / `maxTabWidth`**（[destinations.dart](../packages/aether_ui/lib/src/navigation/destinations.dart)）：`AetherTabButton.maxWidth` 与 `AetherTabBar.maxTabWidth` 钳制标签宽度并保留水平内边距，超长标题自动省略（`TextOverflow.ellipsis`）。
- **验证**：`dart format --output=none --set-exit-if-changed .`（114 文件 0 变更），`flutter analyze`（0 issues）；Flutter 单测 `aether_window` 14、`aether_ui` 1,400（[navigation_test.dart](../packages/aether_ui/test/navigation_test.dart) 新增覆盖回归）、`gallery` 42，合计 **1,456** 项全部通过。Windows Release 构建退出码 0。

## 命令式弹窗与表单组件 6 项能力补齐（2026-12-24）

- **命令式弹窗 API**（[surfaces.dart](../packages/aether_ui/lib/src/overlays/surfaces.dart)）：抽取 `_buildDialogSurface` 与 `AetherDialog` 共用外观，新增 `showAetherDialog<T>` 与 `showAetherConfirmDialog`（支持异步 `onConfirm` 加载态与 `destructive` 防误触遮罩），采用 `AetherMotionTokens.dialogEnter` 弹簧过渡、自动透传 `AetherTheme` / `AetherSurfaceLab` 并内置 `AetherOverlayHost`。
- **输入框焦点、等宽与表单装饰**（[text_field.dart](../packages/aether_ui/lib/src/controls/text_field.dart)、[forms.dart](../packages/aether_ui/lib/src/controls/forms.dart)）：`AetherTextField` 与 `AetherTextArea` 补齐 `autofocus`、`monospace`、`style`、`label`、`helperText`、`errorText`（传 `errorText` 自动激活危险描边与焦点光环，未传时保持零额外包装节点）。
- **进度条语义色与高度定制**（[progress.dart](../packages/aether_ui/lib/src/controls/progress.dart)）：`AetherProgressBar` 新增 `tone`、`color`、`trackColor` 与 `height`（默认 4 dp 继续走 SkSL 着色器，自定义高度自动同步线条、圆帽与终止点半径）。
- **可空日期选择器与命令式日期弹窗**（[date_time.dart](../packages/aether_ui/lib/src/pickers/date_time.dart)）：`AetherDateTimePicker` 支持 `DateTime? value`、`placeholder`、`initialDate`、`clearable` / `onClear` / `clearLabel`、`size`，并新增 `showAetherDatePicker`。
- **`AetherTheme.maybeOf`**（[theme.dart](../packages/aether_ui/lib/src/theme/theme.dart)）：新增 `AetherTheme.maybeOf(context)` 与 `maybeInputOf(context)`。
- **验证**：`dart format --output=none --set-exit-if-changed .`（114 文件 0 变更），`flutter analyze`（0 issues）；Flutter 单测 `aether_window` 14、`aether_ui` 1,399（新增 6 项回归覆盖全部 6 项能力）、`gallery` 42，合计 **1,455** 项全部通过。Windows Release 构建退出码 0。

## `AetherTooltip` 与 `AetherOverlay` 桌面端 6 项优化（2026-12-24）

- **实测尺寸定位与四向弹出**（[popup.dart](../packages/aether_ui/lib/src/overlays/popup.dart)、[surfaces.dart](../packages/aether_ui/lib/src/overlays/surfaces.dart)）：新增 `_TooltipPositionDelegate`（`CustomSingleChildLayout`）与 `AetherTooltipPlacement`（`top` / `bottom` / `start` / `end`，自动兼容 `preferAbove` 与 RTL），按 Tooltip 真实排版宽高做锚点居中、边缘钳制与上下/左右翻转，消除靠边短文案错位及单行提示提前翻到底部问题。
- **消除鼠标点击后的焦点滞留**（[surfaces.dart](../packages/aether_ui/lib/src/overlays/surfaces.dart)）：`_TooltipState` 订阅 `AetherTheme.inputOf(context).keyboardHighlight` 并追踪 `Listener.onPointerDown`，仅在键盘导航焦点下触发焦点弹出；鼠标点击立即关闭且不因残留焦点（甚至后续按下其他快捷键）重新弹出。
- **悬停 Tooltip 不再吞掉应用级 `Esc`**（[overlays.dart](../packages/aether_ui/lib/src/overlays/overlays.dart)）：`_Host.escape` 优先处理非 `passive` 浮层并返回 `handled`；若仅剩被动 Tooltip，则关闭之并返回 `KeyEventResult.ignored`，放行应用级 `Esc`。
- **多行摘要与富文本/自定义内容**（[surfaces.dart](../packages/aether_ui/lib/src/overlays/surfaces.dart)）：`AetherTooltip` 放开 `maxWidth`（默认 `280`）、`maxLines`（默认 `2`，`null` 不截断）、`richMessage` 与 `content`。
- **无 `AetherOverlayHost` 路由安全降级**（[overlays.dart](../packages/aether_ui/lib/src/overlays/overlays.dart)）：`_Anchor.host` 改为可空查找，原生 `showDialog` / `showModalBottomSheet` 路由内使用 `AetherTooltip` 或带 `tooltip:` 的按钮不再触发空断言崩溃。
- **验证**：`dart format --output=none --set-exit-if-changed .`（114 文件 0 变更），`flutter analyze`（0 issues）；Flutter 单测 `aether_window` 14、`aether_ui` 1,393（含 [overlays_test.dart](../packages/aether_ui/test/overlays_test.dart) 新增 5 项回归）、`gallery` 42，合计 **1,449** 项全部通过。Windows Release 构建退出码 0。

## `/ponytail-audit` 全量 12 项审计修复（2026-12-24）

- **Must fix 1–6（稳定性与防崩）**：
  1. [workspace.dart](../packages/aether_ui/lib/src/navigation/workspace.dart)：`AetherSidePanelController` 支持初始值并延迟 `initState`/`didUpdateWidget` 阶段通知，消除 `AetherWorkspaceSplit` 初始展开或改宽时的 build 期 `setState` 异常。
  2. [overlays.dart](../packages/aether_ui/lib/src/overlays/overlays.dart)、[menu.dart](../packages/aether_ui/lib/src/overlays/menu.dart)、[surfaces.dart](../packages/aether_ui/lib/src/overlays/surfaces.dart)、[sheets.dart](../packages/aether_ui/lib/src/mobile/sheets.dart)：为 `AetherOverlayAnchor` 新增 `childBuilder(context, controller)`，让 `AetherMenu`、`AetherPopover`、`AetherDialog`、`AetherBottomSheet`、`AetherActionSheet` 复用锚点内部控制器并将 `AetherPopconfirm` 改为持有稳定控制器的 `StatefulWidget`，避免父组件重建解绑旧控制器。
  3. [table.dart](../packages/aether_ui/lib/src/data/table.dart)、[tree.dart](../packages/aether_ui/lib/src/data/tree.dart)：表格与树监听数据源删行/删节点并清理失效选中 ID，同步回调 `onSelectionChanged`。
  4. [hover_indicator.dart](../packages/aether_ui/lib/src/interaction/hover_indicator.dart)：`AetherHoverIndicatorLayer.build` 改用 `_syncFromTheme` 延后通知，避免外部监听者触发 build 期重建异常。
  5. [surface_lab.dart](../packages/aether_ui/lib/surface_lab.dart)：`AetherPageLight.at` 增加 `anchor.mounted` 与 `RenderBox.attached/hasSize` 保护。
  6. [tree.dart](../packages/aether_ui/lib/src/data/tree.dart)、[commands.dart](../packages/aether_ui/lib/src/navigation/commands.dart)、[date_time.dart](../packages/aether_ui/lib/src/pickers/date_time.dart)：补齐 `scroll.hasClients` 与定时器 `mounted` 保护并刷新最新 `scroll.position`。
- **Should fix 7–10 & Nice to have 11–12**：
  7. [hit_geometry.h](../packages/aether_window/windows/hit_geometry.h)、[aether_window_plugin_c_api.cpp](../packages/aether_window/windows/aether_window_plugin_c_api.cpp)、[hit_geometry_test.cpp](../packages/aether_window/windows/test/hit_geometry_test.cpp)：`setBackdrop` 非 `none` 时扩展全客户区 DWM 边界 `{-1,-1,-1,-1}`、`none` 恢复 `{0,0,1,0}`；抽出纯 C++ 命中几何头文件并补充 21 项 MSVC `/W4 /WX` 原生单测。
  8. [color.dart](../packages/aether_ui/lib/src/pickers/color.dart)：缓存静态 Hue 渐变色与 HCT 平面整数色相扫描线（16 项 LRU），降低拖拽重绘开销。
  9. [runtime_shader.dart](../packages/aether_ui/lib/src/rendering/runtime_shader.dart)：按 `'$prefix$asset'` 缓存着色器并在加载失败时驱逐失败 `Future`。
  10. [popup.dart](../packages/aether_ui/lib/src/overlays/popup.dart)：`AetherMorphingPopup` 统一迁至树结构恒定的 `AetherSurfaceBox`。
  11. [window.dart](../packages/aether_ui/lib/src/window/window.dart)：`_CaptionState` 复用 `AetherMotionTokens.titleBarPress`。
  12. [elevation.dart](../packages/aether_ui/lib/src/tokens/elevation.dart)：`AetherElevationTokens.shadows` 增加层级 `clamp(0, 4)` 越界保护。
- **验证**：`dart format --output=none --set-exit-if-changed .`（114 文件 0 变更），`flutter analyze`（0 issues）；C++ `hit_geometry_test` 21 项全通过；Flutter 单测 `aether_window` 14、`aether_ui` 1,388、`gallery` 42，合计 **1,444** 项全部通过。Windows Release 构建退出码 0（`aether_window_plugin.dll` 与 `data/app.so` 已更新）。未在真实 Windows 11 桌面窗口中交互实测 Mica/Acrylic 外观。

## 顶部窗口控制与多路由热区修复（2026-12-24）

- **Win32 最大化按钮悬停/点击修复**（[aether_window_plugin_c_api.cpp](../packages/aether_window/windows/aether_window_plugin_c_api.cpp)、[aether_window.dart](../packages/aether_window/lib/aether_window.dart)、[window.dart](../packages/aether_ui/lib/src/window/window.dart)）：在 `Chrome::Proc` 拦截 `WM_NCLBUTTONDOWN`、`WM_NCLBUTTONDBLCLK`、`WM_NCLBUTTONUP`（`HTMAXBUTTON`）并由插件派发 `SC_RESTORE`/`SC_MAXIMIZE`，同时通过 `WM_NCMOUSEMOVE` + `TrackMouseEvent(TME_NONCLIENT | TME_LEAVE)` 保留 Win11 Snap Layout 并向 Flutter 同步 `maximizeHovered` / `maximizePressed`，驱动 `AetherTitleBar` 最大化按钮悬停高亮与弹簧按压缩放。
- **窗口附着尺寸同步与 DWM 阴影恢复**（[aether_window_plugin_c_api.cpp](../packages/aether_window/windows/aether_window_plugin_c_api.cpp)）：`Attach()` / `Detach()` 增补 `DwmExtendFrameIntoClientArea`（`{0,0,1,0}` / `{0,0,0,0}`）与 `MoveWindow(view_, ...)` 客户区尺寸同步，消除首次附着后子视图未铺满和边框/阴影闪烁问题。
- **顶部与关闭按钮边缘热区收窄**（[aether_window_plugin_c_api.cpp](../packages/aether_window/windows/aether_window_plugin_c_api.cpp)、[aether_window.dart](../packages/aether_window/lib/aether_window.dart)）：C++ `Regions::Hit` 与 Dart `AetherWindowHitGeometry.hitTest` 同步将顶部与标题栏高度内的右侧缩放边距收窄为 `max(4, round(4 * dpi))`，降低误触缩放概率。
- **标题栏细节与多路由热区仲裁**（[window.dart](../packages/aether_ui/lib/src/window/window.dart)、[main.dart](../apps/gallery/lib/main.dart)）：`AetherTitleBar` 新增 `leadingInteractive`（默认 `true` 兼容旧调用，Gallery 传入 `false` 支持在应用标题文字上拖动）、`active` 失焦淡化、`maximizeHovered`/`maximizePressed` 透传以及 `WidgetsBindingObserver.didChangeMetrics` DPI 重报；`AetherWindowHitScopeState` 增加活动栈仲裁避免双路由推入时旧路由 post-frame 回调覆盖新路由热区；Gallery 去重 `window.setDarkMode` 调用。
- **验证**：`dart format --output=none --set-exit-if-changed .`（114 文件 0 变更），`flutter analyze`（0 issues）；`aether_window` 14、`aether_ui` 1,382、`gallery` 42，合计 **1,438** 项全部通过。Windows Release 构建退出码 0（`aether_window_plugin.dll` 95,232 字节已更新）。未在真实 Windows 11 桌面窗口中交互实测 Snap Layout 与外观手感。

## ExMind 第二轮实战反馈修复与增强（2026-12-23）

- **P0-1 光影动态切换零重建**（[surface_lab.dart](../packages/aether_ui/lib/surface_lab.dart)）：新增树结构恒定的 `AetherSurfaceBox` 与 `AetherSurfaceLab.enabled`；全部 20+ 处接入组件（含 `AetherFloatingBar`、`AetherSidePanel`、`AetherDrawer`、`AetherExpandingMenu` 等）统一迁移，运行时开关光影不再更换 Element 类型或销毁子树状态，杜绝 `AetherOverlayController` 断言崩溃。
- **P0-2 缩放热区修复与声明式沉浸窗口热区**（[window.dart](../packages/aether_ui/lib/src/window/window.dart)）：`AetherTitleBar` 热区计算改用 `MatrixUtils.transformRect` 与 `View.of(context).devicePixelRatio`；新增 `AetherWindowHitScope`、`AetherWindowDragArea`、`AetherWindowInteractive`（含 `.maximizeButton`），支持动画位移自动上报、全局缩放换算及 `Navigator.push` / `pop` 自动清空与恢复。
- **P1-3 零重排工作区与可调宽侧栏**（[workspace.dart](../packages/aether_ui/lib/src/navigation/workspace.dart)）：新增 `AetherSidePanelController` 与 GPU 合成平移容器 `AetherWorkspaceSplit`（支持 `canvasShiftFactor`，面板动画全程画布零 relayout）；`AetherSidePanel` 补齐 `resizable` / `minWidth` / `maxWidth` / `onWidthChanged`（边缘拖拽调宽 + 双击复位）与 `minContentHeight` 极矮高度保护。
- **P1-4 工具栏扁平同心圆角激活按钮**（[buttons.dart](../packages/aether_ui/lib/src/controls/buttons.dart)、[bars.dart](../packages/aether_ui/lib/src/navigation/bars.dart)）：新增 `AetherToolbarButtonScope`（`AetherFloatingBar` 自动开启）；`AetherIconButton` 在扁平工具栏模式下禁用自身阴影/浮雕/磁吸，选中态采用 8 dp 同心圆角、柔和 `primary` 半透明底与实心主色图标，并补齐 `flat`、`tooltip`、`shortcut` 快捷参数。
- **P2-5 桌面细节**（[surfaces.dart](../packages/aether_ui/lib/src/overlays/surfaces.dart)、[slider.dart](../packages/aether_ui/lib/src/controls/slider.dart)）：`AetherTooltip` 的 `shortcut` 徽标升级为圆角等宽键帽；`AetherSlider` 新增 `showValueLabel` / `valueLabelWidth` / `tapValueToReset`（右侧等宽数值读数 + 点击/双击恢复 `defaultValue`，拖动按轨道独立宽度计算）。
- **验证**：`dart format --output=none --set-exit-if-changed .`（114 文件 0 变更），`flutter analyze`（0 issues）；`aether_window` 14、`aether_ui` 1,380（初次 1,379 + 1 项新测试修复后重跑通过）、`gallery` 42，合计 **1,436** 项全部通过。Windows Release 构建退出码 0。未在真实桌面窗口中交互实测。

## 全组件 `AetherSurfaceLab` 统一接入（2026-12-23）

- 在 [surface_lab.dart](../packages/aether_ui/lib/surface_lab.dart) 新增共用画笔 `AetherSurfaceFinishPainter`，移除 `popup.dart` 与 `bars.dart` 中重复的局部画笔，统一处理凸面投影+亮边、凹面内阴影、可选细描边与 `AetherPageLight.scroll` 重绘。
- 补齐全部剩余交互/表面/浮层/导航/移动端/桌面组件的 `AetherSurfaceLab` 支持（无祖先 `AetherSurfaceLab` 时保持原有绘制完全不变）：`AetherCard`、`AetherSlider`、`AetherRangeSlider`、`AetherCheckBox`、`AetherRadioButton`、`AetherToggleGroup`、`AetherSplitButton`、`AetherFab` / `AetherExtendedFab` / `AetherFabMenu`、`AetherInlineAlert`、`AetherToastBanner`、`AetherTag`、`AetherBadge`、`AetherKbd`、`AetherExpandingMenu`（触发器与展开面）、`AetherComboBox`（触发器）、`AetherColorWell`（触发器）、`AetherDialog`、`AetherTooltip`、`AetherNavigationBar(floating)`、`_Strip` 激活胶囊（`Rail` / `Bar` / `TabBar`）、`AetherDrawer`、`AetherBottomSheet` / `AetherActionSheet`、`AetherKeySequenceInput`、`AetherDropZone`。
- 新增集成测试 [surface_lab_test.dart](../packages/aether_ui/test/surface_lab_test.dart)。`dart format --output=none --set-exit-if-changed .`（114 文件 0 变更），`flutter analyze`（0 issues）；`aether_window` 14、`aether_ui` 1,374（初次 1,372 + 2 项修复后重跑通过）、`gallery` 42（含 `material_lab_test.dart` 全部像素回归），合计 **1,430** 项全部通过。Windows Release 构建退出码 0。未在真实桌面窗口中交互实测。

## 桌面编辑器 / 工作台增强 P0+P1（2026-12-23）

- **P0-1 非模态弹簧侧栏与可折叠分栏**（[workspace.dart](../packages/aether_ui/lib/src/navigation/workspace.dart)）：新增 `AetherSidePanel`（`edge`、`floating` 停靠/悬浮双态、`maintainState`、`AetherMotionTokens.sheetSmooth` 弹簧滑入/滑出、无遮罩不阻断主画布）；`AetherSplitPane` 新增 `visible`，动画期间以固定目标宽度裁剪滑移并淡入/淡出分隔条，折叠重开后保留用户拖拽比例。
- **P0-2 悬浮胶囊 / 浮岛工具条**（[bars.dart](../packages/aether_ui/lib/src/navigation/bars.dart)）：新增 `AetherFloatingBar` 与 `AetherToolBar(floating: true, pill: ...)`，统一使用主题表面色阶、1 物理像素描边、`AetherElevationShadow`（在 `AetherSurfaceLab` 内自动切换光影绘制）和按密度对齐的默认高度（compact 34 / standard 38 / touch 48 dp）。
- **P0-3 补齐 16 枚编辑器与导图图标**（[icons.dart](../packages/aether_ui/lib/src/foundation/icons.dart)、[assets/fonts](../packages/aether_ui/assets/fonts/NOTICE)）：从 Google Fonts 同规格（`UPEM=960`、`opsz=24`、`wght=400`、`FILL=0/1`）提取 7 枚文本格式与 9 枚导图/画布图标并入两份子集 TTF，总计 **166** 枚双态图标，前 150 枚基础图标 FNV-1a 校验和保持 `0xe2ee7e88` 不变。
- **P1-4 分段控件自适应宽度**（[segmented_control.dart](../packages/aether_ui/lib/src/controls/segmented_control.dart)）：新增 `expand`（默认 `true` 兼容旧调用，`false` 按选项文字/图标自适应并在纯图标时居中）。
- **P1-5 官方光影预设**（[surface_lab.dart](../packages/aether_ui/lib/surface_lab.dart)）：新增 `AetherSurfacePreset`（`subtle` / `standard` / `expressive`）、`AetherSurfaceProfile`、`AetherSurfaceLab.profileOf` / `AetherSurfaceLab.preset`，并为 `AetherDepth` 补齐值相等比较。
- **P1-6 紧凑检视器控件与路由模板**（[color.dart](../packages/aether_ui/lib/src/pickers/color.dart)、[card.dart](../packages/aether_ui/lib/src/controls/card.dart)、[tag.dart](../packages/aether_ui/lib/src/controls/tag.dart)、[buttons.dart](../packages/aether_ui/lib/src/controls/buttons.dart)、[README.md](../README.md)）：`AetherColorWell` 支持 `showHex: false`、`size: AetherControlSize.small`（28 dp）、`swatches` 透传、`isDefault` 斜杠提示与 `onClear` 重置；`AetherCard` 支持 `compact` / `elevateOnHover` / `borderRadius` 无悬停阴影紧凑选中态；`AetherTag` 支持 `showCheckmark: false`；新增 `AetherToggleGroup` / `AetherToggleItem` 多选格式按钮组；`README.md` 补充 `MaterialApp` 与二级路由（`Navigator.push`）标准接入模板。
- **验证**：`dart format --output=none --set-exit-if-changed .`（113 文件 0 变更），`flutter analyze`（0 issues）；`aether_window` 14、`aether_ui` 1,373（含 1 项修复后重跑通过，未重跑其余已通过用例）、`gallery` 42，合计 **1,429** 项全部通过。Windows Release 构建退出码 0，已核验 `gallery.exe`、`aether_window_plugin.dll`、`data/app.so`、两份 166 字形 TTF 与 5 份着色器产物。未在真实桌面窗口中交互实测。

## Menu motion · 连体展开菜单（2026-12-23）

- 完善 [AetherExpandingMenu](../packages/aether_ui/lib/src/overlays/expanding_menu.dart) 的动效编排与交互收尾：新增专用 `AetherPopupKind.expandingMenu` 弹簧配对（展开宽领先高，避免右侧勾选图标在中间帧被裁切；收起高先收回再缩宽）、行内容宽高协同渐显、选项切换单向滚动标签、随展开进度渐显的 1 dp `outlineVariant` 轮廓描边与标题分隔线，以及基于 `AetherStateLayer` / `AetherFocusRing` 的触发器与展开态标题栏反馈。补齐 `enabled`、`onChanged`、全方向键盘开关/焦点恢复、440 dp 高度上限与 `reduceMotion` 支持。
- 新增核心包单元测试（[overlays_test.dart](../packages/aether_ui/test/overlays_test.dart) 6 项）并复验 [menu_motion_test.dart](../apps/gallery/test/menu_motion_test.dart)（1280 / 390 dp）离屏截图（[展开中间帧](menu_1280_opening.png)、[展开态](menu_1280_open.png)、[底部向上展开](menu_1280_bottom.png)、[紧凑中间帧](menu_390_opening.png)）。格式化 113 文件 0 变更，静态分析 0 问题；`aether_window` 14、`aether_ui` 1,365、`gallery` 42，合计 1,421 项全部通过。
- 独立启动版 `build/Aether-Menu-Motion/gallery.exe`（`--dart-define=MENU_STUDY=true`）与默认 Release 版 `apps/gallery/build/windows/x64/runner/Release/gallery.exe` 均已构建并核验 `gallery.exe`、`aether_window_plugin.dll`、`data/app.so` 与 5 份着色器产物。仅离屏验证，实际桌面窗口手感与 GPU 帧耗时待实机反馈。

## Depth 弹性跟随（2026-12-23）

- 新版 `build/Aether-Elastic/gallery.exe`，保留旧版。B 的选中块支持鼠标直接纵向牵引，端点外逐渐增阻，图标与文字一起移动。B 开关与联动滑杆也支持弹性位移。移动中不锁档，在吸附范围停顿 90 ms 后回正。
- 离屏测试覆盖直接上拉、横向越界、释放过冲与收敛、反向、档位、焦点和自动光源。UI 1359、Gallery 40、窗口 14，共 1413 项通过。分析与格式检查通过，Release 源码、AOT 和压缩包已核验。未实测桌面手感。[越界截图](gallery_material_elastic.png)

## Depth 档位吸附与自动光源（2026-12-23）

- 独立构建 `build/Aether-Depth-Detent/gallery.exe`，保留上一版。Depth 的 B 组分段器、开关和联动预览支持拖动吸附，进入和脱离使用不同阈值。联动预览为四等分五档。Depth 默认 Auto，以可见预览区为坐标系，固定光源仍可选。
- [离屏测试](../apps/gallery/test/material_lab_test.dart)验证按住时精确归中、反向脱离、连续划过多档、关闭吸附、方向键微调，以及投影换向和滚动重绘。aether_ui 1359、Gallery 40、窗口 14，共 1413 项通过。静态分析和格式检查无异常。已核对构建源码、AOT 与压缩包内 24 个文件。未启动真实窗口。

## 实体厚度、离地高度与拖动反馈（2026-12-23）

- 单独的 `build/Aether-Depth/gallery.exe` 直接进入 Material lab → Depth。A 保留 M3 的 1 dp 版本，B 分开绘制实体侧壁与投影。B 预设为 1.5 dp 厚度、0 dp 静止间隙和 24 dp 抬升行程。鼠标边缘吸附衰减、纵向牵引、横向档位和释放弹簧仅在实验范围启用，可用 Tactile motion 单独关闭。
- [测试](../apps/gallery/test/material_lab_test.dart)覆盖厚度/间隙解耦、基准像素稳定、鼠标折返、档位单调性、减少动效和窗口宽度。UI 1359、窗口 14、Gallery 36，共 1409 项通过。静态分析与格式检查通过，Windows Release 及压缩包已校验。只做离屏验证，实际手感和 GPU 帧耗时待实机反馈。旧版源码备份在 `.dart_tool/before-depth`。

## M3 静止投影对照（2026-12-23）

- [A/B 实验](gallery_material_ab.png)保留用户 M3 的八项参数，默认顶光。B 仅将静止偏移从 6 dp 缩至 2 dp，可单独调节。联动预览只作用于开关与分段器，[完全抓取](gallery_material_ab_raised.png)时两组均为 24 dp。常规 M0–M3 配置独立。
- 独立启动版位于 `build/Aether-M3-AB/gallery.exe`，使用 `--dart-define=LIFT_COMPARISON=true`。没有覆盖已在运行的 Gallery。AOT、发布包内容及源码校验通过。静态分析无问题，Gallery 34 项、aether_ui 1359 项通过。检查了离屏静止、半程读数、全抬升的分段器像素、复位和布局。未启动真实窗口。

## Material lab（2026-12-23）

- 入口为 [Material lab](../apps/gallery/lib/material_lab.dart)，原 Playground 和 Theme & Motion 留在 Studio。通过 [AetherSurfaceLab](../packages/aether_ui/lib/surface_lab.dart) 在同一套控件上对比四种材质，实验区外沿用原绘制。参数可复制，仅在本次运行中保留。
- [离屏测试](../apps/gallery/test/material_lab_test.dart) 覆盖 M0 光源独立性、M1 接触阴影、M2 与 M3 静态像素一致、抓取时变化、跨组同步、调参复制和复位、菜单与输入、320 至 1440 dp 布局。窗口 14、UI 1359、Gallery 33，合计 1406 通过。静态分析和格式检查通过。
- Windows x64 Release 与 build/Aether-Gallery-Windows-x64.zip 已更新，核对 AOT 与压缩包全部 25 个文件。原版备份在 .dart_tool/pre-material-study。未启动桌面窗口，真实手感和 GPU 帧耗时待实测。

## 菜单打断与按钮表面（2026-12-22）

- [Expressive 按钮](gallery_expressive.png) 默认使用纯色，`illuminated: true` 可恢复高光和辉光。形变、旋转、磁吸仍独立生效。
- 可外部关闭的非模态 Menu 和 ComboBox 在关闭开始时释放输入和焦点。此时 `isOpen` 变为 false，关闭通知同步发出，退场可反向打断。点击原触发器只收起，点击其他控件可直接操作。对话框保留模态遮罩。
- flutter analyze 通过，组件库 1359 项、Gallery 31 项通过，已复验离屏截图。原 Windows Release 路径及压缩包已更新并校验 app.so。未实测真实窗口。

## Gallery 交互工作台（2026-12-22）

- 在已有 Flutter Gallery 增加 [Playground](../apps/gallery/lib/playground.dart)，默认打开分段选择器。六个常用示例支持在线调参，原有 20 个分区保留。主题页和弹簧面板的主要控件改用组件库实现。
- [分段控件](../packages/aether_ui/lib/src/controls/segmented_control.dart) 的 dynamicLift 为可选参数，默认关闭。通过现有抬升弹簧和拖动通道过渡 1、2、3 级阴影，阴影跟随磁吸位移的 70%。高对比度与减少透明度时省略增强高光。Compare 可在同一页面对比两个版本。
- Flutter 3.50.3 / Windows x64。格式检查、静态分析通过。aether_ui 1353、aether_window 14、gallery 31，合计 1398 通过。离屏复验见 [桌面](gallery_lift_dark.png)、[浅色](gallery_lift_light.png)、[紧凑](gallery_lift_compact.png)、[拖动](gallery_lift_drag.png)。Release 构建通过，已对照 AOT 哈希，检查压缩包中的运行库、插件和五个着色器。
- 本机旧版源码与构建备份存放于 `.dart_tool/before-gallery-lift`，清理缓存前注意保留。未启动真实窗口，待实机确认连续拖动、反向和高刷屏下的手感。

## M5 交付（2026-12-15）
## Scene library 紧凑布局裁剪修复

- 页面栈用 ClipRect 限制绘制阶段的平移，抽屉与遮罩在共同的浮层边界裁剪。Gallery 卡片启用圆角裁剪，页面底色沿用 surfaceContainerLow。
- [像素回归](../packages/aether_ui/test/m4b_test.dart) 在修复前推进 16 ms 时检测到 94,900 个越界像素。修复后推进、返回、稳定及中途反向采样均为 0。在 apps/gallery 运行 `flutter test test/gallery_test.dart --dart-define=CAPTURE=true --plain-name "Scene library compact"` 可重建[双帧截图](fix_pagestack_clip.png)。
- 106 个 Dart 文件格式复检无变化，分析 0 问题。aether_window 14、aether_ui 1,353、gallery 30，合计 1,397 通过，0 失败。Windows x64 Release 构建成功，data/app.so 与构建输出哈希一致。仅离屏验证，未启动桌面窗口。

## M5 验收

Flutter 3.50.3 stable、Dart 3.14.3、Windows x64、Visual Studio 2026。已完成 Windows Release 构建和产物核验。复验命令见 [README](../README.md)。

| 检查 | 结果 |
|---|---|
| 格式化与二次检查 | 105 个 Dart 文件，复检 0 变化 |
| 工作区 flutter analyze | 0 issues |
| aether_window | 14 通过 |
| aether_ui | 1,352 通过 |
| gallery | 29 通过 |
| 合计 | 1,395 通过，0 失败 |
| Windows Release | 构建退出码 0，核实 x64 PE、AOT 和 5 个着色器 |

### 范围和证据

- [组件审计](COMPONENT_AUDIT.md) 对齐蓝图 7 个 Core、79 个 Controls 与 27 组基础设施。新增公开的线性和圆弧进度画笔。公开入口测试核对符号，Gallery 测试在两种宽度合计覆盖 86/86 个组件。
- Studio 与七类展示共 20 个分区。全局 Ctrl+K 直达分类和分区，内嵌导航示例通过按钮单独调出命令。390 dp 使用底栏，Browse 可访问全部分类。桌面与紧凑布局遍历无溢出。离屏预览包括 [桌面深色](m5_gallery_dark.png)、[桌面浅色](m5_gallery_light.png)（1440 × 900）与 [Android 紧凑](m5_gallery_compact.png)（390 × 844）。测试字体由 Windows 提供。
- [着色器测试](../packages/aether_ui/test/m5_shader_test.dart) 验证 5 个 FragmentProgram、局部和全局 Canvas 回退、恢复后的画笔选择与像素覆盖。新增线性波浪、圆弧和虚线边框，保留双层阴影和异形。DropZone 根据悬停与拖入状态绘制辉光，离屏暂停。
- [Windows 性能基线](m5-windows-baseline.json) 由独立 flutter test 运行生成。JIT 预热 1 轮，取 7 轮中位数。弹簧 500,000 步耗时 12,445.5 µs，单步 0.024891 µs。60、90、120、144、165、240 Hz 模拟时序在相同检查点对解析解的最大位置偏差为 0。色板未命中 672.38 µs，命中 0.10931 µs。10 万行表格在 400 × 260 dp 首屏构建 12 行。隔离场景的瞬时帧回调由 3 降至 0，复入后恢复。悬停层滑动与淡出期间含首次构建仅 1 次。
- 发布目录为 `apps/gallery/build/windows/x64/runner/Release/`。核对 `gallery.exe`、`aether_window_plugin.dll`、`flutter_windows.dll` 的 PE x64 标识及非空 `data/app.so`。在 `data/flutter_assets/packages/aether_ui/shaders/` 逐项核对 IPLR 标识和 SkSL 程序，与像素测试使用的 SkSL 一致。

| 发布资源 | 字节 |
|---|---:|
| gallery.exe | 91,136 |
| aether_window_plugin.dll | 93,696 |
| aether_circular_progress.frag | 7,224 |
| aether_dashed_border.frag | 23,488 |
| aether_elevation_shadow.frag | 21,616 |
| aether_expressive_shape.frag | 26,048 |
| aether_linear_progress.frag | 16,056 |

### 平台边界

Android 紧凑布局、触控、触觉通道映射与 PopScope 系统返回测试已通过。Android SDK 缺少 `cmdline-tools`，APK 构建延后。未启动真实桌面窗口，未测 Android 真机触觉、Windows 原生窗口交互或设备 GPU 帧时间。上述基线用于离屏回归。



## M0–M4 历史里程碑（全部已落盘）
- **Phase 1**：只读全量审计与 Flutter 架构迁移蓝图（86 个公开组件映射）
- **M0**：Dart Workspace、Tokens/密度/排版、HCT 9 方案色彩引擎（1,134 组色板 / 24,948 色对全部达标）、`InheritedModel` 嵌套 `ThemeScope`、闭式弹簧物理内核（60–240Hz 帧率无关，Debug 中位 25.6 ns/step）
- **M1-A**：7 个 Core Primitives（含 2 份 FragmentShader + Canvas 回退）、`AetherInputModalityController`、`AetherHaptics`、`AetherViewportActivity`、`AetherHoverIndicatorController`（原地淡出、`buildCount == 1`）
- **M1-B**：`AetherMagneticRegion` + 5 大标杆动效组件（`Button`/`ExpressiveButton`/`SegmentedControl`/`Slider`/`TextField`）+ 其余 8 个基础控件（`IconButton`/`Card`/`Badge`/`CheckBox`/`RadioButton`/`Switch`/`Tag`/`Divider`）
- **M2-A**：`AetherOverlayHost`、`AetherMorphingPopup`（非均匀 Clip Reveal）、`Popover`/`Popconfirm`/`Menu` 家族/`ComboBox`（v76 原地淡出 + 多选 Chip 预算）/`Dialog`/`Tooltip`
- **M2-B**：`Toast` 堆栈/`InlineAlert`/`ProgressBar`（波浪）/ `BusyIndicator`（异形）/ `Skeleton`（离屏休眠）/`EmptyState`/`SpinBox`/`DoubleSpinBox`（表达式+拖动微调）/`TextArea`/`FormField`/`RangeSlider`（44dp 合并气泡）/`Kbd`/`Expander`/`Accordion`/`SettingGroup`/`ListItem`/`ScrollView`/`SplitButton`/`Fab`/`ExtendedFab`/`FabMenu`
- **M3-A**：`NavigationRail`/`NavigationBar`/`TopAppBar`/`TabBar`/`TabButton`/`BreadcrumbBar`/`CommandPalette`/`Drawer`/`SplitView`/`ToolBar`/`AppShell`/`ResponsiveGrid`（桌面 1280dp & Android 390dp 双端验证）
- **M3-B**：`packages/aether_window`（Win32 C++ 原生插件 `aether_window_plugin.dll`，含圆角/八向缩放/最大化任务栏修正/Win11 Snap Layout `HTMAXBUTTON`）、`AetherTitleBar`/`AetherWindow`、`AetherKeySequenceInput`、`AetherDropZone`（共 1,346 项测试通过，待开机后补一次独立复验即可）

- **M4-A**：固定行高虚拟表格和树、排序过滤模型、按需展开的树模型、日期时间选择器、颜色选择器和色井。共用悬停层和 Popover。Gallery [离屏预览](m4a_data_pickers.png) 可在 apps/gallery 下运行 `flutter test --dart-define=CAPTURE=true --plain-name M4-A` 更新。

- **M4-B** 已交付 `BottomSheet`、`ActionSheet`、`PageStack`、`ListDetailPane`、`SwipeListItem`、`PullToRefresh`、`WheelPicker`、`Carousel`、`PageIndicator`、`PinchZoomView`。组件位于 `packages/aether_ui/lib/src/mobile/`。下拉关闭距离按 QML 从 Peek 以下计算。轮播采用分页模式，与指示器共享 PageController。
- Gallery 的 Mobile & Media 页面提供[桌面预览](m4b_mobile_media.png)和[紧凑预览](m4b_mobile_media_compact.png)。在 `apps/gallery` 下运行 `flutter test --dart-define=CAPTURE=true --plain-name M4-B` 可重新生成。

