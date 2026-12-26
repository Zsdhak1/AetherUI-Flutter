import 'package:aether_ui/aether_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'sections.dart';

class FormsFeedbackPage extends StatefulWidget {
  const FormsFeedbackPage({super.key, required this.section});
  final GallerySection section;
  @override
  State<FormsFeedbackPage> createState() => _PageState();
}

class _PageState extends State<FormsFeedbackPage> {
  final drawer = AetherOverlayController();
  int progress = 64;
  double gain = 12.5;
  RangeValues range = const RangeValues(24, 76);
  bool expanded = true, alert = true, wavy = true, multi = false;
  final form = GlobalKey<FormState>();
  int selected = 0;
  void toast(String text) =>
      AetherToastManager.of(context)
          .show(text, tone: AetherFeedbackTone.success, actionLabel: 'OK');
  @override
  Widget build(BuildContext context) {
    final c = AetherTheme.colorsOf(context);
    Widget section(AetherIconName icon, String title, List<Widget> contents) =>
        AetherCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Row(
                spacing: 10,
                children: [
                  AetherIcon(icon, color: c.primary, size: 21),
                  Expanded(
                    child: AetherText(
                      title,
                      role: AetherTypeRole.titleMedium,
                      emphasized: true,
                    ),
                  ),
                ],
              ),
              ...contents,
            ],
          ),
        );
    final inputs = section(AetherIcons.tune, 'Numeric inputs', [
      AetherTextField(hintText: 'Project title', clearable: true),
      LayoutBuilder(
        builder: (_, box) {
          final fields = [
            AetherSpinBox(
              value: progress,
              suffix: '%',
              stepSize: 2,
              onChanged: (v) => setState(() => progress = v),
            ),
            AetherDoubleSpinBox(
              value: gain,
              prefix: 'Gain',
              onChanged: (v) => setState(() => gain = v),
            ),
          ];
          return box.maxWidth < 440
              ? Column(spacing: 12, children: fields)
              : Row(
                  spacing: 16,
                  children: fields.map((v) => Expanded(child: v)).toList(),
                );
        },
      ),
      AetherText(
        'Drag Gain or enter an expression like 12.5 * 2 + 1.',
        color: c.onSurfaceVariant,
        role: AetherTypeRole.bodySmall,
      ),
      const SizedBox(height: 4),
      AetherRangeSlider(
        values: range,
        max: 100,
        minSpan: 3,
        alwaysShowBubble: true,
        onChanged: (v) => setState(() => range = v),
      ),
      Form(
        key: form,
        child: AetherFormField<String>(
          label: 'Release notes',
          requiredIndicator: true,
          helper: 'Add a note before saving.',
          validator: (v) =>
              (v ?? '').trim().isEmpty ? 'Enter a release note.' : null,
          builder: (field) => AetherTextArea(
            hintText: 'What changed?',
            autoGrow: true,
            minLines: 2,
            maxLength: 180,
            invalid: field.hasError,
            onChanged: field.didChange,
          ),
        ),
      ),
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 8,
        children: [
          AetherSplitButton(
            label: 'Save',
            onPressed: () {
              if (form.currentState!.validate()) toast('Notes saved');
            },
            items: [
              AetherMenuItem(
                'Save draft',
                icon: AetherIcons.save,
                onPressed: () => toast('Draft saved'),
              ),
              AetherMenuItem(
                'Export copy',
                icon: AetherIcons.download,
                onPressed: () => toast('Export ready'),
              ),
            ],
          ),
          const AetherKbd('Ctrl+Shift+K'),
        ],
      ),
    ]);
    final feedback = section(AetherIcons.monitorHeart, 'Progress & feedback', [
      Wrap(
        spacing: 12,
        children: [
          AetherBadge(count: progress),
          AetherButton(
            label: 'Advance',
            onPressed: () => setState(() => progress = (progress + 10) % 101),
          ),
        ],
      ),
      AetherSwitch(
        value: wavy,
        label: 'Wave',
        onChanged: (v) => setState(() => wavy = v),
      ),
      AetherEmptyState(
        title: 'No pending exports',
        description: 'Finished tracks appear in the library.',
      ),
      Row(
        spacing: 16,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                AetherProgressBar(value: progress / 100, wavy: wavy),
                const AetherProgressBar(),
              ],
            ),
          ),
          AetherText('$progress%', tabularFigures: true),
          const AetherBusyIndicator(size: 36),
          const AetherBusyIndicator(size: 28, morphing: false),
        ],
      ),
      const Row(
        spacing: 14,
        children: [
          AetherSkeleton(shape: AetherSkeletonShape.circle, height: 40),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                AetherSkeleton(
                  shape: AetherSkeletonShape.text,
                  width: double.infinity,
                  height: 12,
                ),
                AetherSkeleton(width: 110, height: 10),
              ],
            ),
          ),
        ],
      ),
      if (alert)
        AetherInlineAlert(
          title: 'Preview ready',
          message: 'Changes stay in this demo.',
          onClose: () => setState(() => alert = false),
        ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final tone in AetherFeedbackTone.values)
            AetherButton(
              label: tone.name,
              variant: AetherButtonVariant.tonal,
              tone: [
                AetherTone.primary,
                AetherTone.success,
                AetherTone.warning,
                AetherTone.danger,
              ][tone.index],
              onPressed: () {
                setState(() => alert = true);
                AetherToastManager.of(context).show(
                  [
                    'Preview updated',
                    'Changes saved',
                    'Storage nearly full',
                    'Sync failed',
                  ][tone.index],
                  tone: tone,
                  actionLabel: 'OK',
                );
              },
            ),
        ],
      ),
    ]);
    final settings = section(AetherIcons.settings, 'Settings & disclosure', [
      AetherSettingGroup(
        children: [
          AetherSettingRow(
            icon: AetherIcons.autoAwesome,
            title: 'Wavy progress',
            subtitle: 'Animate the active track',
            trailing: AetherSwitch(
              value: wavy,
              onChanged: (v) => setState(() => wavy = v),
            ),
          ),
          AetherSettingRow(
            icon: AetherIcons.layers,
            title: 'Allow multiple panels',
            trailing: AetherSwitch(
              value: multi,
              onChanged: (v) => setState(() => multi = v),
            ),
          ),
        ],
      ),
      AetherAccordion(
        multiple: multi,
        children: [
          AetherExpander(
            title: 'Recent projects',
            child: SizedBox(
              height: 116,
              child: AetherScrollView(
                child: Column(
                  children: [
                    for (int i = 0; i < 7; i++)
                      AetherListItem(
                        title: 'Project ${i + 1}',
                        selected: selected == i,
                        onPressed: () => setState(() => selected = i),
                      ),
                  ],
                ),
              ),
            ),
          ),
          AetherExpander(
            title: 'Archived projects',
            child: AetherEmptyState(
              title: 'No archived projects',
              description: 'Archived items appear here.',
              primaryAction: AetherButton(
                label: 'New project',
                onPressed: () => toast('Project created'),
              ),
            ),
          ),
        ],
      ),
    ]);
    final actions = section(AetherIcons.bolt, 'Floating actions', [
      AetherToolBar(
        actions: [
          for (final label in ['Create', 'Import', 'Export', 'Share'])
            AetherMenuItem(label, onPressed: () => toast(label)),
        ],
      ),
      AetherSplitButton(
        label: 'Save',
        onPressed: () => toast('Saved'),
        items: [
          AetherMenuItem('Save copy', onPressed: () => toast('Copy saved')),
        ],
      ),
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          AetherFab(
            icon: AetherIcons.star,
            size: AetherControlSize.small,
            onPressed: () => toast('Starred'),
          ),
          AetherExtendedFab(
            icon: AetherIcons.edit,
            label: 'Compose',
            expanded: expanded,
            onPressed: () => setState(() => expanded = !expanded),
          ),
          AetherFabMenu(
            items: [
              for (final (title, icon) in [
                ('New file', AetherIcons.description),
                ('New folder', AetherIcons.folder),
                ('Upload', AetherIcons.upload),
              ])
                AetherFabMenuItem(
                  title,
                  icon: icon,
                  onPressed: () => toast(title),
                ),
            ],
          ),
        ],
      ),
      AetherText(
        'Tap Compose to collapse it. Open + for more actions.',
        role: AetherTypeRole.bodySmall,
        color: c.onSurfaceVariant,
      ),
    ]);
    switch (widget.section) {
      case GallerySection.floating:
        return actions;
      case GallerySection.fields:
        return inputs;
      case GallerySection.settings:
        return Column(spacing: 16, children: [settings, inputs]);
      case GallerySection.panels:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            AetherDrawer(
              controller: drawer,
              drawer: Center(
                child: AetherButton(
                  label: 'Close drawer',
                  onPressed: drawer.close,
                ),
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: AetherButton(
                  label: 'Open drawer',
                  onPressed: drawer.open,
                ),
              ),
            ),
            AetherResponsiveGrid(
              children: [
                for (final label in ['Design', 'Review', 'Publish'])
                  AetherCard(
                    onPressed: () => toast(label),
                    child: AetherText(label),
                  ),
              ],
            ),
            SizedBox(
              height: 128,
              child: AetherSplitView(
                panes: [
                  for (final label in ['Sources', 'Preview'])
                    AetherSplitPane(
                      minExtent: 96,
                      child: AetherCard(child: Center(child: Text(label))),
                    ),
                ],
              ),
            ),
            settings,
          ],
        );
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [feedback, inputs],
        );
    }
  }
}
