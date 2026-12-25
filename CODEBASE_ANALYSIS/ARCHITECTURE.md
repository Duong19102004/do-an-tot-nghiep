# System architecture

## Scope and components

The workspace has 4 project roots and 6 deployable software components:

| Project root | Component | Role |
|---|---|---|
| doantotnghie | Gateway firmware | ESP32 Arduino gateway; reads three Modbus RTU slaves over LoRa, applies linkage and schedule rules, serves a protected local web UI, and publishes/receives MQTT |
| doantotnghie/doantotnghiep | Flutter Android app | Mobile monitoring/control client; MQTT for live state and commands, SharedPreferences for local state, Firebase Realtime Database for history, FCM/local notifications for alerts |
| doantotnghie/backend | Node.js bridge | MQTT-to-Firebase Admin/FCM integration and HTTP health endpoint |
| Slave1 | ESP32 Slave 1 firmware | Electrical cabinet: ACS712 current, DHT11, MQ-2, Relay 1, buzzer |
| Slave2 | ESP32 Slave 2 firmware | Workshop: DHT11, MQ-2, Relay 2, buzzer |
| slave3 | ESP32 Slave 3 firmware | Warehouse: DHT11, MQ-2, Relay 3, buzzer |

The Gateway is the coordinator and configuration authority for Modbus node names, addresses, types, formulas, permissions, linkage rules, and schedules. The individual slave boards own their sensor sampling and immediate physical outputs. They use local NVS for threshold persistence. The mobile app maintains a cached, user-facing representation of Gateway configuration.

## Runtime topology

- Field devices (Slave 1, Slave 2, Slave 3) exchange Modbus RTU frames over LoRa with the Gateway.
- Gateway LittleFS contains slave/Modbus maps, linkage rules, schedules, and the web SPA.
- Gateway Modbus poller updates shared telemetry; linkage and schedule engines enqueue writes back through the Modbus layer.
- Gateway MQTT client publishes telemetry/config/schedule snapshots and receives app commands.
- Flutter app connects directly to the broker for monitoring and control.
- Node.js bridge subscribes to Gateway MQTT telemetry and alerts, then writes RTDB history and sends FCM notifications.
- Flutter history reads RTDB directly. Push messages arrive through FCM.
- The Gateway browser UI talks to its REST API. Each slave also runs an independent local AP dashboard and status/control API.

## Component boundaries

### Gateway

The PlatformIO project at doantotnghie/platformio.ini builds the ESP32 Arduino Gateway. Its startup initializes NVS, RTC, display, Wi-Fi AP/STA, LittleFS configuration, web server, MQTT and Modbus tasks. Configuration structures are fixed-capacity arrays. Modbus polling and command queues are FreeRTOS queues/tasks. Linkage and schedule engines evaluate live values and enqueue writes. Gateway web assets are served from the LittleFS data directory; data/index.html is the single-page interface.

Runtime files under data/ define the operational contract: slaves.json selects the serial port and slave IDs; slave_1.json through slave_3.json define coils/registers and node metadata; linkage.json defines rules and thresholds; schedule.json defines timed actions. These files may be rewritten through the web API or MQTT schedule/config handlers.

### Slave firmware

Slave1, Slave2 and slave3 are separately built ESP32 Arduino projects, each with one main.cpp and its own PlatformIO configuration. All use Modbus RTU frames over UART2 connected to LoRa at 9600 baud, float ABCD register pairs, CRC16, local Wi-Fi AP dashboards, DIP-switch IDs, and FC1/FC3/FC5/FC16 handlers. Each firmware has its own sensor/register map and NVS namespace. Their local REST dashboards are independent of the Gateway web UI.

### Mobile and backend

The Flutter project is nested under doantotnghie/doantotnghiep. AppProvider coordinates models, MQTT streams, local preferences, alerts and screens. MqttService handles foreground MQTT; BackgroundAlertService starts a separate MQTT client for background alert delivery. FirebaseHistoryService reads recent RTDB entries directly.

The Node backend in doantotnghie/backend/index.js subscribes to MQTT telemetry/alerts. It writes telemetry to Firebase RTDB, sends FCM topic notifications for alerts and exposes a health endpoint. It does not sit in the live control path between the Flutter app and the Gateway.

## Shared contracts and design constraints

- MQTT topic defaults must agree across Gateway, app and backend. Gateway/app default telemetry is modbus/data; backend defaults to modbus/values. Set the backend environment topic to the Gateway topic or telemetry will not reach its RTDB writer.
- Gateway JSON node names, slave IDs, Modbus addresses/types, formulas, permissions, linkage and schedule actions, and Flutter config parsing must match.
- The physical slave map is the wire-level contract. Gateway JSON formulas apply scale conversions; float values are IEEE-754 high-word-first ABCD pairs.
- Gateway node and queue structures have fixed capacities. Adding nodes or rules requires checking the corresponding fixed limits and error paths.
- Each slave local AP uses a fixed password and unauthenticated status/control endpoints. Gateway APIs use Basic Auth, with /api/time an unauthenticated read endpoint.
- Background/foreground notification paths are distinct clients and can both observe alerts. Firebase history reads directly from RTDB and depends on database read rules.
- This review is source inspection only. No firmware was flashed, no broker/Firebase connection was exercised, and no hardware behavior was validated.
