<div align="center">
  <img src="docs/assets/aetherui-logo.png" width="128" alt="AetherUI-Flutter Logo" />

  <h1>AetherUI-Flutter</h1>

  <p>面向专业桌面与跨端应用的 Flutter 物理质感组件库 —— 解析弹簧动效、HCT 自适应色板、光学材质与底部背光系统。</p>

  <p>
    <img src="https://img.shields.io/badge/Flutter-%3E%3D3.50.3-02569B?logo=flutter&logoColor=white" alt="Flutter >= 3.50.3" />
    <img src="https://img.shields.io/badge/Dart-%5E3.14.3-0175C2?logo=dart&logoColor=white" alt="Dart ^3.14.3" />
    <img src="https://img.shields.io/badge/Platform-Windows%20%7C%20Linux%20%7C%20Android-334155" alt="Windows | Linux | Android" />
    <img src="https://img.shields.io/badge/Components-99%20Widgets%20%C2%B7%20193%20Icons%20%C2%B7%206%20Shaders-6366F1" alt="99 Widgets, 193 Icons, 6 Shaders" />
    <a href="AGENTS.md"><img src="https://img.shields.io/badge/AI%20Agents-AGENTS.md-0EA5E9" alt="AGENTS.md" /></a>
  </p>

  <p>
    <a href="#快速开始">快速开始</a> ·
    <a href="#核心特性">核心特性</a> ·
    <a href="#给-ai-agent-使用">AI Agent 指南</a> ·
    <a href="#工作区结构">工作区结构</a> ·
    <a href="#运行与验证">运行与验证</a> ·
    <a href="apps/studio/README.md">Aether Studio</a>
  </p>
</div>

---

![AetherUI Material Lab 桌面预览](docs/gallery_material_desktop.png)

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/m5_gallery_light.png" alt="M5 浅色桌面总览" />
      <br /><sub>M5 浅色桌面总览（1440 × 900）</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/m1b_controls.png" alt="基础控件与磁吸交互" />
      <br /><sub>基础控件与磁吸交互（深色模式）</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/studio-editor.png" alt="Aether Studio 可视化设计器" />
      <br /><sub>Aether Studio 可视化设计器</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/menu_motion.gif" alt="AetherExpandingMenu 连体展开动效" />
      <br /><sub>AetherExpandingMenu 连体展开动效</sub>
    </td>
  </tr>
</table>

## 核心特性

- **解析弹簧与物理交互**：`AetherSpringController` 支持多刷新率（60–240 Hz）绝对时间采样与运动中无跳变改向；配合 `AetherMagneticRegion`、`AetherHoverIndicatorLayer` 原地淡出指示器与 `AetherExpandingMenu` 连体弹簧展开。
- **光学材质与 `AetherSurfaceLab`**：提供 `subtle`（工作台克制浅光影）、`standard`、`expressive` 三档官方预设；底层由树结构稳定的 `AetherSurfaceBox` 统一绘制投影、凹陷内阴影与动态高光，运行时开关不重建子树。
- **物理底部背光 `AetherBacklight`**：内置 `off`、`solid`、`orbit`、`shimmer`、`pendulum`、`aurora`、`breathe`、`pulse`、`progress` 9 种模式，由 SDF 着色器与 Canvas 等效路径驱动；已原生接入 `AetherButton`、`AetherIconButton`、`AetherSplitButton`、`AetherFab`、`AetherExtendedFab`、`AetherCard`、`AetherTag`、`AetherTextField`、`AetherFloatingBar` 与 `AetherSurfaceBox`。
- **6 套着色器 + 全量 Canvas 回退**：阴影、异形、线性进度、圆弧加载、虚线拖放边框与底部背光均支持局部 `forceFallback` 与全局 `AetherShaderScope` 切换。
- **HCT 自适应色板与低开销 HUD**：支持 9 种动态方案、明暗模式、3 档密度与 WCAG 对比度联合校正；面向散热受限设备或 60 fps 实时图传客户端提供 `AetherThemeData.hud()`，并内置 Linux（Ubuntu 24.04）Noto / DejaVu 字体回退栈。
- **专业桌面工作台与原生窗口**：
  - `AetherWorkspaceSplit` 零重排 GPU 侧栏切换、`AetherSidePanel` 可调宽弹簧侧栏、`AetherFloatingBar` 悬浮胶囊工具条（扁平同心圆角激活态）、`AetherTabBar` 紧凑多标签栏。
  - `aether_window` 支持多窗口 `viewId` 寻址（共享 `MethodChannel` 路由）、Windows 自定义标题栏 / DWM 外观 / 缩放适配热区（含无顶栏沉浸式 `AetherWindowHitScope` / `AetherWindowDragArea` / `AetherWindowInteractive`）、`getBounds` / `setBounds` / `setPosition`、悬浮工具窗（`setToolWindow` / `WS_EX_TOOLWINDOW`）、分层透明度（`setOpacity`）、多显示器工作区查询（`getScreenWorkArea` / `getDisplays` / `AetherDisplayInfo`），以及 Linux GTK3 对应窗口能力。
