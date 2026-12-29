import 'dart:math' as math;
import 'dart:ui';

import 'detection.dart';

/// Maps between camera pixels and a letterboxed model input.
class LetterboxTransform {
  LetterboxTransform({
    required this.sourceWidth,
    required this.sourceHeight,
    required this.inputWidth,
    required this.inputHeight,
  })  : scale = math.min(
            inputWidth / sourceWidth, inputHeight / sourceHeight),
        assert(sourceWidth > 0 && sourceHeight > 0);

  final int sourceWidth;
  final int sourceHeight;
  final int inputWidth;
  final int inputHeight;
  final double scale;

  double get padX => (inputWidth - sourceWidth * scale) / 2;
  double get padY => (inputHeight - sourceHeight * scale) / 2;

  /// Model-input pixels back to camera pixels, clamped to the image.
  Rect toSource(Rect r) {
    double x(double v) =>
        ((v - padX) / scale).clamp(0.0, sourceWidth.toDouble());
    double y(double v) =>
        ((v - padY) / scale).clamp(0.0, sourceHeight.toDouble());
    return Rect.fromLTRB(x(r.left), y(r.top), x(r.right), y(r.bottom));
  }
}

double intersectionOverUnion(Rect a, Rect b) {
  final i = a.intersect(b);
  if (i.width <= 0 || i.height <= 0) return 0;
  final overlap = i.width * i.height;
  return overlap / (a.width * a.height + b.width * b.height - overlap);
}

/// Per-class non-maximum suppression. Crop and weed boxes never suppress
/// each other, so a crop next to a weed stays visible.
List<Detection> nonMaxSuppression(List<Detection> input, double iouThreshold) {
  final sorted = [...input]
    ..sort((a, b) => b.confidence.compareTo(a.confidence));
  final kept = <Detection>[];
  for (final d in sorted) {
    final duplicate = kept.any((k) =>
        k.classId == d.classId &&
        intersectionOverUnion(k.box, d.box) > iouThreshold);
    if (!duplicate) kept.add(d);
  }
  return kept;
}
