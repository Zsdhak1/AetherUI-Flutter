# M5 组件审计

按 Phase 1 蓝图 §4.2–4.9 的编号和模块顺序核对。公开组件 86/86（1–7 Core、8–86 Controls），基础设施与内部模块 27/27。Gallery 按使用场景重新分组，不改变编号。表格链接指向实现。除 WindowChrome 来自 `package:aether_window/aether_window.dart` 外，均从 `package:aether_ui/aether_ui.dart` 导入。

[公开入口编译测试](../apps/gallery/test/public_api_test.dart) 直接引用各类型。覆盖率按符号与职责统计，不代表所有 Qt 平台行为均已实机验证。DropZone 示例使用内存文件名与 DragTarget，窗口插件负责 Win32 窗口交互。

[Gallery 遍历测试](../apps/gallery/test/gallery_test.dart) 在 1440 dp 与 390 dp 下通过 Ctrl+K 进入 20 个分区，检查组件类型、菜单模型和滚动后加载的内容。下表列出一处可操作的入口。ToastBanner 由 success 按钮触发，ScrollBar 由 ScrollView 创建，TreeViewDelegate 由 TreeView 创建。PageStack 在紧凑布局打开详情时演示。桌面使用 Rail，紧凑布局使用 Bar。OverlayHost 与 ToastManager 由应用根部提供。

## 公开组件

