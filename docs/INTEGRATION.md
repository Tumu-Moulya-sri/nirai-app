# Integration guide

## Person 1 - model
1. Implement `Detector` (`lib/services/inference/detector.dart`).
2. Return it from `createDetector()` in `lib/app/app_services.dart`.
3. Result must use original frame pixels and the source `frame.id`.
4. `LetterboxTransform` and `nonMaxSuppression` are in `postprocess.dart`.
5. Run inference off the UI thread inside your adapter.

Needed from Person 1: runtime and file format, input shape, colour order,
normalisation, output decoding, NMS setting, class list, default confidence.
Put model files in `assets/model/` and list them in `pubspec.yaml`.
The UI highlights the class named `weed`; other names are drawn as non-weed.

## Person 3 - camera
`GET` a URL returning `multipart/x-mixed-replace; boundary=...` with JPEG parts.
`Content-Length` per part is preferred. Only the URL is configured in the app.

## Persons 3 and 4 - controller protocol (PROVISIONAL, not approved)
All wire names are in `lib/services/robot_connection/robot_protocol.dart`
and `tools/mock_rig.py`. Transport: WebSocket, one JSON object per message.

App to controller:
```json
{"version":1,"message_id":"app-1-0","type":"command","name":"drive",
 "payload":{"direction":"forward","speed_percent":30}}
{"version":1,"message_id":"app-1-1","type":"heartbeat"}
```
| name | payload |
|---|---|
| stop, emergency_stop, reset_emergency_stop | none |
| drive | direction: forward/backward/left/right, speed_percent: 0-100 |
| gripper | action: open/close |
| set_mode | mode: manual |
| autonomous | action: start/pause/stop |

Controller to app:
```json
{"version":1,"type":"ack","message_id":"app-1-0","status":"rejected","reason":"..."}
{"version":1,"type":"telemetry","payload":{
  "state":"idle","mode":"manual","obstacle":"clear","obstacle_distance_cm":40,
  "battery_percent":80,"emergency_stop":false,"auto_state":"scanning",
  "capabilities":["drive","gripper","autonomous"]}}
```
Missing fields show as unknown. `auto_state` values are the `AutoState` enum names.

### App safety behaviour to agree
- Movement needs fresh telemetry, `mode=manual`, `emergency_stop=false`, `drive` capability.
- Forward also needs `obstacle=clear`; unknown blocks it. Turns and reverse are not blocked.
- While a button is held, `drive` repeats. Release sends `stop`.
- Nothing is queued or replayed across reconnects.
- **Firmware must still stop on its own timeout.** The app cannot guarantee a stop.

## Person 4 - navigation
Implement `NavigationPolicy` and return it from `createNavigationPolicy()`.
It currently only supplies the text shown on the Auto screen; sending approach or
extraction requests needs agreed command names first.
