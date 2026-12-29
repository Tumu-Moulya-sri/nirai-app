import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../features/splash/splash_screen.dart';
import 'app_services.dart';
import 'shell.dart';

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.services;

  @override
  bool updateShouldNotify(AppScope oldWidget) => services != oldWidget.services;
}

class NiraiApp extends StatefulWidget {
  const NiraiApp({super.key, required this.bootstrap});

  /// Creates the services. Tests pass in fakes.
  final Future<AppServices> Function() bootstrap;

  @override
  State<NiraiApp> createState() => _NiraiAppState();
}

class _NiraiAppState extends State<NiraiApp> {
  AppServices? _services;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() => _error = null);
    try {
      final services = await widget.bootstrap();
      if (!mounted) {
        services.dispose();
        return;
      }
      setState(() => _services = services);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  void dispose() {
    _services?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final services = _services;
    return MaterialApp(
      title: 'NIRAI',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // The scope sits above the Navigator so pushed screens can use it.
      builder: (context, child) => services == null
          ? child!
          : AppScope(services: services, child: child!),
      home: services == null
          ? SplashScreen(error: _error, onRetry: _start)
          : const AppShell(),
    );
  }
}