| # | QML | Flutter | Gallery 分类 / 分区 |
|---:|---|---|---|
| 1 | Text | [`AetherText`](../packages/aether_ui/lib/src/core/text.dart) | Foundations / Primitives |
| 2 | Icon | [`AetherIcon`](../packages/aether_ui/lib/src/core/icon.dart) | Foundations / Primitives |
| 3 | StateLayer | [`AetherStateLayer`](../packages/aether_ui/lib/src/core/state_layer.dart) | Foundations / Primitives |
| 4 | FocusRing | [`AetherFocusRing`](../packages/aether_ui/lib/src/core/focus_ring.dart) | Foundations / Primitives |
| 5 | ElevationShadow | [`AetherElevationShadow`](../packages/aether_ui/lib/src/core/elevation_shadow.dart) | Foundations / Primitives |
| 6 | ExpressiveShape | [`AetherExpressiveShape`](../packages/aether_ui/lib/src/core/expressive_shape.dart) | Foundations / Primitives |
| 7 | TouchHitArea | [`AetherTouchHitArea`](../packages/aether_ui/lib/src/core/touch_hit_area.dart) | Foundations / Primitives |
| 8 | Button | [`AetherButton`](../packages/aether_ui/lib/src/controls/buttons.dart) | Actions / Playback & controls |
| 9 | ExpressiveButton | [`AetherExpressiveButton`](../packages/aether_ui/lib/src/controls/buttons.dart) | Actions / Playback & controls |
| 10 | IconButton | [`AetherIconButton`](../packages/aether_ui/lib/src/controls/buttons.dart) | Actions / Playback & controls |
| 11 | SplitButton | [`AetherSplitButton`](../packages/aether_ui/lib/src/controls/fab.dart) | Actions / Floating actions |
| 12 | Fab | [`AetherFab`](../packages/aether_ui/lib/src/controls/fab.dart) | Actions / Floating actions |
| 13 | ExtendedFab | [`AetherExtendedFab`](../packages/aether_ui/lib/src/controls/fab.dart) | Actions / Floating actions |
| 14 | FabMenu | [`AetherFabMenu`](../packages/aether_ui/lib/src/controls/fab.dart) | Actions / Floating actions |
| 15 | SegmentedControl | [`AetherSegmentedControl`](../packages/aether_ui/lib/src/controls/segmented_control.dart) | Actions / Playback & controls |
| 16 | ToolBar | [`AetherToolBar`](../packages/aether_ui/lib/src/navigation/bars.dart) | Actions / Floating actions |
| 17 | Badge | [`AetherBadge`](../packages/aether_ui/lib/src/controls/badge.dart) | Communication / Progress & alerts |
| 18 | BusyIndicator | [`AetherBusyIndicator`](../packages/aether_ui/lib/src/controls/progress.dart) | Communication / Progress & alerts |
| 19 | InlineAlert | [`AetherInlineAlert`](../packages/aether_ui/lib/src/controls/feedback.dart) | Communication / Progress & alerts |
| 20 | Popconfirm | [`AetherPopconfirm`](../packages/aether_ui/lib/src/overlays/surfaces.dart) | Communication / Confirmations |
| 21 | ProgressBar | [`AetherProgressBar`](../packages/aether_ui/lib/src/controls/progress.dart) | Communication / Progress & alerts |
| 22 | Skeleton | [`AetherSkeleton`](../packages/aether_ui/lib/src/controls/progress.dart) | Communication / Progress & alerts |
| 23 | ToastBanner | [`AetherToastBanner`](../packages/aether_ui/lib/src/controls/feedback.dart) | Communication / Progress & alerts |
| 24 | ToastManager | [`AetherToastManager`](../packages/aether_ui/lib/src/controls/feedback.dart) | Communication / Progress & alerts |
| 25 | Tooltip | [`AetherTooltip`](../packages/aether_ui/lib/src/overlays/surfaces.dart) | Communication / Confirmations |
| 26 | Window | [`AetherWindow`](../packages/aether_ui/lib/src/window/window.dart) | Navigation / Window chrome |
| 27 | TitleBar | [`AetherTitleBar`](../packages/aether_ui/lib/src/window/window.dart) | Navigation / Window chrome |
| 28 | Card | [`AetherCard`](../packages/aether_ui/lib/src/controls/card.dart) | Containment / Panels & layout |
| 29 | Divider | [`AetherDivider`](../packages/aether_ui/lib/src/controls/divider.dart) | Containment / Panels & layout |
| 30 | Expander | [`AetherExpander`](../packages/aether_ui/lib/src/controls/containers.dart) | Containment / Panels & layout |
| 31 | Accordion | [`AetherAccordion`](../packages/aether_ui/lib/src/controls/containers.dart) | Containment / Panels & layout |
| 32 | SettingGroup | [`AetherSettingGroup`](../packages/aether_ui/lib/src/controls/containers.dart) | Selection / Settings & range |
| 33 | SettingRow | [`AetherSettingRow`](../packages/aether_ui/lib/src/controls/containers.dart) | Selection / Settings & range |
| 34 | ListItem | [`AetherListItem`](../packages/aether_ui/lib/src/controls/containers.dart) | Selection / Settings & range |
| 35 | SwipeListItem | [`AetherSwipeListItem`](../packages/aether_ui/lib/src/mobile/lists.dart) | Selection / Gestures & media |
| 36 | Dialog | [`AetherDialog`](../packages/aether_ui/lib/src/overlays/surfaces.dart) | Containment / Dialogs & popovers |
| 37 | Drawer | [`AetherDrawer`](../packages/aether_ui/lib/src/navigation/workspace.dart) | Containment / Panels & layout |
| 38 | BottomSheet | [`AetherBottomSheet`](../packages/aether_ui/lib/src/mobile/sheets.dart) | Containment / Sheets |
| 39 | ActionSheet | [`AetherActionSheet`](../packages/aether_ui/lib/src/mobile/sheets.dart) | Containment / Sheets |
| 40 | Popover | [`AetherPopover`](../packages/aether_ui/lib/src/overlays/surfaces.dart) | Containment / Dialogs & popovers |
| 41 | OverlayHost | [`AetherOverlayHost`](../packages/aether_ui/lib/src/overlays/overlays.dart) | Containment / Dialogs & popovers |
| 42 | SplitView | [`AetherSplitView`](../packages/aether_ui/lib/src/navigation/workspace.dart) | Containment / Panels & layout |
| 43 | ScrollView | [`AetherScrollView`](../packages/aether_ui/lib/src/controls/containers.dart) | Navigation / Pages & scrolling |
| 44 | ScrollBar | [`AetherScrollBar`](../packages/aether_ui/lib/src/controls/containers.dart) | Navigation / Pages & scrolling |
| 45 | ResponsiveGrid | [`AetherResponsiveGrid`](../packages/aether_ui/lib/src/navigation/workspace.dart) | Containment / Panels & layout |
| 46 | Carousel | [`AetherCarousel`](../packages/aether_ui/lib/src/mobile/carousel.dart) | Selection / Gestures & media |
| 47 | PageIndicator | [`AetherPageIndicator`](../packages/aether_ui/lib/src/mobile/carousel.dart) | Selection / Gestures & media |
| 48 | PinchZoomView | [`AetherPinchZoomView`](../packages/aether_ui/lib/src/mobile/zoom.dart) | Selection / Gestures & media |
| 49 | PullToRefresh | [`AetherPullToRefresh`](../packages/aether_ui/lib/src/mobile/lists.dart) | Selection / Gestures & media |
| 50 | EmptyState | [`AetherEmptyState`](../packages/aether_ui/lib/src/controls/feedback.dart) | Communication / Progress & alerts |
| 51 | AppShell | [`AetherAppShell`](../packages/aether_ui/lib/src/navigation/workspace.dart) | Navigation / Workspace shell |
| 52 | NavigationRail | [`AetherNavigationRail`](../packages/aether_ui/lib/src/navigation/destinations.dart) | Navigation / Workspace shell |
| 53 | NavigationBar | [`AetherNavigationBar`](../packages/aether_ui/lib/src/navigation/destinations.dart) | Navigation / Workspace shell |
| 54 | TopAppBar | [`AetherTopAppBar`](../packages/aether_ui/lib/src/navigation/bars.dart) | Navigation / Workspace shell |
| 55 | TabBar | [`AetherTabBar`](../packages/aether_ui/lib/src/navigation/destinations.dart) | Navigation / Workspace shell |
| 56 | TabButton | [`AetherTabButton`](../packages/aether_ui/lib/src/navigation/destinations.dart) | Navigation / Workspace shell |
| 57 | BreadcrumbBar | [`AetherBreadcrumbBar`](../packages/aether_ui/lib/src/navigation/bars.dart) | Navigation / Workspace shell |
| 58 | CommandPalette | [`AetherCommandPalette`](../packages/aether_ui/lib/src/navigation/commands.dart) | Navigation / Workspace shell |
| 59 | PageStack | [`AetherPageStack`](../packages/aether_ui/lib/src/mobile/pages.dart) | Navigation / Pages & scrolling |
| 60 | ListDetailPane | [`AetherListDetailPane`](../packages/aether_ui/lib/src/mobile/pages.dart) | Navigation / Pages & scrolling |
| 61 | DataTable | [`AetherDataTable`](../packages/aether_ui/lib/src/data/table.dart) | Selection / Data & color |
| 62 | TreeView | [`AetherTreeView`](../packages/aether_ui/lib/src/data/tree.dart) | Selection / Data & color |
| 63 | TreeViewDelegate | [`AetherTreeViewDelegate`](../packages/aether_ui/lib/src/data/tree.dart) | Selection / Data & color |
| 64 | CheckBox | [`AetherCheckBox`](../packages/aether_ui/lib/src/controls/choices.dart) | Selection / Mixer & choices |
| 65 | RadioButton | [`AetherRadioButton`](../packages/aether_ui/lib/src/controls/choices.dart) | Selection / Mixer & choices |
| 66 | Switch | [`AetherSwitch`](../packages/aether_ui/lib/src/controls/choices.dart) | Selection / Mixer & choices |
| 67 | Slider | [`AetherSlider`](../packages/aether_ui/lib/src/controls/slider.dart) | Selection / Mixer & choices |
| 68 | RangeSlider | [`AetherRangeSlider`](../packages/aether_ui/lib/src/controls/range.dart) | Selection / Settings & range |
| 69 | Tag | [`AetherTag`](../packages/aether_ui/lib/src/controls/tag.dart) | Selection / Mixer & choices |
| 70 | WheelPicker | [`AetherWheelPicker`](../packages/aether_ui/lib/src/mobile/lists.dart) | Selection / Gestures & media |
| 71 | ColorPicker | [`AetherColorPicker`](../packages/aether_ui/lib/src/pickers/color.dart) | Selection / Data & color |
| 72 | ColorWell | [`AetherColorWell`](../packages/aether_ui/lib/src/pickers/color.dart) | Selection / Data & color |
| 73 | Menu | [`AetherMenu`](../packages/aether_ui/lib/src/overlays/menu.dart) | Selection / Menus & combos |
| 74 | MenuItem | [`AetherMenuItem`](../packages/aether_ui/lib/src/overlays/menu.dart) | Selection / Menus & combos |
| 75 | MenuSectionHeader | [`AetherMenuSectionHeader`](../packages/aether_ui/lib/src/overlays/menu.dart) | Selection / Menus & combos |
| 76 | MenuSeparator | [`AetherMenuSeparator`](../packages/aether_ui/lib/src/overlays/menu.dart) | Selection / Menus & combos |
| 77 | TextField | [`AetherTextField`](../packages/aether_ui/lib/src/controls/text_field.dart) | Text Inputs / Fields & numbers |
| 78 | TextArea | [`AetherTextArea`](../packages/aether_ui/lib/src/controls/forms.dart) | Text Inputs / Fields & numbers |
| 79 | ComboBox | [`AetherComboBox`](../packages/aether_ui/lib/src/overlays/combo.dart) | Selection / Menus & combos |
| 80 | SpinBox | [`AetherSpinBox`](../packages/aether_ui/lib/src/controls/numeric.dart) | Text Inputs / Fields & numbers |
| 81 | DoubleSpinBox | [`AetherDoubleSpinBox`](../packages/aether_ui/lib/src/controls/numeric.dart) | Text Inputs / Fields & numbers |
| 82 | FormField | [`AetherFormField`](../packages/aether_ui/lib/src/controls/forms.dart) | Text Inputs / Fields & numbers |
| 83 | DateTimePicker | [`AetherDateTimePicker`](../packages/aether_ui/lib/src/pickers/date_time.dart) | Text Inputs / Schedule |
| 84 | KeySequenceInput | [`AetherKeySequenceInput`](../packages/aether_ui/lib/src/window/key_sequence.dart) | Text Inputs / Shortcuts & files |
| 85 | Kbd | [`AetherKbd`](../packages/aether_ui/lib/src/controls/forms.dart) | Text Inputs / Fields & numbers |
| 86 | DropZone | [`AetherDropZone`](../packages/aether_ui/lib/src/window/drop_zone.dart) | Text Inputs / Shortcuts & files |

