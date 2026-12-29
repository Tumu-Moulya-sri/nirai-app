import '../inference/detection.dart';
import '../robot_connection/robot_protocol.dart';

/// The seam for Person 4's target selection and navigation rules.
/// The app only displays the advice; it does not invent a policy.
abstract class NavigationPolicy {
  NavigationAdvice evaluate(List<Detection> detections, Telemetry? telemetry);
}

class NavigationAdvice {
  const NavigationAdvice(this.summary, this.reason);
  final String summary;
  final String reason;
}

class NotIntegratedPolicy implements NavigationPolicy {
  @override
  NavigationAdvice evaluate(List<Detection> detections, Telemetry? telemetry) =>
      const NavigationAdvice(
        'No target decision',
        'Target selection (Person 4) is not integrated yet. AI boxes are '
            'candidates only, not verified physical targets.',
      );
}
