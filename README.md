# AetherUI Flutter

独立的 Dart 工作区。M5 以 Flutter 3.50.3 stable（493b58a7f9）、Dart 3.14.3 和 Windows x64 验证。使用 SDK 模板的 `material_ui` 公共入口，`material_color_utilities` 约束为 `^0.13.0`（在 Flutter 3.50.3 下由 SDK 锁定解析为 `0.13.0`，兼容 `0.13.x`）。依赖版本由根目录 `pubspec.lock` 统一管理。

![Material lab 桌面预览](docs/gallery_material_desktop.png)

## Aether Studio · 可视化设计器

Windows 独立应用位于 [apps/studio](apps/studio/README.md)，与 Gallery 分开启动。支持直接拖放组件、多页编辑、设计文件恢复、PNG / JSON / Flutter 页面导出，以及需手动开启的本机 Codex 协作。[可编辑示例](apps/studio/examples/Workstation.aether) · [画布截图](docs/studio-editor.png) · [AI 审阅截图](docs/studio-review.png)

## Material lab

Gallery 直接进入材质实验页。宽屏默认四组同屏，窄屏默认 M3，顶部可选 All 或单组。四组共享开关、分段、输入内容和收藏状态。点星形按钮切换收藏，点 New 更改项目名，点省略号打开操作菜单。顶栏可以前往 Playground 和 Theme & Motion。

| 组别 | 材质差异 |
| --- | --- |
| M0 Flat | 纯色基准，保留原有按压与拖动反馈 |
| M1 Shadow | 接触阴影，受光源与阴影参数影响 |
| M2 Relief | 在 M1 上增加凸起边缘，轨道与输入框加入内阴影 |
| M3 Dynamic | 静止时与 M2 相同。按住 New 或拖动分段选中块，观察阴影的收紧、拉开与视差 |

Lighting 面板支持左上、正上、右上和 Auto。Auto 以可见预览区上方中央为光源，根据各控件和移动部件相对预览区的位置计算投影、亮边和内阴影。滚动和调整窗口大小会更新光照，平移整个窗口不影响相对位置。双击滑杆恢复该项，面板回转箭头恢复全部光照参数。Copy settings 复制当前配置，较矮的窗口使用面板顶部的复制图标。材质参数在同一次运行中跨页保留，重启后恢复默认值。独立的 `package:aether_ui/surface_lab.dart` 实验作用域只包裹示例控件。

[浅色](docs/gallery_material_light.png) · [深色](docs/gallery_material_dark.png) · [紧凑布局](docs/gallery_material_compact.png) · [拖动中](docs/gallery_material_drag.png)

### M3 的 A/B 对照

在 Material lab 选择 **A/B**。单独启动浅色对照版时，在 `apps/gallery` 下使用 `flutter build windows --release --dart-define=LIFT_COMPARISON=true`。常规启动仍使用原来的材质参数。

两组共用 M3 的光源、亮边、凹陷、模糊和视差。A 的静止投影默认偏移 6 dp，B 默认 2 dp。用 **B · Rest distance** 单独调整 B。**Lift preview** 同步预览两组开关和分段器的抬升，默认参数下都在完全抬起时到达 24 dp。点 **Rest** 恢复自由拖动。右侧重置按钮会恢复对照预设，不会清除 M0–M3 的单独配置。

[静止对照](docs/gallery_material_ab.png) · [完全抬起](docs/gallery_material_ab_raised.png)

### Depth · 厚度与离地高度

在 Material lab 选择 **Depth**。要直接启动浅色 Depth 对照版，在 `apps/gallery` 下执行 `flutter build windows --release --dart-define=DEPTH_STUDY=true`。原有 M0–M3 和 A/B 的参数分开保存。

- 左侧 A 固定为 M3 的 1 dp 静止投影，完全抬起时为 24 dp。右侧 B 用实色侧壁表示厚度，阴影表示侧壁下缘和承载面之间的距离。两组可以一起换光源方向。
- Thickness 调节实体厚度，Rest height 调节静止间隙，Lift travel 调节从静止到完全抓取的额外行程。B 的侧视图展示联动预览进度。选 Rest 后可以自由拖动。双击单根滑杆恢复默认值，复制按钮导出配置。
- Depth 默认使用 Auto。切换到 Top 可在相同方向下比较两组。Tactile motion 切换 B 的鼠标反馈及联动预览吸附。Pointer pull 控制按面内跟随与分段块纵向牵引，Rebound 调整松手回弹。
- Detent strength 控制 B 的分段器和开关、联动预览滑杆的吸附范围。持续拖动时保留位移，靠近档位停约 90 ms 后自动归中。0% 关闭吸附。联动预览有 0%、25%、50%、75%、100% 五档，键盘方向键仍可按 1% 调节。参数面板的滑杆继续保留精细步进。
- 按住 B 的选中块可以直接上下拉，也可以[横向拉过轨道端点](docs/gallery_material_elastic.png)。越界时增加阻力，释放后回弹，纵向牵引不参与选项判断。

