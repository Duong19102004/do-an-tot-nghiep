# Project context

## Workspace map

- doantotnghie/src: ESP32 Arduino Gateway modules for configuration, Modbus, MQTT, Wi-Fi, RTC, display, linkage, schedules and web server.
- doantotnghie/data: Gateway LittleFS assets and runtime JSON for nodes, slave serial configuration, linkage and schedules.
- doantotnghie/backend: Node.js MQTT/Firebase Admin bridge.
- doantotnghie/doantotnghiep/lib: Flutter app, organized into models, Provider state, services, screens and alert utilities.
- Slave1/src/main.cpp: electrical panel firmware, Slave ID 1.
- Slave2/src/main.cpp: workshop firmware, Slave ID 2.
- slave3/src/main.cpp: warehouse firmware, Slave ID 3.
- Each PlatformIO project has a local platformio.ini. Third-party dependency trees and build output are excluded from this analysis.

## Contracts to preserve when changing behavior

1. **Modbus names and addresses:** Gateway slave_N.json is the central map from named nodes to slave IDs, coils/registers, type, scale/formula, decimal places and rw permission. Firmware arrays/registers must use the same order and width. Floats are two words, high word first (ABCD).
2. **Command authorization:** The app's writable flag is only a UI affordance. Gateway must enforce rw and validate target node/address. A local model edit does not update the physical Gateway configuration.
3. **MQTT topics:** Gateway and Flutter default telemetry to modbus/data and writes to modbus/write. Backend defaults telemetry to modbus/values; explicitly align its environment setting to the Gateway topic. The alert topic default is modbus/alert; FCM uses alerts.
4. **Linkage and schedules:** Rule conditions/actions reference exact configured node names and Modbus slave IDs. Schedule actions go through the same Modbus write queue. Flutter schedule editor currently serializes a single action when saving an edited rule and can discard sibling actions.
5. **Threshold synchronization:** Gateway linkage code has hard-coded name mappings for Current_Limit, Gas_Limit, Temp_Limit and Hum_Limit. Firmware validates range and persists threshold values in NVS. Keep source node names, in_form/form scaling and each slave's register map aligned.
6. **RTC/time:** Schedule engine uses Gateway RTC and fires at an exact matching minute. Check timezone conversion, missing off_time behavior and missed-minute recovery when changing schedule semantics.
7. **Concurrency/queues:** Gateway uses FreeRTOS tasks, shared structures and queues. Inspect queue item size/type, send return values and mutex coverage before extending tasks. Current Modbus raw queue code appears to enqueue a JSON pointer using a queue item size intended for a larger payload; investigate before relying on raw queue forwarding.
8. **Security:** Slave AP endpoints have no authentication and use fixed passwords. Gateway web credentials and MQTT/Firebase secrets belong in configuration/secrets, not checked-in source or URLs. History service uses a hard-coded RTDB URL and unauthenticated HTTP GET; review database rules before production use.

## Known integration and code-review findings

- Gateway telemetry default is modbus/data; Node bridge default subscription is modbus/values. Without matching deployment environment, RTDB history receives no Gateway telemetry.
- Gateway Modbus response parsing needs robust slave/function/length/byte-count checks; slave parsers also index request fields after only a minimal frame-length check.
- Gateway JSON telemetry is assembled manually without full JSON escaping. Gateway web SPA stores Basic Auth credentials in browser localStorage and submits Wi-Fi/MQTT credentials in GET query strings; dynamic values are inserted into innerHTML.
- Slave1's current-limit/overcurrent paths include explicit zeroing of the reported current during reset paths; the mobile Slave1 card also hides some high current readings while relay and buzzer are off.
- Slave1 ACS712 conversion assumes a fixed 100 mV/A sensitivity. Hardware calibration and test data are not present in this source-only review.
- Flutter history reads RTDB directly and CSV copying does not escape delimiters/quotes. Foreground and background MQTT alert clients may duplicate notifications.
- Formula inverse currently applies the forward expression, and formula variable state is shared globally.
- Schedule engine has exact-minute triggering and unchecked queue sends. The Flutter schedule editor can reduce multi-action rules to one action.
- The analysis identifies code paths only; it does not prove deployed broker/Firebase ACLs, hardware wiring, electrical safety, runtime behavior or build success.

## Useful entry points

- Gateway startup and task wiring: doantotnghie/src/main.cpp.
- Gateway Modbus map parser: doantotnghie/src/config_loader.cpp and config_types.h.
- Gateway Modbus queues/poll/write implementation: doantotnghie/src/modbus_config.cpp.
- Gateway MQTT topics and payload handling: doantotnghie/src/mqtt_server.cpp.
- Linkage/schedule logic: doantotnghie/src/linkage_engine.cpp and schedule_engine.cpp.
- Browser UI: doantotnghie/data/index.html and Gateway API: doantotnghie/src/web_server.cpp.
- Mobile app startup/state/MQTT: doantotnghie/doantotnghiep/lib/main.dart, providers/app_provider.dart, services/mqtt_service.dart.
- Node cloud bridge: doantotnghie/backend/index.js.
- Slave hardware and Modbus protocol: each Slave root's src/main.cpp.

Build/test commands can be inferred from PlatformIO, Flutter and npm manifests, but were not run during this read-only analysis. No source files were changed.
