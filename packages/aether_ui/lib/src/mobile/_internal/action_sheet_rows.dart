import 'package:material_ui/material_ui.dart';

import '../../../aether_ui.dart';
import 'sheet_route.dart';

class MobileActionSheetItemList extends StatelessWidget {
  const MobileActionSheetItemList({
    super.key,
    required this.config,
    required this.colors,
    required this.anyIcon,
    required this.hairline,
    required this.rowHeightAt,
  });

  final ActionSheetConfig config;
  final AetherColorPalette colors;
  final bool anyIcon;
  final double hairline;
  final double Function(int index) rowHeightAt;

  @override
  Widget build(BuildContext context) {
    final a = config;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < a.items.length; i++)
          Builder(
            builder: (_) {
              final item = a.items[i];
              final fg = item.disabled
                  ? colors.onSurfaceVariant
                  : item.destructive
                  ? colors.danger
                  : colors.onSurface;
              return Semantics(
                button: true,
                enabled: !item.disabled,
                child: SizedBox(
                  height: rowHeightAt(i),
                  child: Opacity(
                    opacity: item.disabled ? .45 : 1,
                    child: Stack(
                      children: [
                        Padding(
                          padding: EdgeInsets.only(
                            left: anyIcon ? 14 : 18,
                            right: 16,
                          ),
                          child: Row(
                            spacing: 12,
                            children: [
                              if (item.icon != null)
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: item.destructive
                                        ? colors.dangerContainer
                                        : colors.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Center(
                                    child: AetherIcon(
                                      item.icon!,
                                      size: 18,
                                      color: item.destructive
                                          ? colors.onDangerContainer
                                          : colors.onSurface,
                                    ),
                                  ),
                                )
                              else if (anyIcon)
                                const SizedBox(width: 32, height: 32),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: anyIcon
                                      ? CrossAxisAlignment.start
                                      : CrossAxisAlignment.center,
                                  spacing: 1,
                                  children: [
                                    Text(
                                      item.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(color: fg),
                                    ),
                                    if (item.subtitle != null)
                                      Text(
                                        item.subtitle!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: colors.onSurfaceVariant,
                                            ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (i < a.items.length - 1)
                          Positioned(
                            left: anyIcon ? 58 : 16,
                            right: 16,
                            bottom: 0,
                            height: hairline,
                            child: ColoredBox(color: colors.outlineVariant),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