## 基础设施与内部模块

| Qt | Dart / Flutter |
|---|---|
| Theme | [`AetherThemeData`](../packages/aether_ui/lib/src/theme/theme.dart), [`AetherTheme`](../packages/aether_ui/lib/src/theme/theme.dart) |
| ThemeScope | [`AetherThemeScope`](../packages/aether_ui/lib/src/theme/theme.dart) |
| ThemeMetrics | [`AetherMetrics`](../packages/aether_ui/lib/src/tokens/geometry.dart) |
| LayoutMetrics | [`AetherLayoutMetrics`](../packages/aether_ui/lib/src/tokens/geometry.dart) |
| ColorPalette | [`AetherColorPalette`](../packages/aether_ui/lib/src/color/palette.dart) |
| PaletteEngine | [`AetherPaletteEngine`](../packages/aether_ui/lib/src/color/palette_engine.dart) |
| ColorMath | [`AetherColorMath`](../packages/aether_ui/lib/src/color/color_math.dart) |
| Enums | [`AetherDensity`](../packages/aether_ui/lib/src/tokens/geometry.dart), [`AetherTypeRole`](../packages/aether_ui/lib/src/tokens/typography.dart), [`AetherTone`](../packages/aether_ui/lib/src/controls/controls.dart) |
| FontRegistry | [`AetherTypography`](../packages/aether_ui/lib/src/tokens/typography.dart) |
| IconCodepoints | [`AetherIcons`](../packages/aether_ui/lib/src/foundation/icons.dart) |
| SpringSolver | [`AetherSpringSimulation`](../packages/aether_ui/lib/src/motion/simulation.dart) |
| SpringBehavior | [`AetherSpringController`](../packages/aether_ui/lib/src/motion/controller.dart) |
| SpringTickDriver | [`AetherMotionScheduler`](../packages/aether_ui/lib/src/motion/controller.dart) |
| ViewportActivity | [`AetherViewportActivity`](../packages/aether_ui/lib/src/motion/viewport_activity.dart) |
| InputModality | [`AetherInputModalityController`](../packages/aether_ui/lib/src/input/modality_controller.dart) |
| Haptics | [`AetherHaptics`](../packages/aether_ui/lib/src/input/haptics.dart) |
| WindowChrome | [`AetherWindowController`](../packages/aether_window/lib/aether_window.dart) + [Win32](../packages/aether_window/windows) |
| ExpressiveShapePainter | [`AetherShapeGeometry`](../packages/aether_ui/lib/src/rendering/shape_geometry.dart), [`AetherShapePainter`](../packages/aether_ui/lib/src/rendering/shape_painter.dart) |
| LinearProgressPainter | [`AetherLinearProgressPainter`](../packages/aether_ui/lib/src/controls/progress.dart) |
| CircularProgressPainter | [`AetherCircularProgressPainter`](../packages/aether_ui/lib/src/controls/progress.dart) |
| CommandModel | [`AetherCommandModel`](../packages/aether_ui/lib/src/navigation/commands.dart) |
| DoubleSpinHelper | [`AetherNumericParser`](../packages/aether_ui/lib/src/controls/numeric.dart) |
| KeySequenceCapture | [`AetherKeySequenceCapture`](../packages/aether_ui/lib/src/window/key_sequence.dart) |
| SortFilterProxyModel | [`AetherSortFilterModel`](../packages/aether_ui/lib/src/data/table.dart) |
| StandardTreeModel | [`AetherTreeModel`](../packages/aether_ui/lib/src/data/tree.dart) |
| ToastQueueModel | [`AetherToastQueue`](../packages/aether_ui/lib/src/controls/feedback.dart) |
| SoftwareShadowFallback | [`AetherShadowFallbackPainter`](../packages/aether_ui/lib/src/core/elevation_shadow.dart) |