[静止](docs/gallery_material_depth.png) · [联动抬升](docs/gallery_material_depth_raised.png) · [深色](docs/gallery_material_depth_dark.png)

### Menu motion

在 Studio 选择 **Menu motion**（或用 `Ctrl+K` 搜索）可对比经典浮层菜单（A）与连体展开菜单 `AetherExpandingMenu`（B）。要直接启动浅色 Menu motion 对比版，在 `apps/gallery` 下执行 `flutter build windows --release --dart-define=MENU_STUDY=true`。

- 顶部可切换 **Top toolbar / Bottom toolbar** 验证向下与向上两种展开方向，打开 **Slow motion** 可将弹簧时间拉长 3 倍以检查编排细节。
- `AetherExpandingMenu` 使用独立的 `AetherPopupKind.expandingMenu` 弹簧配对，展开时宽度领先高度避免右侧勾选图标被裁切，行内容随宽高协同渐显，切换选项后标题按展开方向单向滚动切换；支持 `enabled`、`onChanged`、`reduceMotion`、键盘开关与焦点恢复，以及展开态标题栏的悬停/按压反馈与 1 dp 轮廓描边。

[桌面展开](docs/menu_1280_open.png) · [底部向上展开](docs/menu_1280_bottom.png) · [紧凑布局](docs/menu_390_open.png) · [过程动图](docs/menu_motion.gif)

## Playground

在 [Playground](docs/gallery_lift_dark.png) 点击下方六个缩略图，在中央操作控件，右侧修改属性。内容区不足 820 dp 时，从顶部下拉框选择控件，在预览下方修改属性。右侧的 Theme & Motion 打开原有主题、曲线与视口工具。Ctrl+K 可跳转到任一分区。

分段控件的 Compare 会同时显示原版和 Dynamic lift，分别拖动两条轨道即可比较，松手后同步选中项。组件库参数 `dynamicLift` 默认关闭，Gallery 中显式启用。可查看[浅色](docs/gallery_lift_light.png)、[紧凑布局](docs/gallery_lift_compact.png)和[拖动过程](docs/gallery_lift_drag.png)。

| 路径 | 工作区内容 |
| --- | --- |
| [packages/aether_ui](packages/aether_ui/lib/aether_ui.dart) | 公共入口。包括设计令牌、HCT 色板、主题、弹簧、七个核心原语、共享悬停指示器、输入、触觉和视口观察 |
| [packages/aether_window](packages/aether_window) | Windows 自定义窗口、DWM 外观、命中测试、窗口状态，以及 Linux GTK3 全屏、置顶与失焦回调支持 |
| [apps/gallery](apps/gallery/lib/main.dart) | Windows 和 Android 工程。材质实验、交互预览、主题与动效工作台、七类组件、22 个分区 |
| [packages/aether_ui/test](packages/aether_ui/test) | 色板矩阵、主题、令牌快照、弹簧时序与明暗色板 Golden |
| [packages/aether_ui/benchmark](packages/aether_ui/benchmark) | 独立运行的 CPU 微基准 |

## M5 交付

[桌面浅色 1440 × 900](docs/m5_gallery_light.png) · [Android 紧凑 390 × 844](docs/m5_gallery_compact.png) · [组件审计](docs/COMPONENT_AUDIT.md) · [性能数据](docs/m5-windows-baseline.json) · [验收记录](docs/CHECKPOINT.md)

