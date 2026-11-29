import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'dart:io';
import 'dart:convert';
import 'package:path_provider/path_provider.dart';
import 'ble_controller.dart';
import 'mqtt_service.dart';
import 'main.dart'; // for VetColors

class LogsScreen extends StatefulWidget {
  const LogsScreen({super.key});

  @override
  State<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends State<LogsScreen> {
  List<Map<String, dynamic>> offlineData = [];
  bool isLoadingSdData = false;

  @override
  void initState() {
    super.initState();
    _loadOfflineData();
  }

  Future<void> _loadOfflineData() async {
    setState(() {
      isLoadingSdData = true;
    });

    try {
      List<Map<String, dynamic>> allData = [];

      // Try multiple SD card paths
      List<String> possiblePaths = [
        '/storage/emulated/0', // Internal storage
        '/storage/sdcard1', // External SD card (common path)
        '/storage/extSdCard', // External SD card (alternative)
        '/storage/0000-0000', // External SD card (some devices)
        '/sdcard', // Root SD card path
      ];

      // Also try getExternalStorageDirectory
      try {
        Directory? extDir = await getExternalStorageDirectory();
        if (extDir != null) {
          String extPath = extDir.path;
          // Remove /Android/data/... part to get root
          if (extPath.contains('/Android/data/')) {
            extPath = extPath.substring(0, extPath.indexOf('/Android/data/'));
          }
          if (!possiblePaths.contains(extPath)) {
            possiblePaths.insert(0, extPath);
          }
        }
      } catch (e) {
        debugPrint('⚠️ Could not get external storage directory: $e');
      }

      // Try to find CSV files in common locations
      for (String basePath in possiblePaths) {
        try {
          Directory dir = Directory(basePath);
          if (await dir.exists()) {
            debugPrint('📂 Checking path: $basePath');

            // Look for health_log.csv in root (priority file)
            File healthLogFile = File('$basePath/health_log.csv');
            if (await healthLogFile.exists()) {
              debugPrint('✅ Found health_log.csv at: ${healthLogFile.path}');
              final data = await _readCsvFile(healthLogFile);
              allData.addAll(data);
            }

            // Also check for mqtt_log.csv (backward compatibility)
            File mqttLogFile = File('$basePath/mqtt_log.csv');
            if (await mqttLogFile.exists()) {
              debugPrint('✅ Found mqtt_log.csv at: ${mqttLogFile.path}');
              final data = await _readCsvFile(mqttLogFile);
              allData.addAll(data);
            }

            // Also check subdirectories for health_log.csv
            try {
              await for (var entity in dir.list(recursive: true)) {
                if (entity is File) {
                  final fileName = entity.path.split('/').last.toLowerCase();
                  // Prioritize health_log.csv
                  if (fileName == 'health_log.csv') {
                    debugPrint('✅ Found health_log.csv at: ${entity.path}');
                    final data = await _readCsvFile(entity);
                    allData.addAll(data);
                  } else if (entity.path.endsWith('.csv') &&
                      fileName != 'mqtt_log.csv') {
                    debugPrint('✅ Found CSV file: ${entity.path}');
                    final data = await _readCsvFile(entity);
                    allData.addAll(data);
                  }
                }
              }
            } catch (e) {
              debugPrint('⚠️ Could not list directory: $e');
            }
          }
        } catch (e) {
          debugPrint('⚠️ Error accessing path $basePath: $e');
        }
      }

      // Remove duplicates based on Time field
      final uniqueData = <String, Map<String, dynamic>>{};
      for (var item in allData) {
        final timeKey = item['Time']?.toString() ?? '';
        if (timeKey.isNotEmpty && !uniqueData.containsKey(timeKey)) {
          uniqueData[timeKey] = item;
        }
      }

      setState(() {
        offlineData = uniqueData.values.toList();
        isLoadingSdData = false;
      });

      debugPrint('✅ Loaded ${offlineData.length} records from SD card');
    } catch (e) {
      debugPrint('❌ Error loading offline data: $e');
      setState(() {
        isLoadingSdData = false;
      });
    }
  }

  Future<List<Map<String, dynamic>>> _readCsvFile(File file) async {
    try {
      final lines = await file.readAsLines();
      if (lines.length <= 1) return [];

      final dataLines = lines.skip(1).toList();
      final parsed = dataLines
          .map<Map<String, dynamic>>((line) {
            // Handle CSV with quoted values
            final parts = _parseCsvLine(line);
            if (parts.length >= 8) {
              return {
                'Time': parts[0].trim(),
                'BPM': parts[1].trim(),
                'SpO2': parts[2].trim(),
                'Steps': parts[3].trim(),
                'Pitch': parts[4].trim(),
                'Roll': parts[5].trim(),
                'Batt': parts[6].trim(),
                'TempF': parts[7].trim(),
              };
            } else if (parts.length >= 1) {
              // Try to parse as JSON if CSV parsing fails
              try {
                final jsonData = jsonDecode(line);
                if (jsonData is Map<String, dynamic>) {
                  return jsonData;
                }
              } catch (e) {
                // Not JSON, continue
              }
            }
            return <String, dynamic>{};
          })
          .where((e) => e.isNotEmpty)
          .toList();

      return parsed;
    } catch (e) {
      debugPrint('❌ Error reading CSV file ${file.path}: $e');
      return [];
    }
  }

  List<String> _parseCsvLine(String line) {
    List<String> result = [];
    String current = '';
    bool inQuotes = false;

    for (int i = 0; i < line.length; i++) {
      if (line[i] == '"') {
        inQuotes = !inQuotes;
      } else if (line[i] == ',' && !inQuotes) {
        result.add(current);
        current = '';
      } else {
        current += line[i];
      }
    }
    result.add(current);
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<BleController>(builder: (controller) {
      final ids = controller.loggedDeviceIds;
      final mqttService = Get.find<MqttService>();
      final mqttMessages = mqttService.messageHistory;

      final allDeviceIds = List<String>.from(ids);
      if (mqttMessages.isNotEmpty) allDeviceIds.add('MQTT_Server');

      return Scaffold(
        appBar: AppBar(
          title: const Text('Health Logs',
              style: TextStyle(fontWeight: FontWeight.bold)),
          centerTitle: true,
          actions: [
            IconButton(
              icon: isLoadingSdData
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
              onPressed: isLoadingSdData ? null : () => _loadOfflineData(),
              tooltip: 'Refresh SD Card Data',
            ),
          ],
        ),
        body: allDeviceIds.isEmpty && offlineData.isEmpty && !isLoadingSdData
            ? const Center(
                child: Text(
                  'No Health Records Yet',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  if (allDeviceIds.isNotEmpty)
                    ...allDeviceIds.map(
                        (id) => _buildDeviceTile(id, controller, mqttService)),
                  // SD Card Data Tile
                  Card(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    elevation: 3,
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: isLoadingSdData
                          ? const SizedBox(
                              width: 36,
                              height: 36,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: VetColors.primaryBlue,
                              ),
                            )
                          : const Icon(Icons.sd_card,
                              color: VetColors.primaryBlue, size: 36),
                      title: const Text("SD Card Data",
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: VetColors.textDark),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1),
                      subtitle: isLoadingSdData
                          ? const Text("Loading SD card data...",
                              overflow: TextOverflow.ellipsis, maxLines: 2)
                          : offlineData.isEmpty
                              ? const Text("No data found in SD card",
                                  overflow: TextOverflow.ellipsis, maxLines: 2)
                              : _buildSdCardSubtitle(offlineData),
                      isThreeLine: false,
                      trailing: offlineData.isEmpty
                          ? IconButton(
                              icon: const Icon(Icons.refresh,
                                  color: VetColors.primaryBlue),
                              onPressed: () => _loadOfflineData(),
                              tooltip: 'Refresh SD Card',
                            )
                          : const Icon(Icons.chevron_right,
                              color: VetColors.primaryBlue),
                      onTap: offlineData.isEmpty
                          ? () => _loadOfflineData()
                          : () {
                              Get.to(() => SdLogsScreen(data: offlineData));
                            },
                    ),
                  ),
                ],
              ),
      );
    });
  }

  Widget _buildDeviceTile(
      String id, BleController controller, MqttService mqttService) {
    List<dynamic> messages;
    dynamic lastMessage;

    if (id == 'MQTT_Server') {
      messages = mqttService.messageHistory;
      lastMessage = messages.isNotEmpty ? messages.last : null;
    } else {
      messages = controller.messagesFor(id);
      lastMessage = messages.isNotEmpty ? messages.last : null;
    }

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 3,
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Icon(
          id == 'MQTT_Server' ? Icons.cloud : Icons.bluetooth,
          color: VetColors.primaryBlue,
          size: 36,
        ),
        title: Text(
          id,
          style: const TextStyle(
              fontWeight: FontWeight.bold, color: VetColors.textDark),
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        ),
        subtitle: lastMessage != null
            ? _buildSubtitle(id, lastMessage)
            : const Text('No recent data',
                overflow: TextOverflow.ellipsis, maxLines: 2),
        isThreeLine: false,
        trailing: const Icon(Icons.chevron_right, color: VetColors.primaryBlue),
        onTap: () {
          Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => DeviceLogsScreen(deviceId: id)));
        },
      ),
    );
  }

  Widget _buildSdCardSubtitle(List<Map<String, dynamic>> data) {
    if (data.isEmpty) {
      return const Text("No data found in SD card",
          overflow: TextOverflow.ellipsis, maxLines: 2);
    }

    final lastRecord = data.last;
    final bpm = lastRecord['BPM'] ?? lastRecord['heartrate'];
    final spo2 = lastRecord['SpO2'] ?? lastRecord['spo2'];
    final tempF = lastRecord['TempF'];
    final steps = lastRecord['Steps'];
    final pitch = lastRecord['Pitch'];
    final roll = lastRecord['Roll'];
    final batt = lastRecord['Batt'];

    final summary = [
      if (bpm != null) 'BPM: $bpm',
      if (spo2 != null) 'SpO₂: $spo2%',
      if (tempF != null) 'TempF: $tempF',
      if (steps != null) 'Steps: $steps',
      if (pitch != null) 'Pitch: $pitch',
      if (roll != null) 'Roll: $roll',
      if (batt != null) 'Batt: $batt',
    ].join('  •  ');

    final recordCount = '${data.length} records';
    if (summary.isNotEmpty) {
      return Text('$summary  •  $recordCount',
          overflow: TextOverflow.ellipsis, maxLines: 2);
    } else {
      return Text(recordCount, overflow: TextOverflow.ellipsis, maxLines: 2);
    }
  }

  Widget _buildSubtitle(String id, dynamic lastMessage) {
    Map<String, dynamic> data = {};

    if (id == 'MQTT_Server') {
      data = (lastMessage is Map<String, dynamic>)
          ? (lastMessage['data'] as Map<String, dynamic>? ?? {})
          : {};
    } else {
      // Bluetooth data - lastMessage is BleMessage object
      if (lastMessage is BleMessage) {
        try {
          final parsed = jsonDecode(lastMessage.data) as Map<String, dynamic>?;
          if (parsed != null) {
            data = parsed;
          }
        } catch (e) {
          // If parsing fails, show raw data
          final rawData = lastMessage.data;
          final displayData =
              rawData.length > 50 ? '${rawData.substring(0, 47)}...' : rawData;
          return Text('Raw: $displayData',
              overflow: TextOverflow.ellipsis, maxLines: 2);
        }
      } else if (lastMessage is Map<String, dynamic>) {
        // Fallback: try to get data from map
        final messageData = lastMessage['data'];
        if (messageData is String) {
          try {
            final parsed = jsonDecode(messageData) as Map<String, dynamic>?;
            if (parsed != null) {
              data = parsed;
            }
          } catch (e) {
            final messageStr = lastMessage.toString();
            final displayStr = messageStr.length > 100
                ? '${messageStr.substring(0, 97)}...'
                : messageStr;
            return Text('Last: $displayStr',
                overflow: TextOverflow.ellipsis, maxLines: 2);
          }
        } else if (messageData is Map<String, dynamic>) {
          data = messageData;
        }
      }
    }

    // Extract common fields
    final bpm = data['BPM'] ?? data['heartrate'];
    final spo2 = data['SpO2'] ?? data['spo2'];
    final tempF = data['TempF'];
    final steps = data['Steps'];
    final pitch = data['Pitch'];
    final roll = data['Roll'];
    final batt = data['Batt'];

    final summary = [
      if (bpm != null) 'BPM: $bpm',
      if (spo2 != null) 'SpO₂: $spo2%',
      if (tempF != null) 'TempF: $tempF',
      if (steps != null) 'Steps: $steps',
      if (pitch != null) 'Pitch: $pitch',
      if (roll != null) 'Roll: $roll',
      if (batt != null) 'Batt: $batt',
    ].join('  •  ');

    if (summary.isNotEmpty) {
      return Text(summary, overflow: TextOverflow.ellipsis, maxLines: 2);
    } else if (id == 'MQTT_Server') {
      return const Text('MQTT Data Received',
          overflow: TextOverflow.ellipsis, maxLines: 2);
    } else {
      final messageStr = lastMessage.toString();
      final displayStr = messageStr.length > 100
          ? '${messageStr.substring(0, 97)}...'
          : messageStr;
      return Text('Last: $displayStr',
          overflow: TextOverflow.ellipsis, maxLines: 2);
    }
  }
}

