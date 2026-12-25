# Data flow

## Startup and configuration

1. Gateway setup initializes NVS and persistent configuration, starts the RTC/display and Wi-Fi, then mounts LittleFS.
2. Gateway parses slaves.json and each slave_N.json into fixed-capacity runtime structures. It loads linkage.json and schedule.json into their engines.
3. Web and MQTT services start, followed by Modbus polling and write tasks. Gateway attempts to synchronize configured thresholds to online slaves.
4. Each slave boots its hardware pins and sensor library, reads its DIP-selected Modbus ID, restores thresholds from Preferences, initializes holding registers, starts UART2/LoRa, and starts its local AP web server.
5. The Flutter app loads MQTT config, devices, cached live values and alerts from SharedPreferences, attaches listeners, then connects foreground/background MQTT clients.

## Live telemetry path

1. Slave firmware samples sensors. Slave1 samples ACS712 current and also DHT11/MQ-2; Slave2 and Slave3 sample DHT11/MQ-2.
2. Sensor values and writable thresholds are encoded into holding-register pairs; relay/buzzer states are exposed as coils. Floating-point fields are encoded as IEEE-754 ABCD words, with scale factors represented in the Gateway node config/formula.
3. Gateway Modbus polling reads configured register blocks and coils over UART2/LoRa, validates responses, decodes values, applies formulas and updates shared node state.
4. Linkage rules inspect Gateway node values. Schedule rules inspect RTC time. Their actions enqueue Modbus writes; they do not directly change slave hardware.
5. Gateway publishes telemetry JSON on its configured topic (default modbus/data). The Flutter MqttService parses it, flattens node values to keys such as Slave_Phong2.Temperature1, attaches connection status, and emits Provider updates. AppProvider updates the dashboard and local cache.
6. The web SPA reads Gateway REST APIs for configuration, status, values and schedules. Separately, each slave's own local page polls its local /api/status endpoint.

## MQTT topics and direction

| Topic | Publisher | Subscriber | Payload purpose |
|---|---|---|---|
| modbus/data (configurable topicPub) | Gateway | Flutter app and Node bridge when configured to match | Live values, statuses, write feedback |
| modbus/write (configurable topicSub) | Flutter app | Gateway | WriteModbus node/coil commands |
| modbus/data/schedule | Gateway | Flutter app | Schedule snapshot |
| modbus/write/schedule | Flutter app | Gateway | Schedule request or schedule JSON update |
| modbus/data/config | Gateway | Flutter app | Gateway device/node configuration snapshot |
| modbus/write/config | Flutter app | Gateway | Configuration request |
| modbus/alert | Gateway linkage/alert path | Node bridge and Flutter clients | Alarm JSON |
| alerts | Node bridge/Firebase Messaging | Flutter FCM topic subscriber | Push notification |

The Gateway derives the /schedule and /config topic suffixes from topicPub/topicSub. Actual topic names therefore follow runtime MQTT settings. The backend uses environment variables, and its default telemetry topic differs from the Gateway/app default; verify deployment settings before expecting history writes.

## Commands, configuration and schedules

- A Flutter node write serializes a WriteModbus command to topicSub. Gateway resolves the target slave and configured node, checks rw permission, applies the configured inverse formula/conversion, and enqueues a Modbus coil/register write. A feedback result is published back in Gateway telemetry.
- A schedule request goes to topicSub/schedule. Gateway can publish the current schedule on topicPub/schedule; updates are persisted to LittleFS schedule.json and the schedule engine reloads. The engine triggers ON/OFF actions at the matching RTC minute and writes through the Modbus queue.
- A config request goes to topicSub/config; Gateway responds on topicPub/config with currently valid configured nodes. AppProvider merges this snapshot with local display preferences and cleans stale keys for removed slaves.
- Gateway UI/API operations modify Wi-Fi/MQTT/report configuration in NVS or update Modbus/linkage/schedule JSON in LittleFS. Linkage rule changes trigger reload. Slave threshold writes can be propagated by FC16 and persisted in each slave's Preferences.

## Alert, cloud history and notifications

1. Gateway linkage evaluates configured hazard thresholds and queues alert payloads to MQTT topic modbus/alert. A slave alarm/coil can also be polled as telemetry; that state is separate from an alert payload.
2. Node backend parses alert JSON, maps alarm names to Vietnamese notification text, and sends an FCM message to topic alerts. The Flutter app receives FCM and displays a local notification.
3. Foreground MqttService and the background service can both subscribe to modbus/alert and create local alerts/notifications; a single incident can therefore be surfaced by more than one app path.
4. For telemetry history, the Node backend writes RTDB entries beneath telemetry/<slave>/<timestamp>, stores received time/server timestamp, and retains up to 50 entries per slave.
5. HistoryScreen calls FirebaseHistoryService, which reads the latest RTDB entries directly, selects a node series, renders a chart/table and can copy CSV text to the clipboard. This direct read does not pass through the Node backend and does not attach a Firebase Auth token.

## Important interface checks

- Ensure backend telemetry topic equals Gateway topicPub (currently defaults differ).
- Keep the names in linkage/schedule actions identical to configured node names and IDs.
- Verify each register's address, type, number of words, scale formula and write permission across slave firmware, Gateway JSON and Flutter models.
- Gateway publishes manually assembled telemetry JSON; embedded quotes/control characters in configured names or values need escaping.
- Validate the RTDB read rules and topic ACLs in deployment; code inspection did not verify live cloud/broker settings.