- **193 枚双态图标与自定义图符**：`AetherIcons` 打包 outline / filled 双字体子集，`AetherButton`、`AetherIconButton`、`AetherMenuItem` 均支持 `iconWidget:` 复用 `AetherIcon.painter(...)`。
- **可视化设计器与本机协作**：独立的 [Aether Studio](apps/studio/README.md) 支持组件拖拽、多页编辑、导出 PNG / JSON / Flutter 页面，以及手动开启的本机 MCP / CLI 协作。

## 工作区结构

| 路径 | 说明 |
| --- | --- |
| [packages/aether_ui](packages/aether_ui/lib/aether_ui.dart) | 核心组件库主入口（99 个公开 Widget、5 个命令式浮层入口、193 枚双态图标、6 套着色器） |
| [packages/aether_ui/lib/surface_lab.dart](packages/aether_ui/lib/surface_lab.dart) | 光学材质独立入口（`AetherSurfaceLab`、`AetherSurfacePreset`、`AetherSurfaceBox`） |
| [packages/aether_window](packages/aether_window/lib/aether_window.dart) | Windows（DWM / 命中测试 / 外观）与 Linux（GTK3 全屏 / 置顶 / 失焦）原生窗口插件 |
| [packages/aether_designer](packages/aether_designer) | Aether Studio 文档模型、画布编辑器、历史记录与导出运行时 |
| [apps/gallery](apps/gallery/lib/main.dart) | 交互式组件展厅（Material lab、Backlight、Playground、Theme & Motion、22 个分区） |
| [apps/studio](apps/studio/README.md) | 独立 Windows 可视化设计器应用（含[工作站示例](apps/studio/examples/Workstation.aether)） |
| [tools/aether_mcp](tools/aether_mcp) | Aether Studio 本机 stdio MCP 服务与 CLI 工具 |

## 快速开始

### 1. 在外部工程中引入

在目标 Flutter 工程的 `pubspec.yaml` 中添加依赖（环境要求：Flutter `>=3.50.3`、Dart `^3.14.3`）：

```yaml
dependencies:
  aether_ui:
    git:
      url: https://github.com/Zsdhak1/AetherUI-Flutter.git
      path: packages/aether_ui
  aether_window:
    git:
      url: https://github.com/Zsdhak1/AetherUI-Flutter.git
      path: packages/aether_window
```

> 本地开发也可改用 `path: ../AetherUI-Flutter/packages/aether_ui`。`aether_ui` 与 `aether_window` 均为独立包（已移除 `resolution: workspace`），支持外部 `path:`、`git:`、单独拷贝（vendoring）与独立发包，无需依赖本仓库根目录工作区。

### 2. 标准应用接入（含二级路由与底部背光）

将 `AetherTheme` 与 `AetherSurfaceLab` 放在 `MaterialApp.builder` 中，并在**每条路由的 `Overlay` 之下**（首页与 `Navigator.push` 推入的二级页面各包一层）放置 `AetherOverlayHost`：

