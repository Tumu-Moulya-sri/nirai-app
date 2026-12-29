import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/app_services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NiraiApp(bootstrap: AppServices.create));
}
