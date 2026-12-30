# AGENTS.md — AI Agent Guide for AetherUI-Flutter

This file is the authoritative reference for AI coding agents (Codex, Antigravity, Claude Code, Cursor, Gemini CLI) integrating **AetherUI-Flutter** into an external app or modifying this repository.

## 1. Repository Map & Two Usage Modes

| Path | Package / App | Purpose |
| --- | --- | --- |
| `packages/aether_ui` | `aether_ui` (`0.1.0`) | Core UI library: 99 public widgets, 5 imperative overlay launchers, 193 dual-state icons, 6 GLSL/Impeller shaders (+ Canvas fallbacks), HCT palette engine, analytical springs, overlays, pickers, data/tree, mobile |
| `packages/aether_window` | `aether_window` (`0.1.0`) | Desktop window integration: Windows custom chrome/DWM/hit-regions + Linux GTK3 fullscreen, always-on-top, and focus-lost callbacks |
| `packages/aether_designer` | `aether_designer` | Document model, layout editor, preview, history, and export runtime backing Aether Studio |
| `apps/gallery` | `gallery` | Interactive showcase across Material lab, Playground, Theme & Motion, Backlight, and 22 sections |
| `apps/studio` | `aether_studio` | Standalone Windows visual designer (`apps/studio/README.md`) |
| `tools/aether_mcp` | Node MCP / CLI | Local stdio MCP bridge and CLI for Aether Studio collaboration |

- **Integrating into an external app**: prefer `aether_ui` (and `aether_window` on Windows/Linux) over raw Material widgets; read Sections 2–7.
- **Contributing inside this repo**: also read Section 8 before editing shaders, components, or tests.

## 2. Exact Package Imports & Workspace Rules

1. **Main library** (required):
   ```dart
   import 'package:aether_ui/aether_ui.dart';
   ```
2. **Surface Lab / optical finish** (**separate import** — NOT re-exported by `aether_ui.dart`):
   ```dart
   import 'package:aether_ui/surface_lab.dart';
   ```
   Exports `AetherSurfaceLab`, `AetherSurfacePreset`, `AetherSurfaceProfile`, `AetherFinish`, `AetherLighting`, `AetherDepth`, `AetherPageLight`, `AetherDetent`, `AetherSurfaceFinishPainter`, and `AetherSurfaceBox`.
3. **Desktop window plugin** (Windows + Linux):
   ```dart
   import 'package:aether_window/aether_window.dart';
   ```
4. **SDK & dependencies**:
   - Dart `^3.14.3`, Flutter `>=3.50.3`
   - `material_color_utilities: ^0.13.0`
   - `material_ui: ^1.1.0` (this repo uses `package:material_ui/material_ui.dart`, not legacy `package:flutter/material.dart` inside library/app entrypoints)
5. **Standalone package rule (no `resolution: workspace` coupling)**:
   - `packages/aether_ui` and `packages/aether_window` are standalone packages (neither declares `resolution: workspace`).
   - External apps can reference them directly via `path:`, `git:` (`url: https://github.com/Zsdhak1/AetherUI-Flutter.git`, `path: packages/aether_ui`), or by vendoring a single package folder with no `pubspec.yaml` edits.

## 3. Mandatory App Wiring Rules (Common Pitfalls)

1. **Put `AetherTheme` in `MaterialApp.builder`**, and pass `theme: data.toThemeData()` to `MaterialApp`.
2. **Put `AetherOverlayHost` under EVERY route's `Overlay`**: wrap `home:` **and** every route pushed with `Navigator.push(...)` in `AetherOverlayHost`. Otherwise menus/popovers/toasts either leak across routes or fail to find a host. (Passive `AetherTooltip` degrades gracefully inside native `showDialog` without a host, but interactive overlays still require `AetherOverlayHost`.)
3. **Use granular theme readers** instead of `AetherTheme.of(context)` when you only need one aspect:
   - `colorsOf`, `metricsOf`, `shapesOf`, `typographyOf`, `elevationOf`, `motionOf`, `accessibilityOf`, `modalityOf`, `layoutOf`, `performanceOf`, `maybeOf`.
