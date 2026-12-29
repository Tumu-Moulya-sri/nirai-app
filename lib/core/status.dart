import 'package:material_ui/material_ui.dart';

import '../services/camera/camera_service.dart';
import '../services/robot_connection/robot_service.dart';
import 'theme.dart';

({String label, Color color}) cameraBadge(CameraStatus s) => switch (s) {
      CameraStatus.connected => (label: 'Live', color: AppColors.green),
      CameraStatus.connecting => (label: 'Connecting', color: AppColors.orange),
      CameraStatus.stale => (label: 'Stale', color: AppColors.orange),
      CameraStatus.error => (label: 'Error', color: AppColors.red),
      CameraStatus.disconnected => (label: 'Offline', color: AppColors.muted),
    };

({String label, Color color}) linkBadge(LinkStatus s) => switch (s) {
      LinkStatus.connected => (label: 'Connected', color: AppColors.green),
      LinkStatus.connecting => (label: 'Connecting', color: AppColors.orange),
      LinkStatus.error => (label: 'Error', color: AppColors.red),
      LinkStatus.disconnected => (label: 'Offline', color: AppColors.muted),
    };

String clockText(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
}
