import 'dart:ui';

import 'package:flutter/foundation.dart';

@immutable
class Detection {
  const Detection({
    required this.classId,
    required this.className,
    required this.confidence,
    required this.box,
  });

  final int classId;
  final String className;
  final double confidence;

  /// Pixels of the original camera frame.
  final Rect box;
}

/// Follows the detection record in the Person 1 guide (not yet frozen).
@immutable
class DetectionResult {
  const DetectionResult({
    required this.frameId,
    required this.imageWidth,
    required this.imageHeight,
    required this.detections,
  });

  final String frameId;
  final int imageWidth;
  final int imageHeight;
  final List<Detection> detections;

  /// Throws [FormatException] on anything malformed. Nothing is guessed.
  factory DetectionResult.fromJson(Map<String, Object?> json) {
    Never bad(String why) => throw FormatException('Bad detection: $why');

    final frameId = json['frame_id'];
    final width = json['image_width'];
    final height = json['image_height'];
    final list = json['detections'];
    if (frameId is! String || frameId.isEmpty) bad('frame_id');
    if (width is! int || width <= 0) bad('image_width');
    if (height is! int || height <= 0) bad('image_height');
    if (json['coordinate_space'] != 'original_image_pixels') {
      bad('coordinate_space');
    }
    if (list is! List) bad('detections');

    final detections = <Detection>[];
    for (final item in list) {
      if (item is! Map) bad('entry');
      final id = item['class_id'];
      final name = item['class_name'];
      final conf = item['confidence'];
      final b = item['bbox_xyxy'];
      if (id is! int) bad('class_id');
      if (name is! String || name.isEmpty) bad('class_name');
      if (conf is! num || conf < 0 || conf > 1) bad('confidence');
      if (b is! List || b.length != 4 || b.any((v) => v is! num)) bad('bbox');
      final v = b.map((e) => (e as num).toDouble()).toList();
      if (v[0] < 0 || v[1] < 0 || v[2] > width || v[3] > height ||
          v[2] <= v[0] || v[3] <= v[1]) {
        bad('bbox outside image');
      }
      detections.add(Detection(
        classId: id,
        className: name,
        confidence: conf.toDouble(),
        box: Rect.fromLTRB(v[0], v[1], v[2], v[3]),
      ));
    }
    return DetectionResult(
      frameId: frameId,
      imageWidth: width,
      imageHeight: height,
      detections: detections,
    );
  }
}
