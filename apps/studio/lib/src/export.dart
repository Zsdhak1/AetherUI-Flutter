import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:aether_designer/aether_designer.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:material_ui/material_ui.dart';

/// Limit raster memory. The largest supported authored page fits at 1x.
const maxExportPixels = 24000000;

Size pngSize(Sheet page, double scale) {
  if (!scale.isFinite || scale <= 0) invalid('PNG 缩放比例无效');
  final width = (page.width * scale).ceil();
  final height = (page.height * scale).ceil();
  if (width < 1 ||
      height < 1 ||
      width > 8192 ||
      height > 8192 ||
      width * height > maxExportPixels) {
    invalid('PNG 导出尺寸过大，请选择较小倍率（最大 2400 万像素）');
  }
  return Size(width.toDouble(), height.toDouble());
}

/// Render the document page, not the editor viewport. A one-pixel clipped
/// overlay guarantees the full-size boundary is laid out and painted even
/// when the canvas is panned offscreen. Its ancestor clip/opacity is not
/// included in the boundary's rasterization.
Future<Uint8List> captureDesignPage(
  BuildContext context,
  Design design,
  Sheet page,
  double scale,
) async {
  pngSize(page, scale);
  final images = <String, ImageProvider>{};
  final assets = <String, ImageProvider>{};
  final pinned = <(ImageStream, ImageStreamListener)>[];
  var decodedPixels = 0;
  try {
    Future<void> preloadLayer(Layer layer, String key) async {
      if (layer.hidden || layer.type != 'image' || layer.s('asset').isEmpty) {
        return;
      }
      if (!context.mounted) invalid('画布不可用');
      final encoded = layer.s('asset');
      final existing = assets[encoded];
      if (existing != null) {
        images[key] = existing;
        return;
      }
      final provider = MemoryImage(base64Decode(encoded));
      final stream = provider.resolve(createLocalImageConfiguration(context));
      final ready = Completer<void>();
      final listener = ImageStreamListener(
        (info, _) {
          try {
            if (!ready.isCompleted) {
              decodedPixels += info.image.width * info.image.height;
              if (decodedPixels > 48000000) {
                ready.completeError(StateError('页面嵌入图片过大，PNG 未导出'));
              } else {
                ready.complete();
              }
            }
          } finally {
            info.dispose();
          }
        },
        onError: (error, stack) {
          if (!ready.isCompleted) {
            ready.completeError(StateError('图片 ${layer.name} 无法解码，PNG 未导出'));
          }
        },
      );
      pinned.add((stream, listener));
      stream.addListener(listener);
      await ready.future.timeout(const Duration(seconds: 15));
      assets[encoded] = provider;
      images[key] = provider;
    }

    Future<void> walkLayers(
      List<Layer> layers,
      String prefix,
      int depth,
    ) async {
      if (depth > 8) return;
      for (final layer in layers) {
        if (layer.hidden) continue;
        final key = '$prefix${layer.id}';
        if (layer.type == 'image') {
          await preloadLayer(layer, key);
        } else if (layer.type == 'instance') {
          final slots = resolveInstanceLayers(design, layer);
          await walkLayers(slots, '$key:', depth + 1);
        }
      }
    }

    await walkLayers(page.layers, '', 0);
    if (!context.mounted) invalid('画布不可用');
    return await _rasterPage(context, design, page, scale, images);
  } finally {
    for (final (stream, listener) in pinned) {
      stream.removeListener(listener);
    }
  }
}

Future<Uint8List> _rasterPage(
  BuildContext context,
  Design design,
  Sheet page,
  double scale,
  Map<String, ImageProvider> images,
) async {
  if (!context.mounted) invalid('画布不可用');
  final overlay = Overlay.of(context, rootOverlay: true);
  final key = GlobalKey();
  final entry = OverlayEntry(
    builder: (_) => Positioned(
      left: 0,
      top: 0,
      width: 1,
      height: 1,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Opacity(
            opacity: .01,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: page.width,
                maxWidth: page.width,
                minHeight: page.height,
                maxHeight: page.height,
                child: RepaintBoundary(
                  key: key,
                  child: TickerMode(
                    enabled: false,
                    child: DesignSurface(
                      design: design,
                      page: page,
                      preloadedImages: images,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
  try {
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
    // Give image widgets a second frame to consume the pinned providers.
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
    final boundary = key.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary || !boundary.hasSize) {
      invalid('画布不可用');
    }
    final img = await boundary.toImage(pixelRatio: scale);
    try {
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) invalid('PNG 编码失败');
      return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
    } finally {
      img.dispose();
    }
  } finally {
    entry.remove();
    entry.dispose();
  }
}

String exportPageName(Sheet page, int index) {
  final clean = page.name
      .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_')
      .trim()
      .replaceFirst(RegExp(r'[. ]+$'), '');
  final name = String.fromCharCodes(clean.runes.take(64));
  return '${(index + 1).toString().padLeft(3, '0')}-${name.isEmpty ? '页面' : name}.png';
}

/// A fresh directory prevents overwriting any existing exports.
Directory createPngExportDirectory(String parent) =>
    Directory(parent).createTempSync('AetherStudio-PNG-');