- **86/86 公开组件与 27/27 基础设施**。按 Ctrl+K 搜索分类或分区。紧凑布局底栏的 Browse 可打开同一面板。审计表保留蓝图编号，并列出实现文件和可操作的示例入口。
- **5/5 着色器**。阴影、异形、线性进度、圆弧加载、虚线拖放边框均支持局部 `forceFallback`。程序加载期间或初始化失败时使用 Canvas。Studio 的 Force Canvas fallback 通过 `AetherShaderScope` 作用于整个画廊。测试检查编译、两条绘制路径的像素、局部与全局切换及恢复。
- **Studio** 提供明暗模式、种子色、9 种方案、对比度、3 档密度、嵌套主题和动效控制。Pause / Resume 与计数器对应曲线的独立调度器。Reduce transparency 可关闭异形的辉光和高光。模拟宽度受实际窗口宽度限制，安全区加在顶部，键盘占用底部空间。Auto 恢复实际宽度。
- **Windows x64 Release 已构建并核验**。分发需保留 `apps/gallery/build/windows/x64/runner/Release/` 全目录，包含 `gallery.exe`、`aether_window_plugin.dll`、Flutter 运行库与 data。已验证 5 个 Aether 编译资源。未启动真实桌面窗口。
- **Android** 的 390 dp 紧凑布局、触控、触觉通道映射与 PopScope 系统返回已通过离屏测试。本机缺少 Android SDK `cmdline-tools`，APK 延后。尚未实测设备振动、GPU 帧率或桌面窗口交互。

## 运行与复验

从工作区根目录在 PowerShell 中执行。Windows 构建需要可使用符号链接的 Flutter 桌面开发环境。

```powershell
flutter pub get
dart format .
dart format --output=none --set-exit-if-changed .
flutter analyze

Push-Location packages/aether_window
flutter test --reporter expanded
Pop-Location

Push-Location packages/aether_ui
flutter test --reporter expanded
flutter test test/m5_baseline_test.dart --dart-define=M5_BASELINE=true
Pop-Location

Push-Location apps/gallery
flutter test
flutter test --dart-define=CAPTURE=true --name "Playground compares|M5 catalog|Finishes isolate|Single view"
flutter build windows --release
flutter run -d windows
Pop-Location
```

在 Gallery 的种子输入框中填入六位十六进制颜色并按回车。点击 Reverse target 可在运动中改向，Interrupt at 90 ms 会在启动 90 毫秒后自动改向。曲线表示位置和速度，速度除以 24 以共享纵轴。两个预览分别展示当前主题，以及切换明暗后再覆盖密度和种子色的两层局部主题。

在 Windows 本机可于 Gallery 目录执行 `flutter test --dart-define=CAPTURE=true`，生成位于 `build/` 的 360、840 和 1280 dp 离屏预览。此选项从 Windows 字体目录加载测试字体。日常测试无需指定该选项。

## 接入约定

```dart
import 'package:aether_ui/aether_ui.dart';
import 'package:material_ui/material_ui.dart';

Widget themed(Widget child) {
  final data = AetherThemeData();
  return MaterialApp(
    theme: data.toThemeData(),
    home: AetherTheme(
      data: data,
      child: AetherThemeScope(
        density: AetherDensity.compact,
        accentSeed: const Color(0xff0f766e),
        child: child,
      ),
    ),
  );
}
```

- 局部 `colorMode`、`accentSeed`、`density`、`contrastLevel` 任一参数设为 null 即恢复继承。显式 `AetherColorMode.system` 跟随系统明暗。根节点吸收 MediaQuery 中的屏幕度量和禁用动画设置。
- 按需调用 `AetherTheme.colorsOf(context)`、`metricsOf` 等九个读取方法。`AetherTheme.of` 订阅全部变化。Material 控件可使用 `Theme.of(context).extension<AetherSemanticColors>()` 等扩展。

### `MaterialApp` 与二级路由（`Navigator.push`）标准接入

`AetherTheme` 放在 `MaterialApp.builder` 中，所有路由共享同一主题和动效作用域；`AetherOverlayHost` 必须放在**每条路由的 `Overlay` 之下**（首页和 `Navigator.push` 推入的二级页面各包一层），避免弹窗/菜单跨路由串层或找不到宿主。

```dart
import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/surface_lab.dart';
import 'package:material_ui/material_ui.dart';

class EditorApp extends StatelessWidget {
  const EditorApp({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = AetherThemeData(brightness: Brightness.light);
    return MaterialApp(
      theme: theme.toThemeData(),
      builder: (_, child) => AetherTheme(
        data: theme,
        child: AetherSurfaceLab.preset(
          AetherSurfacePreset.subtle, // 面向专业编辑器/工作台的克制浅光影档
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      home: const AetherOverlayHost(child: EditorHomePage()),
    );
  }
}

void openSettingsRoute(BuildContext context) {
  Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => const AetherOverlayHost(child: SettingsPage()),
    ),
  );
}
```

### 桌面编辑器 / 工作台增强 API

