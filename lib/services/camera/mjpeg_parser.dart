import 'dart:typed_data';

/// Incremental parser for a multipart/x-mixed-replace JPEG stream.
/// Uses Content-Length when the server sends it, else scans for the boundary.
class MjpegParser {
  MjpegParser(String boundary, {this.maxBufferBytes = 2 * 1024 * 1024})
      : _delimiter = Uint8List.fromList(
            (boundary.startsWith('--') ? boundary : '--$boundary').codeUnits);

  final Uint8List _delimiter;
  final int maxBufferBytes;
  final List<int> _buffer = [];

  static final List<int> _headerEnd = '\r\n\r\n'.codeUnits;

  /// Returns the boundary from a Content-Type value, or null.
  static String? boundaryFrom(String? contentType) {
    if (contentType == null) return null;
    final match = RegExp(r'boundary="?([^";]+)"?', caseSensitive: false)
        .firstMatch(contentType);
    return match?.group(1)?.trim();
  }

  /// Feeds bytes and returns every complete JPEG found.
  List<Uint8List> add(List<int> chunk) {
    _buffer.addAll(chunk);
    final frames = <Uint8List>[];
    while (true) {
      final start = _indexOf(_delimiter, 0);
      if (start < 0) break;
      final headerEnd = _indexOf(_headerEnd, start + _delimiter.length);
      if (headerEnd < 0) break;
      final headers = String.fromCharCodes(
          _buffer.sublist(start + _delimiter.length, headerEnd));
      final bodyStart = headerEnd + _headerEnd.length;
      final declared =
          RegExp(r'content-length:\s*(\d+)', caseSensitive: false)
              .firstMatch(headers);

      int bodyEnd;
      if (declared != null) {
        final length = int.tryParse(declared.group(1)!) ?? -1;
        if (length < 0 || length > maxBufferBytes) {
          _buffer.removeRange(0, bodyStart);
          continue;
        }
        bodyEnd = bodyStart + length;
        if (_buffer.length < bodyEnd) break;
      } else {
        bodyEnd = _indexOf(_delimiter, bodyStart);
        if (bodyEnd < 0) break;
      }

      var trimmed = bodyEnd;
      while (trimmed > bodyStart &&
          (_buffer[trimmed - 1] == 10 || _buffer[trimmed - 1] == 13)) {
        trimmed--;
      }
      if (trimmed - bodyStart > 2 &&
          _buffer[bodyStart] == 0xFF &&
          _buffer[bodyStart + 1] == 0xD8) {
        frames.add(Uint8List.fromList(_buffer.sublist(bodyStart, trimmed)));
      }
      _buffer.removeRange(0, bodyEnd);
    }
    if (_buffer.length > maxBufferBytes) _buffer.clear();
    return frames;
  }

  int _indexOf(List<int> pattern, int from) {
    final last = _buffer.length - pattern.length;
    for (var i = from; i <= last; i++) {
      if (_matchesAt(pattern, i)) return i;
    }
    return -1;
  }

  bool _matchesAt(List<int> pattern, int start) {
    for (var j = 0; j < pattern.length; j++) {
      if (_buffer[start + j] != pattern[j]) return false;
    }
    return true;
  }
}
