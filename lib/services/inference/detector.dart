import '../camera/camera_service.dart';
import 'detection.dart';

/// The seam for Person 1's model.
///
/// Implement this once the runtime and export format are agreed, then change
/// `createDetector()` in `lib/app/app_services.dart`. Nothing else changes.
abstract class Detector {
  /// Load the model once. Throw with a readable message on failure.
  Future<void> load();

  /// Threshold shipped with the model package.
  double get defaultConfidence;

  /// Version label of the loaded model package.
  String get modelVersion;

  /// Boxes must be in original frame pixels. Run heavy work off the UI thread.
  Future<DetectionResult> detect(CameraFrame frame);

  void dispose();
}

/// Used until a real model is integrated. It never returns fake boxes.
class UnavailableDetector implements Detector {
  @override
  Future<void> load() async =>
      throw StateError('No model integrated yet (waiting for Person 1).');

  @override
  double get defaultConfidence => 1;

  @override
  String get modelVersion => 'none';

  @override
  Future<DetectionResult> detect(CameraFrame frame) =>
      throw StateError('No model loaded.');

  @override
  void dispose() {}
}