- **树结构稳定的光影开关与预设**：`AetherSurfaceLab(enabled: true/false)` / `AetherSurfaceLab.preset(AetherSurfacePreset.subtle | standard | expressive)` 运行时动态切换不再重建子树或触发 `AetherOverlayController` 断言崩溃（底层统一复用 `AetherSurfaceBox`）。
- **无顶栏沉浸式窗口热区**：`AetherTitleBar` 热区已改用 `MatrixUtils.transformRect` 与 `View.of(context).devicePixelRatio`（正确适配全局 `Transform.scale`）；无固定顶栏布局可组合 `AetherWindowHitScope`、`AetherWindowDragArea`、`AetherWindowInteractive`（含 `.maximizeButton`），自动处理动画位移、全局缩放与 `Navigator.push` / `pop` 清空恢复。
- **零重排工作区与非模态弹簧侧栏**：`AetherWorkspaceSplit` 通过 GPU `Transform.translate` 驱动面板滑入/滑出并支持 `canvasShiftFactor`，切换期间画布零 relayout；`AetherSidePanel` 新增 `controller`（`AetherSidePanelController`）、`resizable` / `minWidth` / `maxWidth` / `onWidthChanged`（边缘拖拽调宽 + 双击复位）和 `minContentHeight` 极矮高度保护；`AetherSplitPane(visible: ...)` 同样支持弹簧展开/收起并保留拖拽比例。
- **悬浮胶囊工具条与扁平激活按钮**：`AetherFloatingBar` 与 `AetherToolBar(floating: true)` 统一使用主题表面色阶、1 物理像素描边、密度标准高度（compact 34 / standard 38 / touch 48 dp），其内的 `AetherIconButton` 自动切换为扁平无阴影同心 8 dp 圆角激活态（柔和 `primary` 半透明底 + 实心主色图标），并支持 `flat`、`tooltip`、`shortcut` 快捷参数；`AetherTabBar` / `AetherTabButton` 新增紧凑尺寸 `size: AetherControlSize.small`（32 dp 高度适配 36 dp 浮岛）、`maxTabWidth` / `maxWidth` 宽度钳制省略与 `onDoubleTap` 双击回调（零单击延迟、不与拖拽冲突）。
- **166 枚双态图标**：`AetherIcons` 新增 7 枚文本格式图标（`formatAlignLeft`、`formatAlignCenter`、`formatAlignRight`、`formatBold`、`formatItalic`、`formatStrikethrough`、`formatUnderlined`）与 9 枚导图/画布图标（`accountTree`、`subdirectoryArrowRight`、`stickyNote2`、`centerFocusStrong`、`fitScreen`、`openWith`、`addBox`、`unfoldMore`、`unfoldLess`），均已并入 outline/filled 双份 TTF 子集。
- **紧凑检视器与桌面细节**：`AetherSegmentedControl(expand: false)` 按内容自适应宽度（兼容纯图标段）；`AetherColorWell` 支持 `showHex: false`、`size: AetherControlSize.small`（28 dp）、`swatches` 透传、`isDefault` 斜杠提示与 `onClear` 重置；`AetherCard(compact: true)` 提供无多余阴影的紧凑选中态；`AetherTag(showCheckmark: false)` 可省略勾选图标；新增 `AetherToggleGroup` / `AetherToggleItem` 紧凑多选格式按钮组；`AetherTooltip` 支持按实测尺寸精准对齐/翻转、键盘焦点与鼠标点击分离（消除点击后滞留）、不拦截应用级 `Esc`、多行/自定义内容（`maxLines` / `maxWidth` / `richMessage` / `content`）、四向弹出（`AetherTooltipPlacement.top/bottom/start/end`）及原生 `showDialog` 无 `AetherOverlayHost` 兼容；`AetherSlider` 新增 `showValueLabel` / `valueLabelWidth` / `tapValueToReset`（右侧数值读数 + 点击恢复默认值）。
- **命令式弹窗与表单增强**：新增 `showAetherDialog<T>`、`showAetherConfirmDialog` 与 `showAetherDatePicker`（复用 `AetherDialog` 同款 `AetherSurfaceBox` 光影、遮罩与弹簧过渡，并自动透传 `AetherTheme` / `AetherSurfaceLab`）；`AetherTextField` / `AetherTextArea` 补齐 `autofocus`、`monospace`、`style`、`label`、`helperText`、`errorText`；`AetherProgressBar` 支持 `tone`、`color`、`trackColor` 与自定义 `height`；`AetherDateTimePicker` 支持可空 `DateTime? value`、`placeholder`、`clearable`/`onClear` 与 `size`；新增 `AetherTheme.maybeOf(context)`。

