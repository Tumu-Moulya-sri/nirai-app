# NIRAI mobile app (Person 2)

Flutter Android app: ESP32-CAM view, on-device detection host, rover controls, history.

**Verification status: not yet compiled or run.** The Flutter SDK could not be
installed where this was written. Run the three checks below first.

## Requirements
- Flutter **3.50.4 stable or newer** (`flutter upgrade`), because the app uses the
  `material_ui` package and the matching Android build files.
- Android Studio with Android SDK 36 and JDK 17 or newer.
- An Android phone (Android 7.0+) with USB debugging.

## First run
```bash
cd mobile_app
flutter doctor -v
flutter pub get        # also creates android/local.properties
flutter analyze        # fix or report anything it prints
flutter test
flutter run            # phone connected
```
In Android Studio: **Open** this `mobile_app` folder (not only `android/`).
If Gradle files are rejected by your setup, delete `android/` and run
`flutter create --platforms=android --org com.kalki --project-name nirai_mobile .`,
then re-add `INTERNET` permission and `usesCleartextTraffic="true"` to the
main `AndroidManifest.xml`.

## Try it without hardware
```bash
pip install websockets pillow
python tools/mock_rig.py
```
Phone and laptop on the same Wi-Fi. In the app open **Settings** and enter:
- Camera: `http://<laptop-ip>:8081/stream`
- Controller: `ws://<laptop-ip>:8082`

Save, then press **Connect** twice on Home. Everything from the simulator is
labelled SIMULATED. Type `o` + Enter in its terminal to toggle an obstacle.
Allow Python through the laptop firewall if the phone cannot connect.

## APK
```bash
flutter build apk --release
# build/app/outputs/flutter-apk/app-release.apk
```
The release build is signed with debug keys. Set up your own signing before sharing widely.

## Layout
```
lib/app        root, dependency setup, navigation
lib/core       theme, shared widgets, artwork
lib/features   one folder per screen
lib/services   camera, inference, robot_connection, navigation, storage
test/          unit and widget tests
tools/         hardware simulator
docs/          integration guide and test record
```
State management: `ChangeNotifier` services read through one `InheritedWidget`
and `ListenableBuilder`. No extra package needed.
Dependencies: `material_ui`, `path_provider`.
