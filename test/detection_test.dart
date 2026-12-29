import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nirai_mobile/services/inference/detection.dart';
import 'package:nirai_mobile/services/inference/postprocess.dart';

Map<String, Object?> record({List<int> box = const [120, 80, 240, 200]}) => {
      'frame_id': 'frame-1',
      'image_width': 1280,
      'image_height': 720,
      'coordinate_space': 'original_image_pixels',
      'detections': [
        {
          'class_id': 1,
          'class_name': 'weed',
          'confidence': 0.9,
          'bbox_xyxy': box,
        }
      ],
    };

Detection at(int classId, double x, double confidence) => Detection(
      classId: classId,
      className: classId == 0 ? 'crop' : 'weed',
      confidence: confidence,
      box: Rect.fromLTWH(x, 0, 100, 100),
    );

void main() {
  test('parses a valid record', () {
    final r = DetectionResult.fromJson(record());
    expect(r.detections.single.box, const Rect.fromLTRB(120, 80, 240, 200));
  });

  test('rejects boxes outside the image and wrong coordinate space', () {
    expect(() => DetectionResult.fromJson(record(box: [0, 0, 2000, 10])),
        throwsFormatException);
    expect(
        () => DetectionResult.fromJson(
            {...record(), 'coordinate_space': 'normalized'}),
        throwsFormatException);
  });

  test('letterbox maps model pixels back to camera pixels', () {
    // 640x480 into 640x640 leaves 80 px of padding above and below.
    final t = LetterboxTransform(
        sourceWidth: 640,
        sourceHeight: 480,
        inputWidth: 640,
        inputHeight: 640);
    expect(t.toSource(const Rect.fromLTRB(0, 80, 640, 560)),
        const Rect.fromLTRB(0, 0, 640, 480));
  });

  test('NMS removes same-class duplicates but keeps a crop beside a weed', () {
    final kept = nonMaxSuppression(
        [at(1, 0, 0.6), at(1, 5, 0.9), at(0, 5, 0.8)], 0.5);
    expect(kept.map((d) => d.confidence), [0.9, 0.8]);
  });
}
