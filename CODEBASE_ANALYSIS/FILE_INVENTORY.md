# File inventory

## Scope summary

- Scanned: **11,802 files** recursively.
- Included for complete source/config/test review: **69 files, 19,974 physical lines**.
- Excluded: **11,733 files**. Every excluded path and reason is recorded per file in [READ_PROGRESS.json](READ_PROGRESS.json).
- Reading status: **69/69 included files**, **19,974/19,974 lines**.

## Project roots and technologies

| Root | Included files | Physical lines | Main technologies |
|---|---:|---:|---|
| doantotnghie | 63 | 16,418 | ESP32 Arduino/C++, Flutter/Dart Android app, Node.js MQTT/Firebase bridge, HTML/CSS/JS, JSON |
| Slave1 | 2 | 1,326 | ESP32 Arduino/C++, Modbus RTU over LoRa, embedded HTML/CSS/JS |
| Slave2 | 2 | 1,108 | ESP32 Arduino/C++, Modbus RTU over LoRa, embedded HTML/CSS/JS |
| slave3 | 2 | 1,122 | ESP32 Arduino/C++, Modbus RTU over LoRa, embedded HTML/CSS/JS |

doantotnghie contains the Gateway firmware, Flutter mobile client, and Node.js backend. Together with the three separately configured Slave firmware roots, the workspace contains **4 top-level project roots / 6 deployable software components**.

## Included files

### doantotnghie

| File | Physical lines |
|---|---:|
| doantotnghie/.github/modernize/java-upgrade/hooks/scripts/recordToolUse.ps1 | 17 |
| doantotnghie/.github/modernize/java-upgrade/hooks/scripts/recordToolUse.sh | 27 |
| doantotnghie/backend/index.js | 245 |
| doantotnghie/backend/package.json | 14 |
| doantotnghie/data/index.html | 3,376 |
| doantotnghie/data/linkage.json | 302 |
| doantotnghie/data/schedule.json | 34 |
| doantotnghie/data/slave_1.json | 11 |
| doantotnghie/data/slave_2.json | 9 |
| doantotnghie/data/slave_3.json | 10 |
| doantotnghie/data/slaves.json | 53 |
| doantotnghie/doantotnghiep/analysis_options.yaml | 28 |
| doantotnghie/doantotnghiep/android/app/build.gradle.kts | 47 |
| doantotnghie/doantotnghiep/android/app/src/main/AndroidManifest.xml | 72 |
| doantotnghie/doantotnghiep/android/build.gradle.kts | 21 |
| doantotnghie/doantotnghiep/android/gradle.properties | 3 |
| doantotnghie/doantotnghiep/android/settings.gradle.kts | 26 |
| doantotnghie/doantotnghiep/devtools_options.yaml | 3 |
| doantotnghie/doantotnghiep/lib/main.dart | 106 |
| doantotnghie/doantotnghiep/lib/models/mqtt_config.dart | 56 |
| doantotnghie/doantotnghiep/lib/models/node_config.dart | 91 |
| doantotnghie/doantotnghiep/lib/models/schedule_model.dart | 66 |
| doantotnghie/doantotnghiep/lib/providers/app_provider.dart | 1,117 |
| doantotnghie/doantotnghiep/lib/screens/alert_screen.dart | 294 |
| doantotnghie/doantotnghiep/lib/screens/device_list_screen.dart | 565 |
| doantotnghie/doantotnghiep/lib/screens/history_screen.dart | 466 |
| doantotnghie/doantotnghiep/lib/screens/home_screen.dart | 2,590 |
| doantotnghie/doantotnghiep/lib/screens/mqtt_config_screen.dart | 214 |
| doantotnghie/doantotnghiep/lib/screens/schedule_screen.dart | 713 |
| doantotnghie/doantotnghiep/lib/services/background_alert_service.dart | 281 |
| doantotnghie/doantotnghiep/lib/services/firebase_history_service.dart | 75 |
| doantotnghie/doantotnghiep/lib/services/mqtt_service.dart | 295 |
| doantotnghie/doantotnghiep/lib/services/notification_service.dart | 64 |
| doantotnghie/doantotnghiep/lib/services/storage_service.dart | 76 |
| doantotnghie/doantotnghiep/lib/utils/alert_formatter.dart | 283 |
| doantotnghie/doantotnghiep/pubspec.yaml | 116 |
| doantotnghie/platformio.ini | 32 |
| doantotnghie/src/common.cpp | 146 |
| doantotnghie/src/common.h | 49 |
| doantotnghie/src/config_loader.cpp | 205 |
| doantotnghie/src/config_loader.h | 6 |
| doantotnghie/src/config_types.h | 106 |
| doantotnghie/src/display_manager.cpp | 222 |
| doantotnghie/src/display_manager.h | 4 |
| doantotnghie/src/formula_engine.cpp | 46 |
| doantotnghie/src/formula_engine.h | 8 |
| doantotnghie/src/linkage_engine.cpp | 434 |
| doantotnghie/src/linkage_engine.h | 14 |
| doantotnghie/src/linkage_types.h | 36 |
| doantotnghie/src/main.cpp | 162 |
| doantotnghie/src/modbus_config.cpp | 596 |
| doantotnghie/src/modbus_config.h | 38 |
| doantotnghie/src/mqtt_server.cpp | 622 |
| doantotnghie/src/mqtt_server.h | 22 |
| doantotnghie/src/rtc_manager.cpp | 333 |
| doantotnghie/src/rtc_manager.h | 13 |
| doantotnghie/src/schedule_engine.cpp | 191 |
| doantotnghie/src/schedule_engine.h | 10 |
| doantotnghie/src/schedule_types.h | 33 |
| doantotnghie/src/web_server.cpp | 1,257 |
| doantotnghie/src/web_server.h | 5 |
| doantotnghie/src/wifi_manager.cpp | 53 |
| doantotnghie/src/wifi_manager.h | 9 |