4. **Choose the right `AetherSurfaceLab` preset**:
   - `AetherSurfacePreset.subtle` — recommended default for dense desktop editors/workbenches (restrained cast shadow + crisp rim).
   - `AetherSurfacePreset.standard` — balanced general desktop/app lighting.
   - `AetherSurfacePreset.expressive` — showcase/gallery hero presentation.
5. **Preserve widget tree stability**:
   - Never conditionally swap outer widget types (e.g. `if (enabled) AetherSurfaceLab(...) else child`, or swapping `CustomPaint` vs `Container`) when toggling `AetherSurfaceLab` or `AetherBacklight`. Doing so unmounts the subtree and can crash anchored `AetherOverlayController` instances.
   - Always toggle via `AetherSurfaceLab(enabled: ...)` / `AetherSurfaceBox(lab: ..., backlight: ...)`.

## 4. Component Selection Cheat Sheet

Prefer these AetherUI APIs over raw Material widgets:

| UI Need | Preferred AetherUI API | Key Parameters / Notes |
| --- | --- | --- |
| Primary / tonal / outlined / text button | `AetherButton` | `variant`, `tone`, `pill`, `leadingIcon`, `iconWidget`, `backlight` |
| Expressive animated button | `AetherExpressiveButton` | Animated morphing shape + spring feedback |
| Icon button | `AetherIconButton` | `icon` or `iconWidget`, `flat`, `tooltip`, `shortcut`, `badge`, `backlight` |
| Split button | `AetherSplitButton` | `label`, `items`, `onPressed`, `pill`, `backlight` |
| Floating action buttons | `AetherFab`, `AetherExtendedFab`, `AetherFabMenu` | `expanded`, `pill`, `backlight` (on `AetherFab`/`AetherExtendedFab`) |
| Compact toggle button group | `AetherToggleGroup`, `AetherToggleItem` | Flat multi-select formatting groups for toolbars/inspectors |
| Segmented control | `AetherSegmentedControl<T>` | `expand: false` for content-width toolbar/inspector use; `dynamicLift` |
| Text input & textarea | `AetherTextField`, `AetherTextArea` | `label`, `helperText`, `errorText`, `autofocus`, `monospace`, `style`, `clearable`, `password`, `backlight` |
| Numeric input | `AetherSpinBox`, `AetherDoubleSpinBox` | Supports drag scrubbing and keyboard stepping |
| Sliders | `AetherSlider`, `AetherRangeSlider` | `showValueLabel`, `valueLabelWidth`, `tapValueToReset`, `defaultValue`, `decimals`, `suffix`, `onChangeStart`, `onChangeEnd` |
| Select / dropdown | `AetherComboBox<T>` | Controlled single (`value`/`onChanged`) or multi (`selectedValues`/`onSelectionChanged`) |
| Color picker & well | `AetherColorWell`, `AetherColorPicker` | `showHex: false`, `size: AetherControlSize.small`, `swatches`, `allowAlpha`, `onCommit`, `onClear`, `isDefault` |
| Date / time picker | `AetherDateTimePicker`, `showAetherDatePicker` | Nullable `DateTime? value`, `placeholder`, `clearable`, `onClear`, `size` |
| Shortcut recorder | `AetherKeySequenceInput` | Up to 4 chords, `conflictChecker` shake |
| App shell & responsive layout | `AetherAppShell`, `AetherListDetailPane`, `AetherResponsiveGrid`, `AetherPageStack` | Auto-switches bar/rail/inspector by width |
| Side panels (non-modal!) | `AetherWorkspaceSplit`, `AetherSidePanel` (`AetherSidePanelController`), `AetherSplitView` / `AetherSplitPane(visible:)` | Use `AetherWorkspaceSplit` for zero-relayout GPU `Transform.translate` panel toggling; `AetherSidePanel` supports `resizable`, `minWidth`, `maxWidth`, `minContentHeight` |
| Floating & docked toolbars | `AetherFloatingBar`, `AetherToolBar` | Standard density heights (compact `34`, standard `38`, touch `48` dp); auto-scopes flat concentric icon buttons; `backlight` |
| Tabs | `AetherTabBar`, `AetherTabButton` | `size: AetherControlSize.small` (fits 36 dp floating island), `maxTabWidth` / `maxWidth`, `onDoubleTap` |
| Command palette | `AetherCommandPalette`, `AetherCommandModel` | Exact modifier matching (`Ctrl+Shift+K` will not trigger `Ctrl+K`) |
| Imperative dialogs / sheets | `showAetherDialog<T>`, `showAetherConfirmDialog`, `showAetherDatePicker`, `showAetherBottomSheet<T>`, `showAetherActionSheet<T>` | Preferred when triggered from shortcuts, context menus, or async logic |
| Anchored overlays & menus | `AetherMenu`, `AetherExpandingMenu`, `AetherPopover`, `AetherPopconfirm`, `AetherDialog` | Bind inside `AetherOverlayHost` |
| Tooltips | `AetherTooltip` | `shortcut`, `placement` (`top`/`bottom`/`start`/`end`), `maxLines`, `maxWidth`, `richMessage`, `content`; does not swallow app-level `Esc` |
| Feedback & status | `AetherToastManager`, `AetherProgressBar`, `AetherBusyIndicator`, `AetherInlineAlert`, `AetherSkeleton`, `AetherBadge`, `AetherTag`, `AetherEmptyState` | `AetherProgressBar` supports `tone`, `color`, `trackColor`, `height`; `AetherTag` supports `backlight` |
| Data & containers | `AetherCard`, `AetherDataTable<T>`, `AetherTreeView<T>`, `AetherSettingGroup`, `AetherSettingRow`, `AetherExpander`, `AetherAccordion`, `AetherDivider`, `AetherDropZone` | `AetherCard(compact: true)` for flat inspector selection cards; `AetherCard` supports `backlight` |
| Solid title bar chrome | `AetherWindow` + `AetherTitleBar` | Uses `MatrixUtils.transformRect` + `View.of(context).devicePixelRatio` |
| Frameless floating-bar chrome | `AetherWindowHitScope` + `AetherWindowDragArea` + `AetherWindowInteractive` | Supports `.maximizeButton`, animated shifts, global `Transform.scale`, and route push/pop |

