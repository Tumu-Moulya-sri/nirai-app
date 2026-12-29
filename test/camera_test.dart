import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nirai_mobile/services/camera/jpeg_size.dart';
import 'package:nirai_mobile/services/camera/mjpeg_parser.dart';

/// Minimal JPEG header: SOI, SOF0 (height 480, width 640), EOI.
final jpeg = <int>[
  0xFF, 0xD8, 0xFF, 0xC0, 0x00, 0x0B, 0x08, 0x01, 0xE0, 0x02, 0x80, //
  0x01, 0x01, 0x11, 0x00, 0xFF, 0xD9,
];

List<int> part({bool length = true}) => [
      ...'--frame\r\nContent-Type: image/jpeg\r\n'.codeUnits,
      if (length) ...'Content-Length: ${jpeg.length}\r\n'.codeUnits,
      ...'\r\n'.codeUnits,
      ...jpeg,
      ...'\r\n'.codeUnits,
    ];

void main() {
  test('reads the boundary from the content type', () {
    expect(
        MjpegParser.boundaryFrom('multipart/x-mixed-replace; boundary=frame'),
        'frame');
    expect(MjpegParser.boundaryFrom('image/jpeg'), isNull);
  });

  test('handles a frame split into single bytes', () {
    final parser = MjpegParser('frame');
    final frames = [for (final byte in part()) ...parser.add([byte])];
    expect(frames, hasLength(1));
    expect(frames.single, jpeg);
  });

  test('works without Content-Length', () {
    final parser = MjpegParser('frame');
    final frames = parser.add([...part(length: false), ...part(length: false)]);
    expect(frames, hasLength(1));
    expect(frames.single, jpeg);
  });

  test('drops unbounded garbage', () {
    final parser = MjpegParser('frame', maxBufferBytes: 64);
    expect(parser.add(List.filled(200, 7)), isEmpty);
    expect(parser.add(part()), hasLength(1));
  });

  test('reads JPEG dimensions', () {
    expect(readJpegSize(Uint8List.fromList(jpeg)), (width: 640, height: 480));
    expect(readJpegSize(Uint8List.fromList([1, 2, 3, 4])), isNull);
  });
}
