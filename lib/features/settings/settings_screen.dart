import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/robot_connection/robot_protocol.dart';
import '../../services/storage/settings_store.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _form = GlobalKey<FormState>();
  final Map<String, TextEditingController> _fields = {};
  double? _confidence;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final v = AppScope.of(context).settings.value;
    v.toJson().forEach((key, value) {
      if (key != 'confidenceOverride' && key != 'speedPercent') {
        _fields[key] = TextEditingController(text: '$value');
      }
    });
    _confidence = v.confidenceOverride;
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _url(String key, String label, String scheme) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: _fields[key],
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: InputDecoration(
              labelText: label, hintText: '$scheme://address:port/path'),
          validator: (value) {
            final text = value?.trim() ?? '';
            if (text.isEmpty) return null;
            final uri = Uri.tryParse(text);
            final ok = uri != null &&
                uri.scheme.startsWith(scheme) &&
                uri.host.isNotEmpty;
            return ok ? null : 'Must be a $scheme:// address';
          },
        ),
      );

  Widget _number(String key, String label, int min, int max) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: _fields[key],
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: '$label (ms)'),
          validator: (value) {
            final n = int.tryParse(value?.trim() ?? '');
            return n != null && n >= min && n <= max
                ? null
                : 'Enter $min to $max';
          },
        ),
      );

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final s = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final json = <String, Object?>{
      for (final e in _fields.entries)
        e.key: e.key.endsWith('Url')
            ? e.value.text.trim()
            : int.parse(e.value.text.trim()),
      'speedPercent': s.settings.value.speedPercent,
      'confidenceOverride': _confidence,
    };
    // Close old links so new addresses and timings take effect cleanly.
    await s.robot.disconnect();
    await s.camera.disconnect();
    await s.settings.update(AppSettings.fromJson(json));
    messenger.showSnackBar(SnackBar(
        content: Text(s.settings.lastError ??
            'Saved. Reconnect from the Home screen.')));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    final confidence = _confidence;
    return Form(
      key: _form,
      child: AppPage(
        title: 'Settings',
        subtitle: 'Connections, timing and diagnostics',
        children: [
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Devices', style: text.titleMedium),
                const SizedBox(height: 12),
                _url('cameraUrl', 'Camera stream URL (Person 3)', 'http'),
                _url('controllerUrl', 'Controller URL (Persons 3 and 4)', 'ws'),
              ],
            ),
          ),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Timing (provisional)', style: text.titleMedium),
                const SizedBox(height: 12),
                _number('staleFrameMs', 'Frame stale after', 300, 10000),
                _number('commandTimeoutMs', 'Command timeout', 200, 10000),
                _number('heartbeatMs', 'Heartbeat interval', 100, 5000),
                _number('telemetryStaleMs', 'Telemetry stale after', 300, 10000),
                _number('driveRepeatMs', 'Drive repeat interval', 50, 1000),
              ],
            ),
          ),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Detection', style: text.titleMedium),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Use model default threshold'),
                  value: confidence == null,
                  onChanged: (useDefault) => setState(
                      () => _confidence = useDefault ? null : 0.5),
                ),
                if (confidence != null) ...[
                  Text('Minimum confidence ${(confidence * 100).round()} %'),
                  Slider(
                    value: confidence,
                    onChanged: (v) => setState(() => _confidence = v),
                  ),
                ],
              ],
            ),
          ),
          FilledButton(onPressed: _save, child: const Text('Save settings')),
          const SizedBox(height: 16),
          InfoTile(
            icon: Icons.info_outline,
            accent: AppColors.muted,
            title: 'Diagnostics',
            detail: 'App 0.1.0 · protocol v$protocolVersion (provisional)\n'
                'Model ${s.inference.detector.modelVersion} · '
                'frames ${s.camera.framesReceived} · '
                'dropped ${s.inference.droppedFrames}',
          ),
        ],
      ),
    );
  }
}