## 5. `AetherBacklight` Guide & Impeller Safeguard

`AetherBacklight` renders a physical underlight spill cast onto the bottom surface underneath a control (`packages/aether_ui/lib/src/core/backlight.dart` + `shaders/aether_backlight.frag`).

- **9 modes**: `off`, `solid`, `orbit`, `shimmer`, `pendulum`, `aurora`, `breathe`, `pulse`, `progress`.
- **Custom contours**: pass `pathBuilder: (size) => Path` (and optional `pathKey`) to follow arbitrary closed or open paths, including concave G3 fillets / edge-docked skirts (open paths render as an open strip without a closing bridge segment). Single-contour contract: only the single longest non-degenerate contour in the returned `Path` is sampled. Caching rule: when `pathKey` is non-null, `pathKey` (plus widget size) is authoritative for contour caching and `shouldRepaint`, so inline `pathBuilder: (size) => ...` closures inside `build()` reuse the cached contour and mesh without repainting; when `pathKey` is `null`, cache matching and repaint checks fall back to `pathBuilder` closure identity. Custom paths route through the contour mesh (GPU shader with `uContour = 1.0` or Canvas fallback) with neighbor-clamped normals so adjacent vertices never fold.
- **Natively supported controls**: `AetherButton`, `AetherIconButton`, `AetherSplitButton`, `AetherFab`, `AetherExtendedFab`, `AetherCard`, `AetherTag`, `AetherTextField`, `AetherFloatingBar`, and `AetherSurfaceBox`.
- **Z-order guarantee**: `AetherSurfaceBox` renders shadows first → experimental `lab.cast` → `AetherBacklight` → surface fill/rim/border → content. Never place an elevation shadow on top of the backlight.
- **Semantics & disabled state**:
  - Disabled controls intentionally **keep** backlight visibility (represents an active background task even while clicks are blocked).
  - Explicit zero-alpha colors (e.g. `Color(0x00000000)`) return `isVisible == false`, stop ticking immediately, remove the light layer, and omit `semanticStatus`.