### Slave1

| File | Physical lines |
|---|---:|
| Slave1/platformio.ini | 26 |
| Slave1/src/main.cpp | 1,300 |

### Slave2

| File | Physical lines |
|---|---:|
| Slave2/platformio.ini | 26 |
| Slave2/src/main.cpp | 1,082 |

### slave3

| File | Physical lines |
|---|---:|
| slave3/platformio.ini | 22 |
| slave3/src/main.cpp | 1,100 |

## Exclusion summary

The scan excluded the categories below. Exact paths, file counts, and the reason attached to each excluded file are present in READ_PROGRESS.json; this includes all 11,733 excluded entries.

| Reason | Files |
|---|---:|
| generated platform/plugin source | 7 |
| CMake/NDK generated build files | 387 |
| third-party npm dependencies | 6,192 |
| IDE metadata; IntelliSense/PlatformIO debug configuration | 13 |
| PlatformIO build/cache and downloaded libraries | 3,170 |
| machine-local generated Android SDK path | 1 |
| version control metadata | 62 |
| Gradle cache/build outputs | 17 |
| analysis output generated for this request | 6 |
| generated Firebase client configuration | 1 |
| binary asset/artifact | 11 |
| compiled/generated build outputs | 1,656 |
| generated Flutter web app manifest | 1 |
| Flutter generated platform files | 1 |
| generated Gradle wrapper configuration | 1 |
| IDE metadata | 10 |
| documentation or non-code asset | 39 |
| generated dependency lock/wrapper artifact | 4 |
| Dart/Flutter tool cache | 52 |
| generated Flutter platform scaffold or template test/asset | 102 |

Typical exclusions: third-party dependencies (node_modules, PlatformIO libdeps), .pio/Gradle/CMake/NDK build output, Dart/Flutter caches, generated platform scaffolds and generated Firebase/Gradle/web configuration, binaries/assets, IDE metadata, VCS internals, documentation/non-code assets, and these analysis documents themselves.

## File types in scope

| Extension | Files | Physical lines |
|---|---:|---:|
| .cpp | 15 | 7,749 |
| .dart | 17 | 7,352 |
| .h | 14 | 353 |
| .html | 1 | 3,376 |
| .ini | 4 | 106 |
| .js | 1 | 245 |
| .json | 7 | 433 |
| .kts | 3 | 94 |
| .properties | 1 | 3 |
| .ps1 | 1 | 17 |
| .sh | 1 | 27 |
| .xml | 1 | 72 |
| .yaml | 3 | 147 |

