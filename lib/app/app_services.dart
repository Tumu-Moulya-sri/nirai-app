import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../services/camera/camera_service.dart';
import '../services/inference/detector.dart';
import '../services/inference/inference_service.dart';
import '../services/navigation/navigation_policy.dart';
import '../services/robot_connection/robot_service.dart';
import '../services/robot_connection/robot_transport.dart';
import '../services/storage/history_store.dart';
import '../services/storage/settings_store.dart';

/// Change these two functions to plug in other members' work.
Detector createDetector() => UnavailableDetector();
NavigationPolicy createNavigationPolicy() => NotIntegratedPolicy();

class AppServices {
  AppServices({
    required this.settings,
    required this.history,
    Detector? detector,
    TransportConnector connector = WebSocketTransport.connect,
    NavigationPolicy? navigation,
  })  : navigation = navigation ?? createNavigationPolicy(),
        camera = CameraService(history: history),
        robot = RobotService(
          settings: settings,
          history: history,
          connector: connector,
        ) {
    inference = InferenceService(
      detector: detector ?? createDetector(),
      camera: camera,
      settings: settings,
      history: history,
    );
  }

  final SettingsStore settings;
  final HistoryStore history;
  final NavigationPolicy navigation;
  final CameraService camera;
  final RobotService robot;
  late final InferenceService inference;

  static Future<AppServices> create() async {
    final dir = await getApplicationSupportDirectory();
    final settings = SettingsStore(File('${dir.path}/settings.json'));
    final history = HistoryStore(File('${dir.path}/history.jsonl'));
    await settings.load();
    await history.load();
    final services = AppServices(settings: settings, history: history);
    await services.inference.start();
    return services;
  }

  Future<void> connectCamera() => camera.connect(
        settings.value.cameraUrl,
        staleAfter: Duration(milliseconds: settings.value.staleFrameMs),
      );

  Future<void> connectRobot() => robot.connect(settings.value.controllerUrl);

  void dispose() {
    inference.dispose();
    camera.dispose();
    robot.dispose();
  }
}