- **Windows Impeller safeguard (do NOT break)**:
  - On the `analytic` (`drawRect`) path inside `_BacklightPainter.paint`, always keep the carrier rect fixed at `box.outerRect.inflate(extent)` and `paint.isAntiAlias = false`. Dynamically resizing that `drawRect` or enabling anti-aliasing triggers Windows Impeller's UberSDF offscreen `kNearest` resampling jitter during `breathe` / `pulse` animations.
- **Zero-allocation hot path**: reuse `_Contour` buffers (`orbitField`, `orbitBeam`) and write ARGB values directly into `mesh.colors` instead of allocating per-frame `List<Color>` objects.

## 6. Icons, Fonts & Low-Overhead Linux HUD

- **193 dual-state icons** in `AetherIcons` (`AetherRounded` outline + `AetherRoundedFilled` filled, shared code points).
- **Custom vector glyphs**: use `AetherIcon.painter(...)` and pass via `iconWidget:` on `AetherButton`, `AetherIconButton`, and `AetherMenuItem` (inherits widget size, foreground color, and disabled opacity).
- **Linux typography**: `AetherTypography` uses `['Noto Sans CJK SC', 'Ubuntu', 'DejaVu Sans', 'sans-serif']` and `['DejaVu Sans Mono', 'Noto Sans Mono', 'monospace', 'Noto Sans CJK SC']` on `TargetPlatform.linux` to avoid `libfontconfig` stalls when `Roboto`/`Cascadia Mono` are absent.
- **Low-overhead / HUD preset**: use `AetherThemeData.hud()` for thermally constrained devices or 60 fps real-time telemetry clients (`compact` density, `reduceMotion: true`, `reduceTransparency: true`, `AetherPerformanceProfile.lowOverhead`). Override locally via `AetherThemeScope(performance: ..., reduceMotion: ..., reduceTransparency: ...)`.
- **Shader fallback**: all 6 shaders (`aether_dashed_border`, `aether_circular_progress`, `aether_linear_progress`, `aether_elevation_shadow`, `aether_backlight`, `aether_expressive_shape`) provide Canvas fallbacks controlled locally via `forceFallback` or globally via `AetherShaderScope`.

## 7. `aether_window` Cross-Platform & Multi-Window Notes

- Supports **multi-window addressing** via optional `AetherWindowController(viewId: ...)` sharing `MethodChannel('aether_window')` through an internal router (`_ChannelRouter`); Windows resolves views via `registrar->GetViewById(view_id)` with implicit-view fallback when `viewId` is omitted. Dispose each controller on teardown.
- Window chrome & state APIs: `setDarkMode`, `setCornerPreference`, `setBackdrop`, `setHitRegions`, `minimize`, `toggleMaximize`, `setFullScreen`, `toggleFullScreen`, `setAlwaysOnTop`, `close`, `startDrag`, plus `onActiveChanged` and `onFocusLost`.
- Floating tool-window & display APIs:
  - `getBounds()` / `setBounds(Rect, {bool activate})` / `setPosition(Offset, {bool activate})` (physical screen pixels).
  - `setToolWindow(bool)` (Windows `WS_EX_TOOLWINDOW` / taskbar-hide refresh; Linux `gtk_window_set_skip_taskbar_hint` + `skip_pager_hint`).
  - `setOpacity(double)` clamped to `[0, 1]` (Windows `WS_EX_LAYERED` + `SetLayeredWindowAttributes`; Linux `gtk_widget_set_opacity`).
  - `getScreenWorkArea()` / `getDisplays()` returning `AetherDisplayInfo` (`bounds`, `workArea`, `scaleFactor`, `primary`), callable even before `attach()`.
  - `getForegroundWindow()` returning `AetherForegroundWindowInfo` (`windowId`, `processId`, `isCurrentProcess`, `isManagedWindow`, `managedViewId`, `title`), callable even before `attach()`.
  - Foreground window monitoring via `onForegroundWindowChanged`, `startForegroundWindowWatch()` / `stopForegroundWindowWatch()`, and `controller.foregroundWindow` (ref-counted across controllers on the shared `MethodChannel`; Windows uses `SetWinEventHook(EVENT_SYSTEM_FOREGROUND)`, Linux GTK3 reports `notify::is-active`).
  - `AetherWindowState` exposes `toolWindow` and `opacity` alongside existing fields.
