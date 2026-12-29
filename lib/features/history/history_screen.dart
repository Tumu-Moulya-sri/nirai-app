import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../core/status.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/storage/history_store.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  HistoryCategory? _filter;

  @override
  Widget build(BuildContext context) {
    final history = AppScope.of(context).history;
    return ListenableBuilder(
      listenable: history,
      builder: (context, _) {
        final entries = history.entries
            .where((e) => _filter == null || e.category == _filter)
            .take(200)
            .toList();
        final error = history.lastError;
        return AppPage(
          title: 'History',
          subtitle: 'Events observed by this phone',
          actions: [
            RoundIconButton(
              icon: Icons.delete_outline,
              tooltip: 'Clear history',
              onPressed: () => _clear(history),
            ),
          ],
          children: [
            if (error != null) NoticeBanner(error, color: AppColors.red),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('all'),
                  selected: _filter == null,
                  onSelected: (_) => setState(() => _filter = null),
                ),
                for (final c in HistoryCategory.values)
                  ChoiceChip(
                    label: Text(c.name),
                    selected: _filter == c,
                    onSelected: (_) => setState(() => _filter = c),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (entries.isEmpty) const SoftCard(child: Text('No events yet.')),
            for (final e in entries)
              InfoTile(
                icon: _icon(e.category),
                accent: e.category == HistoryCategory.warning ||
                        e.category == HistoryCategory.stop
                    ? AppColors.red
                    : AppColors.green,
                title: e.message,
                detail: '${e.time.day}/${e.time.month} ${clockText(e.time)}'
                    ' · ${e.source}${e.status.isEmpty ? '' : ' · ${e.status}'}',
              ),
          ],
        );
      },
    );
  }

  IconData _icon(HistoryCategory c) => switch (c) {
        HistoryCategory.connection => Icons.wifi,
        HistoryCategory.mode => Icons.swap_horiz,
        HistoryCategory.command => Icons.send_outlined,
        HistoryCategory.detection => Icons.grass,
        HistoryCategory.warning => Icons.warning_amber,
        HistoryCategory.stop => Icons.stop_circle_outlined,
      };

  Future<void> _clear(HistoryStore history) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text('This permanently deletes the saved events.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok ?? false) await history.clear();
  }
}