### Linux 字体、低开销 HUD 预设与跨端窗口接入

- **Linux 字体回退**：`AetherTypography` 为 `TargetPlatform.linux` 独立配置字体栈，常规体为 `['Noto Sans CJK SC', 'Ubuntu', 'DejaVu Sans', 'sans-serif']`，等宽体为 `['DejaVu Sans Mono', 'Noto Sans Mono', 'monospace', 'Noto Sans CJK SC']`，避免 Ubuntu 24.04 缺失 `Roboto` 或 `Cascadia Mono` 时触发 `libfontconfig` 启动卡顿。`AetherKbd` 与 `AetherTooltip` 快捷键徽标已统一改为复用 `AetherTheme.typographyOf(context).monoBody`。
- **低开销 / 实时 HUD 预设**：面向散热受限的工控机与 60 fps 实时图传/仪表盘客户端，可直接使用 `AetherThemeData.hud()`（默认 `compact` 密度、`reduceMotion: true`、`reduceTransparency: true`、`performance: AetherPerformanceProfile.lowOverhead`）。`lowOverhead` 模式下默认启用 Canvas fallback（不覆写显式 `AetherShaderScope`）、关闭 `AetherSegmentedControl` 默认 `dynamicLift`（仍支持局部显式传 `dynamicLift: true`），并抑制 `AetherMagneticRegion` 悬停磁吸与按钮/卡片/Toast/分段器的鼠标高光光晕。可通过 `AetherThemeScope(performance: ..., reduceMotion: ..., reduceTransparency: ...)` 在子树内局部覆写或传 `null` 恢复继承。
- **`aether_window` 跨端桌面能力（Windows + Linux）**：`AetherWindowController` 默认在 Windows 与 Linux 上接入 `MethodChannel('aether_window')`，新增 `setFullScreen(bool)`、`toggleFullScreen()`、`setAlwaysOnTop(bool)`、`onActiveChanged` 与 `onFocusLost`（仅在窗口 `active` 从 `true` 变为 `false` 时触发，适合图传/遥操失焦清控）。`AetherWindowState` 新增 `fullscreen` 与 `alwaysOnTop` 字段。Linux 端采用 GTK3 插件实现（`gtk_window_fullscreen` / `gtk_window_unfullscreen`、`gtk_window_set_keep_above`、`window-state-event` 与 `notify::is-active`），Windows DWM/命中测试方法在 Linux 上安全返回 no-op。注：Linux GTK3 C++ 代码需在 Ubuntu 24.04 环境执行 `flutter build linux` 做原生编译验证。

### 外部独立工程引用（`path:` / `git:` 与 `resolution: workspace`）

`packages/aether_ui` 与 `packages/aether_window` 声明了 `resolution: workspace`，用于本仓库 Dart Workspace 根目录统一管理依赖锁文件。外部工程引用方式如下：

```yaml
dependencies:
  # 方式 1：本地 path 引用（保留完整 monorepo 根目录及 pubspec.yaml）
  aether_ui:
    path: ../AetherUI-Flutter/packages/aether_ui
  aether_window:
    path: ../AetherUI-Flutter/packages/aether_window

  # 方式 2：Git 仓库子目录引用
  # aether_ui:
  #   git:
  #     url: https://your-git-host/AetherUI-Flutter.git
  #     path: packages/aether_ui
```

- 保留本仓库根目录 `pubspec.yaml`（含 `workspace:` 列表）时，独立外部工程通过 `path:` 或 `git:` 执行 `flutter pub get` 即可按包依赖解析。
- 若将 `packages/aether_ui` 或 `packages/aether_window` **单独拷贝（vendoring）**到外部工程，或将其纳入另一个不匹配的 Dart Workspace，需移除子包 `pubspec.yaml` 中的 `resolution: workspace` 行，或将其路径加入目标工作区根 `pubspec.yaml` 的 `workspace:` 列表后再运行 `flutter pub get`。
- `AetherSpringController` 默认共享调度器。自建调度器可传入 vsync，先释放控制器再释放调度器。组件在 `didChangeDependencies` 中将 `AetherTheme.motionOf(context).reduceMotion` 同步到控制器。也可直接设置调度器的 `reduceMotion`，立即结束含暂停在内的所有运动。
- 弹簧时间以秒计，速度以单位每秒计。`kick` 在当前速度上叠加冲量。零阻尼弹簧不会自然耗散，应显式停止或更改参数。绘制示例使用 `CustomPainter(repaint: spring)`，无需逐帧重建组件。
- 色板使用 64 项 LRU，可配置容量。`diagnostics` 记录每个固定背景达不到目标的色对、原上限、目标与联合校正结果。WCAG 计算接受 sRGB 颜色，透明前景先与不透明背景合成。
- 双态字体和图标映射来自 AetherUI，授权与修改说明保存在 [assets/fonts](packages/aether_ui/assets/fonts)。

