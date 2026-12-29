import 'package:material_ui/material_ui.dart';

import '../../core/illustration.dart';
import '../../core/theme.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key, this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final failure = error;
    return ColoredBox(
      color: AppColors.mint,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              children: [
                const RoverArt(height: 180),
                const SizedBox(height: 24),
                Text('NIRAI',
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 16),
                if (failure == null)
                  const CircularProgressIndicator()
                else ...[
                  Text('Startup failed: $failure',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 16),
                  FilledButton(
                      onPressed: onRetry, child: const Text('Try again')),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