```dart
import 'package:aether_ui/aether_ui.dart';
import 'package:aether_ui/surface_lab.dart';
import 'package:material_ui/material_ui.dart';

class EditorApp extends StatelessWidget {
  const EditorApp({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = AetherThemeData(brightness: Brightness.dark);
    return MaterialApp(
      theme: theme.toThemeData(),
      builder: (_, child) => AetherTheme(
        data: theme,
        child: AetherSurfaceLab.preset(
          AetherSurfacePreset.subtle,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      home: const AetherOverlayHost(child: HomePage()),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AetherButton(
        label: 'Sync workspace',
        leadingIcon: AetherIcons.sync,
        backlight: const AetherBacklightStyle.orbit(),
        onPressed: () {
          Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => const AetherOverlayHost(child: SettingsPage()),
            ),
          );
        },
      ),
    );
  }
}
```

## 给 AI Agent 使用

> 如果你使用 **Codex / Antigravity / Claude Code / Cursor / Gemini CLI** 接入或维护本仓库，请先让 Agent 阅读根目录的 **[AGENTS.md](AGENTS.md)**。

[AGENTS.md](AGENTS.md) 集中收录了 Agent 最容易踩坑的关键约束与速查表：
- 主库与 `surface_lab.dart` 独立导出边界、独立包依赖说明（已无 `resolution: workspace` 耦合）；
- `MaterialApp` / `AetherOverlayHost` / `AetherTheme.*Of` 标准接入规范与树稳定性要求；
- 常用 UI 场景 → AetherUI 组件选型速查表（替代原生 Material 控件）；
- `AetherBacklight` 全量接入列表、全透明语义行为及 Windows Impeller `UberSDF` 避坑说明；
- Linux 字体回退、`AetherThemeData.hud()` 低开销配置及测试/构建命令。

## 运行与验证

在工作区根目录的 PowerShell 中执行：

```powershell
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze

Push-Location packages/aether_window; flutter test --reporter compact; Pop-Location
Push-Location packages/aether_ui; flutter test --reporter compact; Pop-Location
Push-Location apps/gallery; flutter test --reporter compact; Pop-Location
Push-Location apps/gallery; flutter build windows --release; Pop-Location
```

启动内置 Gallery 体验不同专题（也可直接运行构建出的 `gallery.exe`）：

```powershell
# 常规启动（包含 Material Lab、Backlight 联动验证、Playground 与 Theme & Motion）
.\apps\gallery\build\windows\x64\runner\Release\gallery.exe

# 专题对照启动（在 apps/gallery 目录下构建）
flutter build windows --release --dart-define=LIFT_COMPARISON=true
flutter build windows --release --dart-define=DEPTH_STUDY=true
flutter build windows --release --dart-define=MENU_STUDY=true
```

> 提示：分发 Windows 构建产物时需保留 `apps/gallery/build/windows/x64/runner/Release/` 完整目录（含 `aether_window_plugin.dll`、Flutter 运行库与 `data`）。若在受限环境中 `flutter run -d windows` 报 `%TEMP%` 权限异常，请直接运行构建好的 `.exe`。

## 文档与记录

- [AGENTS.md](AGENTS.md) — 面向 AI Agent 的接入与开发规范
- [docs/COMPONENT_AUDIT.md](docs/COMPONENT_AUDIT.md) — M5 组件审计表（蓝图编号、实现文件与展厅入口）
- [docs/CHECKPOINT.md](docs/CHECKPOINT.md) — 里程碑与 Aether Studio 验收记录
- [apps/studio/README.md](apps/studio/README.md) — Aether Studio 使用说明、存储排查与 Codex 协作
- [docs/m5-windows-baseline.json](docs/m5-windows-baseline.json) · [docs/m0-windows.json](docs/m0-windows.json) — Windows 性能基线数据
- [packages/aether_ui/assets/fonts](packages/aether_ui/assets/fonts) — 双态字体子集与授权说明