- On **Linux (GTK3)**: fullscreen, always-on-top, focus-lost, tool-window hints, opacity, bounds/position, and monitor queries are wired via `MethodChannel('aether_window')`; Windows-only DWM/hit-region calls safely no-op. Note: native Linux GTK3 compilation must be verified on Linux (`flutter build linux`).

## 8. Repo Development & Verification Playbook

When modifying this repository:

- **Rules**:
  - **Standard interactive control parameter contract**: Public interactive controls should accept the five optional named parameters `bool enabled = true`, `FocusNode? focusNode`, `bool autofocus = false`, `String? tooltip`, and `String? semanticLabel`, backed by the internal helpers in `packages/aether_ui/lib/src/core/control_contract.dart`:
    - `enabled` defaults to `true`; callback-gated controls compute effective enabled via `resolveAetherControlEnabled(enabled: enabled, hasCallback: callback != null)` so `enabled: false` blocks pointer and keyboard activation even with a non-null callback while preserving null-callback disabling.
    - `focusNode` and `autofocus` (default `false`) forward to the control's interactive focus target via `AetherFocusNodeOwner`, which lazily allocates and disposes an internal `FocusNode` only when `focusNode` is omitted and never disposes a caller-owned node.
    - `tooltip` wraps the control in `AetherTooltip` only when non-null via `wrapAetherControlTooltip` (adding no extra overlay when omitted) without conditionally swapping `AetherSurfaceLab` or `AetherBacklight`.
    - `semanticLabel` applies to the control's `Semantics` node via `resolveAetherSemanticLabel`, falling back to the visible label/title when omitted and avoiding duplicate announcements when explicitly provided.
  - Any new shader or GPU effect must include a Canvas fallback and parity tests.
  - Respect `AetherTheme.motionOf(context).reduceMotion` and pause looping animations offscreen with `AetherViewportActivity`.
  - Register any newly exported public symbols in `packages/aether_ui/lib/aether_ui.dart` (alphabetical) and update `apps/gallery/test/public_api_test.dart`.
  - Never use `pumpAndSettle()` in Gallery tests landing on `ControlsPage` while an animated `AetherBacklight` is active — pump fixed durations instead.
  - Keep `packages/aether_ui/lib/src/controls/slider.dart` drag callbacks symmetrical: `onChangeStart` fires before the first mutation, `onChangeEnd` fires on release/cancel (after snap-release).
- **Commands (Windows PowerShell 5.1 — use `;`, not `&&`)**:
  ```powershell
  dart format --output=none --set-exit-if-changed .
  flutter analyze

  Push-Location packages/aether_window; flutter test --reporter compact; Pop-Location
  Push-Location packages/aether_ui; flutter test --reporter compact; Pop-Location
  Push-Location apps/gallery; flutter test --reporter compact; Pop-Location
  Push-Location apps/gallery; flutter build windows --debug; Pop-Location
  ```
- **Windows environment quirk**: `flutter run -d windows` may hit `PathAccessException` on `%TEMP%` in restricted environments. Prefer building with `flutter build windows --debug` (or `--release`) and launching `.\apps\gallery\build\windows\x64\runner\Debug\gallery.exe` directly.
- **Avoid copying the Flutter SDK** into `%TEMP%` inside sandboxed agents.