// 🧾 SD Card CSV Data Screen
class SdLogsScreen extends StatelessWidget {
  final List<Map<String, dynamic>> data;
  const SdLogsScreen({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return Scaffold(
        appBar: AppBar(
            title: const Text("Offline SD Card Data",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
        body: const Center(child: Text("No data found in SD card")),
      );
    }

    final columns = data.first.keys.toList();
    return Scaffold(
      appBar: AppBar(
          title: const Text("Offline SD Card Data",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
      body: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: DataTable(
              headingRowColor: WidgetStateColor.resolveWith(
                  (states) => VetColors.primaryBlue.withOpacity(0.1)),
              headingRowHeight: 50,
              dataRowMinHeight: 40,
              dataRowMaxHeight: 80,
              columnSpacing: 20,
              columns: [
                const DataColumn(
                    label: Text('#',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                        overflow: TextOverflow.ellipsis)),
                ...columns.map((c) => DataColumn(
                    label: Text(c,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                        overflow: TextOverflow.ellipsis))),
              ],
              rows: List.generate(data.length, (i) {
                final row = data[i];
                return DataRow(
                  cells: [
                    DataCell(Text('${i + 1}',
                        style: const TextStyle(fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis)),
                    ...columns.map((c) {
                      final value = row[c];
                      String displayValue = value?.toString() ?? '';
                      // Truncate long values
                      if (displayValue.length > 30) {
                        displayValue = '${displayValue.substring(0, 27)}...';
                      }
                      return DataCell(
                        Tooltip(
                          message: value?.toString() ?? '',
                          child: Text(displayValue,
                              style: const TextStyle(fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 2),
                        ),
                      );
                    }),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

// 🔍 Device Logs Screen (for MQTT/Bluetooth live data)
class DeviceLogsScreen extends StatelessWidget {
  final String deviceId;
  const DeviceLogsScreen({super.key, required this.deviceId});

  @override
  Widget build(BuildContext context) {
    final bleController = Get.find<BleController>();
    final mqttService = Get.find<MqttService>();

    List logs = [];
    if (deviceId == 'MQTT_Server') {
      logs = mqttService.messageHistory;
    } else {
      logs = bleController.messagesFor(deviceId);
    }

    if (logs.isEmpty) {
      return Scaffold(
        appBar: AppBar(
            title: Text("$deviceId Logs",
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold))),
        body: const Center(child: Text("No logs found")),
      );
    }

    // Parse logs into structured data
    List<Map<String, dynamic>> tableData = [];
    Set<String> allKeys = {};

    for (var entry in logs) {
      Map<String, dynamic> row = {};
      String timestamp = "";

      if (entry is BleMessage) {
        // Bluetooth message - parse JSON from data field
        timestamp = entry.timestamp.toIso8601String();
        try {
          final parsed = jsonDecode(entry.data) as Map<String, dynamic>?;
          if (parsed != null) {
            row = parsed;
          } else {
            row = {'Raw Data': entry.data};
          }
        } catch (e) {
          row = {'Raw Data': entry.data};
        }
      } else if (entry is Map<String, dynamic>) {
        // MQTT message or other map structure
        final data = entry['data'];
        if (data is Map<String, dynamic>) {
          row = Map<String, dynamic>.from(data);
        } else if (data is String) {
          // Try to parse JSON string
          try {
            final parsed = jsonDecode(data) as Map<String, dynamic>?;
            if (parsed != null) {
              row = parsed;
            } else {
              row = {'Raw Data': data};
            }
          } catch (e) {
            row = {'Raw Data': data.toString()};
          }
        } else {
          row = {'Data': data.toString()};
        }
        timestamp = entry['timestamp']?.toString() ?? '';
      } else {
        row = {'Message': entry.toString()};
      }

      if (timestamp.isNotEmpty) {
        row['Timestamp'] = timestamp;
      }

      allKeys.addAll(row.keys);
      tableData.add(row);
    }

    // Sort keys: Timestamp first, then alphabetically
    final sortedKeys = allKeys.toList()
      ..sort((a, b) {
        if (a == 'Timestamp') return -1;
        if (b == 'Timestamp') return 1;
        return a.compareTo(b);
      });

    return Scaffold(
      appBar: AppBar(
          title: Text("$deviceId Logs",
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
      body: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: DataTable(
              headingRowColor: WidgetStateColor.resolveWith(
                  (states) => VetColors.primaryBlue.withOpacity(0.1)),
              headingRowHeight: 50,
              dataRowMinHeight: 40,
              dataRowMaxHeight: 80,
              columnSpacing: 20,
              columns: [
                const DataColumn(
                    label: Text('#',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14))),
                ...sortedKeys.map((key) => DataColumn(
                    label: Text(key,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14)))),
              ],
              rows: List.generate(tableData.length, (index) {
                final row = tableData[index];
                return DataRow(
                  cells: [
                    DataCell(Text('${index + 1}',
                        style: const TextStyle(fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis)),
                    ...sortedKeys.map((key) {
                      final value = row[key];
                      String displayValue = value?.toString() ?? '';
                      // Truncate long values
                      if (displayValue.length > 30) {
                        displayValue = '${displayValue.substring(0, 27)}...';
                      }
                      return DataCell(
                        Tooltip(
                          message: value?.toString() ?? '',
                          child: Text(displayValue,
                              style: const TextStyle(fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 2),
                        ),
                      );
                    }),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
