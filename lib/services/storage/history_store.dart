import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

enum HistoryCategory { connection, mode, command, detection, warning, stop }

@immutable
class HistoryEntry {
  const HistoryEntry({
    required this.time,
    required this.category,
    required this.source,
    required this.message,
    this.status = '',
  });

  final DateTime time;
  final HistoryCategory category;

  /// Who observed it: app, camera, controller or ai.
  final String source;
  final String message;
  final String status;

  Map<String, Object?> toJson() => {
        'v': 1,
        'time': time.toUtc().toIso8601String(),
        'category': category.name,
        'source': source,
        'message': message,
        'status': status,
      };

  static HistoryEntry? tryParse(String line) {
    try {
      final j = jsonDecode(line);
      if (j is! Map<String, Object?> || j['v'] != 1) return null;
      return HistoryEntry(
        time: DateTime.parse(j['time']! as String).toLocal(),
        category: HistoryCategory.values.byName(j['category']! as String),
        source: j['source']! as String,
        message: j['message']! as String,
        status: j['status'] as String? ?? '',
      );
    } catch (_) {
      return null; // A damaged line must not break the whole log.
    }
  }
}

/// Bounded event log, one JSON object per line. Stores no images or video.
class HistoryStore extends ChangeNotifier {
  HistoryStore(this._file, {this.maxEntries = 1000});

  final File? _file;
  final int maxEntries;
  final List<HistoryEntry> _entries = [];
  Future<void> _writes = Future<void>.value();
  int _linesOnDisk = 0;

  String? _lastError;
  String? get lastError => _lastError;

  /// Newest first.
  List<HistoryEntry> get entries => List.unmodifiable(_entries.reversed);

  Future<void> load() async {
    final file = _file;
    if (file == null || !await file.exists()) return;
    try {
      final lines = await file.readAsLines();
      _linesOnDisk = lines.length;
      _entries
        ..clear()
        ..addAll(lines.map(HistoryEntry.tryParse).whereType<HistoryEntry>());
      _trim();
    } on FileSystemException catch (e) {
      _lastError = 'Could not read history: ${e.message}';
    }
    notifyListeners();
  }

  void add(
    HistoryCategory category,
    String source,
    String message, {
    String status = '',
  }) {
    final entry = HistoryEntry(
      time: DateTime.now(),
      category: category,
      source: source,
      message: message,
      status: status,
    );
    _entries.add(entry);
    _trim();
    notifyListeners();

    final file = _file;
    if (file == null) return;
    _queue(() async {
      if (_linesOnDisk >= maxEntries * 2) {
        await _rewrite(file);
      } else {
        await file.writeAsString('${jsonEncode(entry.toJson())}\n',
            mode: FileMode.append);
        _linesOnDisk++;
      }
    });
  }

  Future<void> clear() {
    _entries.clear();
    notifyListeners();
    final file = _file;
    if (file != null) _queue(() => _rewrite(file));
    return _writes;
  }

  /// Resolves once pending writes are done.
  Future<void> flush() => _writes;

  Future<void> _rewrite(File file) async {
    await file.writeAsString(
        _entries.map((e) => '${jsonEncode(e.toJson())}\n').join());
    _linesOnDisk = _entries.length;
  }

  void _queue(Future<void> Function() job) {
    _writes = _writes.then((_) => job()).catchError((Object e) {
      _lastError = 'Could not save history: $e';
    });
  }

  void _trim() {
    if (_entries.length > maxEntries) {
      _entries.removeRange(0, _entries.length - maxEntries);
    }
  }
}