## 历史里程碑

以下记录沿用各阶段的示例名称和当时的测试数字。当前分区以 M5 组件审计表为准。

## M3-B · Desktop & Chrome

![桌面组件离屏预览](docs/m3b_desktop_chrome.png)

- [Gallery 入口](apps/gallery/lib/main.dart) 在绑定初始化后调用 `AetherWindowController.attach()`。每个 Flutter 引擎使用一个控制器，退出时由持有方释放。非 Windows 和无插件环境保留原有布局，测试可以注入 MethodChannel。仅 Windows 注册 C++ 插件。
- 在窗口原点放置 `AetherWindow`，通过 `backend` 和 `titleBarBuilder` 绑定状态、按钮回调及命中区域。三个自定义插槽都排除拖动。上报矩形采用全局逻辑坐标，原生端通过 DPR 换算。页面内嵌预览不绑定真实窗口。
- 点击快捷键框录制，最多四段，停顿 1.2 秒提交。Esc 取消，空闲时 Backspace 清空。`conflictChecker` 返回提示文本时显示冲突并抖动。
- `AetherDropZone` 支持 Flutter 内的 `Draggable<List<String>>`。外部适配器可通过 `dragOver` 和 `AetherDropZoneState.onFilesDropped` 提供拖入状态和路径。`onBrowse` 由应用接入文件选择器。Gallery 使用样本路径，不访问磁盘文件。
- 在 `apps/gallery` 执行 `flutter test --dart-define=CAPTURE=true --plain-name M3-B` 可复现离屏预览。原生 Snap 菜单、跨显示器 DPI、任务栏避让和 DWM 外观需要在交互式 Windows 11 桌面验证。

## M3-A · Navigation & Shell

[1280 dp 桌面预览](docs/m3a_navigation.png) · [390 dp Android 紧凑预览](docs/m3a_navigation_compact.png)

在 Gallery 选择 M3-A Navigation & Shell。拖动选中项切换页面，使用方向键切换标签，点击关闭按钮或用鼠标中键移除标签。左上角打开抽屉，Ctrl+K 或 Cmd+K 打开命令面板。方向键选择命令，Enter 执行，Escape 返回。图表使用本地演示数据。

- 在已有的 `AetherOverlayHost` 下使用 `AetherCommandPalette` 包裹工作区。命令模型按注册顺序保留分组，组内根据匹配字段、使用次数和最近执行顺序排序。组件持有期间复用同一个模型以保留排序记录。
- `AetherAppShell` 依据自身可用宽度切换导航。低于 600 dp 使用底栏，达到 600 dp 使用侧栏，达到 840 dp 可显示检查器。底栏负责系统底部留白，外层 SafeArea 可设置 `bottom: false`。顶部栏的 `collapseProgress` 接收 0 到 1 的滚动进度。
- `AetherSplitView` 的分隔条调整相邻两个面板，双击恢复初始比例。可用尺寸不足以容纳所有最小值时按最小值比例压缩。网格按局部可用宽度计算列数，最大内容宽度只限制内容区。
- 在 `apps/gallery` 下执行 `flutter test --dart-define=CAPTURE=true --plain-name M3-A` 可从 Windows 离屏重新生成两张预览。紧凑预览使用 Android 平台覆盖和 Windows 测试字体。

### M3-A 验收记录

格式复检 80 个文件无变化，工作区分析 0 问题。核心包 1,302 项、Gallery 18 项全部通过，包含 29 项新增核心测试和 3 项新增 Gallery 测试。Windows x64 Debug 构建成功，已检查打包内核包含新页面。未启动桌面窗口，未构建 Android APK 或进行真机测试。

## M2-B · 表单、反馈与容器

![M2-B Forms & Feedback](docs/m2b_forms_feedback.png)

在 Gallery 选择 M2-B Forms & Feedback。拖动 Gain 时，每 4 dp 步进一次，Shift 放大 10 倍，Ctrl 缩小到 0.1 倍。输入表达式后按 Enter 提交。拖动双滑块，中心距小于 44 dp 时气泡合并。展开 Recent projects 可测试滚动条，展开 Archived projects 可查看空状态。

