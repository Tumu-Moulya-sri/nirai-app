import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../features/autonomous_mode/autonomous_screen.dart';
import '../features/camera_detection/camera_screen.dart';
import '../features/history/history_screen.dart';
import '../features/home/home_screen.dart';
import '../features/manual_control/manual_screen.dart';
import 'app.dart';
import 'app_services.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _index = 0;
  bool _resumeCamera = false;
  late AppServices _services;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _services = AppScope.of(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // Best effort only; the ESP32 must enforce its own timeout.
      if (_services.robot.connected) _services.robot.stop();
      _resumeCamera = _services.camera.wantsConnection;
      unawaited(_services.camera.disconnect());
    } else if (state == AppLifecycleState.resumed && _resumeCamera) {
      _resumeCamera = false;
      unawaited(_services.connectCamera()); // video only, never movement
    }
  }

  void _select(int index) {
    _services.robot.endDrive();
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onOpenTab: _select),
      const CameraScreen(),
      const ManualScreen(),
      const AutonomousScreen(),
      const HistoryScreen(),
    ];
    return Scaffold(
      backgroundColor: AppColors.mintLight,
      body: pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        backgroundColor: Colors.white,
        indicatorColor: AppColors.yellow,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(
              icon: Icon(Icons.videocam_outlined), label: 'Camera'),
          NavigationDestination(
              icon: Icon(Icons.gamepad_outlined), label: 'Control'),
          NavigationDestination(icon: Icon(Icons.route_outlined), label: 'Auto'),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
        ],
      ),
    );
  }
}
