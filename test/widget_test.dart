import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nirai_mobile/app/app.dart';
import 'package:nirai_mobile/app/app_services.dart';
import 'package:nirai_mobile/services/storage/history_store.dart';
import 'package:nirai_mobile/services/storage/settings_store.dart';

Future<AppServices> offline() async {
  final services = AppServices(
      settings: SettingsStore(null), history: HistoryStore(null));
  await services.inference.start();
  return services;
}

void main() {
  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const NiraiApp(bootstrap: offline));
    await tester.pumpAndSettle();
  }

  testWidgets('home shows offline state and no invented model', (tester) async {
    await open(tester);
    expect(find.text('NIRAI'), findsOneWidget);
    expect(find.text('Offline'), findsNWidgets(2));
    expect(find.textContaining('No model integrated'), findsOneWidget);
  });

  testWidgets('every tab and settings build without overflow', (tester) async {
    await open(tester);
    for (final tab in ['Camera', 'Control', 'Auto', 'History', 'Home']) {
      await tester.tap(find.widgetWithText(NavigationDestination, tab));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Devices'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stop says when it was not sent', (tester) async {
    await open(tester);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Control'));
    await tester.pumpAndSettle();
    expect(find.text('Controller not connected'), findsOneWidget);
    await tester.tap(find.text('STOP ROVER'));
    await tester.pump();
    expect(find.textContaining('NOT SENT'), findsOneWidget);
  });
}