- 从 `package:aether_ui/aether_ui.dart` 导入组件。沿用 `AetherOverlayHost`，通过 `AetherToastManager.of(context).show('Saved')` 入队，返回值可提前关闭该条通知。默认同时显示 4 条，时长从挂载开始计算，`Duration.zero` 表示手动关闭。
- `AetherProgressBar` 的空值表示不确定进度。循环动效由 `AetherViewportActivity` 管理，减少动效时使用静态绘制。表单用 `field.didChange` 连接编辑器与验证状态。
- 从 `apps/gallery` 运行 `flutter test --dart-define=CAPTURE=true --plain-name "M2-B"` 重新生成 Windows 字体离屏预览。

### M2-B 验收记录 · 2026-12-14

格式复查 72 个文件无变化，静态分析 0 问题。核心包 1,273 项、Gallery 15 项全部通过，包含 20 项新增核心测试和 3 个宽度的 Gallery 测试。Windows x64 Debug 构建成功，已核对打包的 Dart 内核包含新页面。未启动桌面窗口，Android 构建和真机触觉未验证。

## M2-A · 浮层与选择控件

![M2-A Overlays](docs/m2a_overlays.png)

在 Gallery 选择 M2-A Overlays。Options 支持右键定位，也可聚焦后按 Shift + F10。将鼠标从 Remove 移出，观察危险色高亮原地淡出。组合框支持筛选、多选和清空。页面的导出、移动和重置只更新演示状态。

- 在路由的 `Overlay` 和 `AetherTheme` 下放置一个 `AetherOverlayHost`。同一路由内的 `AetherOverlayAnchor` 共用层级顺序。触发器下的 `OverlayPortal` 保留局部主题依赖，布局时读取锚点位置。
- 菜单、气泡、确认框和对话框通过 `trigger(context, open)` 接入按钮。每个锚点可单独传入 `AetherOverlayController`。菜单的 `popupFrom()` 使用绑定的触发器，`openAt(position)` 使用全局逻辑坐标。组合框和对话框使用控制器的 `shake()`。
- `AetherComboBox<T>` 为受控组件。单选传 `value` 和 `onChanged`，多选传 `selectedValues` 和 `onSelectionChanged`，空列表表示未选择。菜单勾选项可用 `checked` 和 `keepOpen`。确认回调可返回 Future，等待期间禁用操作，成功后关闭。
- `AetherMorphingPopup` 由指定 `kind` 的锚点驱动。宽高独立模拟，内容以最终尺寸布局，缩放保持等比。两轴退场结束后移除浮层。悬停和键盘使用不同状态，组合框离开延迟 32 ms。

在 `apps/gallery` 执行 `flutter test --dart-define=CAPTURE=true --plain-name "M2-A"`，验证 360、840、1280 dp 布局并生成 Windows 离屏预览。

### M2-A 验收记录 · 2026-12-14

63 个 Dart 文件格式复检无变化，工作区分析 0 问题。核心包 1,253 项和 Gallery 12 项全部通过，其中新增 17 项核心测试和 3 项 Gallery 测试。Windows x64 Debug 构建成功。未启动真实窗口或构建 Android APK。

## M1-B · 磁吸交互与 13 个基础控件

[深色预览](docs/m1b_controls.png) · [浅色预览](docs/m1b_controls_light.png)

在 Gallery 选择 M1 Controls。拖动分段切换预设，双击滑块恢复默认值，清空名称后点击 Save preset 查看输入框抖动。播放、保存和设备切换只演示本地界面状态。标签由 `checked` 和 `onChanged` 控制，传入 `onClose` 可用关闭按钮或 Delete、Backspace 移除。

在 `apps/gallery` 运行 `flutter test --dart-define=CAPTURE=true --plain-name "M1 Controls"` 可离屏复验 360、840、1280 dp 布局并更新两张预览。

### M1-B 验收记录 · 2026-12-14

- 56 个 Dart 文件格式检查无变化，工作区分析 0 问题。核心包 1,236 项、Gallery 9 项全部通过。新增 33 项核心测试和 3 项 Gallery 测试。
- `controls_test.dart` 检查磁吸命中与重建次数、分段悬停与回弹、双极刻度与重置、输入框外扩与抖动、异形轮廓命中与离屏停转，以及控件语义、状态和键盘操作。
- Windows x64 Debug 构建成功，已核对构建包包含本页。未启动桌面应用或实测设备触觉。

## M1-A · 核心原语与悬停交互

![Core Primitives & Hover Indicator](docs/m1a_primitives.png)

在 Gallery 选择 Core Primitives & Hover Indicator。点击八个轮廓可以连续打断变形。用 Tab 聚焦示例列表后按方向键，或将鼠标从 Delete 行移出，观察原地淡出。列表只演示交互，不执行文件操作。

- `AetherTheme` 默认管理输入控制器。需要自动密度时，注入 `AetherInputModalityController(autoDensityOnTouch: true)` 并由调用方释放。局部密度覆盖优先。除 Flutter 标记的合成事件外，触摸后 300 ms 内距触点不超过 2 dp 的鼠标兼容事件也不会恢复悬停。
- `AetherTouchHitArea` 保持子组件尺寸，命中范围受祖先命中范围限制。使用 `Center` 等提供足够空间，避免相邻的扩展区域重叠。桌面触觉只计数。移动端调用原生反馈，实际效果取决于设备和系统支持。
- 将 `AetherHoverIndicatorLayer` 放在同一局部坐标系的 `Stack` 底层，用 `Positioned.fill` 约束大小。控制器由调用方释放。按 `pointerEnter → hover(index, rect) → pointerExit` 传入事件，行间空白调用 `emptySpace()`，拖动调用 `setDragging`。键盘通道使用 `setKeyboardHighlight` 和 `clearKeyboardHighlight`。离开时冻结当前绘制位置，`lastValidRect` 保留最近目标。
- `AetherExpressiveShapeState.geometry` 与 `containsPoint` 读取当前混合轮廓，旋转使用角度。视口观察器提供重绘边界，默认预热 64 dp。两种 Shader 组件均可通过 `forceFallback` 切换到 Canvas。测试绑定默认走 Canvas，渲染测试还单独加载已编译的着色器并比对离屏像素。

从 `apps/gallery` 运行 `flutter test --dart-define=CAPTURE=true --plain-name "core primitives"` 可在 Windows 重新生成本页预览。命令只使用测试绑定。

### M1-A 验收记录 · 2026-12-14

- Flutter 3.50.3 stable，Dart 3.14.3。格式检查 43 个文件无变化，工作区静态分析 0 问题。核心包 1,203 项和 Gallery 6 项全部通过。新增测试位于 `primitives_test.dart`、`rendering_test.dart`、`hover_test.dart` 和 `gallery_test.dart`。
- 覆盖首入吸附、滑动中断、危险项原地淡出、32 ms 间隙、触摸抑制、键盘与拖动。通过 Flutter 构建回调验证共享指示层在进入、滑动和退出全程只构建一次。额外覆盖视口预热、隐藏恢复、旋转命中和中断变形。
- Windows x64 Debug 构建成功。两份编译资产均包含与离屏像素测试一致的 SkSL 程序。未实测 Windows GPU 帧率或 Android 真机触觉。下一阶段可在上层控件复用这些原语，并在真机上补测触觉与帧时间。

## M0 验收记录 · 2026-12-14

- 格式检查 25 个 Dart 文件无变化。工作区分析 0 问题。核心包 1,177 项、Gallery 3 项测试通过，另有独立微基准 1 项。Windows Debug 构建输出 `apps/gallery/build/windows/x64/runner/Debug/gallery.exe`，运行时保留同目录 DLL 与 data。
- 21 个 Qt 参考种子 × 2 种明暗 × 3 个对比等级 × 9 个方案，共 1,134 组。逐组验证 49 个角色、容器色调、语义色及 22 对对比度。24,948 次对比度检查中，固定背景无法达标 727 次，分别涉及 primaryContainer 164 次、secondaryContainer 189 次、tertiaryContainer 185 次、dangerContainer 189 次。仅在此时联合校正背景与前景，最终未达标 0 次。该结果限于这套矩阵。
- 60、90、120、144、165、240 Hz 和不规则卡顿均通过三类阻尼的绝对时间比对。覆盖帧间中断、更新参数、暂停恢复、减少动效、监听器移除及空闲停表。测试验证数学采样和调度行为，实际设备帧率仍需实测。
- [Windows CPU 基线](docs/m0-windows.json) 来自 flutter test 的调试环境。预热一轮后测五轮，按每轮平均耗时取中位数。色板未命中约 627.87 µs，命中约 0.109 µs，弹簧位置与速度联合采样约 0.0256 µs。未采集 GPU 呈现或真机性能。
- Android 已生成 Kotlin/Gradle 工程。当前环境缺少 Android cmdline-tools，未构建 APK，Android 性能基线待补。下阶段从 M1 交互与渲染原语开始，优先验证共享悬停指示器原地淡出。
