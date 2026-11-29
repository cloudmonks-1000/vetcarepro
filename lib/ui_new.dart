import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'dart:convert';
import 'package:intl/intl.dart';
import 'ble_controller.dart';

class SensorCardConfig {
  final IconData icon;
  final String title;
  final String unit;
  final LinearGradient gradient;

  SensorCardConfig({
    required this.icon,
    required this.title,
    required this.unit,
    required this.gradient,
  });
}

class DeviceDataScreen extends StatelessWidget {
  final BluetoothDevice device;

  const DeviceDataScreen({super.key, required this.device});

  // Sensor card configurations
  Map<String, SensorCardConfig> getSensorConfigs() {
    return {
      "tempf": SensorCardConfig(
        icon: Icons.thermostat,
        title: "Temperature",
        unit: "°F",
        gradient: const LinearGradient(
          colors: [Color(0xFFFF6B6B), Color(0xFFFF8E8E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      "bpm": SensorCardConfig(
        icon: Icons.favorite,
        title: "Heart Rate",
        unit: "BPM",
        gradient: const LinearGradient(
          colors: [Color(0xFFE74C3C), Color(0xFFFF6B9D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      "steps": SensorCardConfig(
        icon: Icons.directions_walk,
        title: "Steps",
        unit: "",
        gradient: const LinearGradient(
          colors: [Color(0xFF4ECDC4), Color(0xFF44A08D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      "spo2": SensorCardConfig(
        icon: Icons.bloodtype,
        title: "SpO2",
        unit: "%",
        gradient: const LinearGradient(
          colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<BleController>(
      init: Get.find<BleController>(),
      builder: (controller) {
        final deviceId = device.remoteId.str;
        final messages = controller.messagesFor(deviceId);

        // Get latest sensor data
        Map<String, dynamic> latestData = {};
        String batteryValue = '';

        if (messages.isNotEmpty) {
          try {
            final rawMsg = messages.last;
            final msgStr = rawMsg.data.trim().replaceAll(RegExp(r'\x00'), '');
            final lastMsg = _parseJson(msgStr);
            if (lastMsg != null) {
              latestData = lastMsg;
              if (lastMsg.containsKey("Batt")) {
                batteryValue = "${lastMsg["Batt"]}V";
              }
            }
          } catch (_) {}
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              controller.displayNameFor(device),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            centerTitle: true,
            elevation: 0,
            backgroundColor: Colors.transparent,
            actions: [
              IconButton(
                onPressed: () async {
                  final alias = await _promptAlias(context,
                      initial: controller.aliasFor(deviceId));
                  if (alias == null) return;
                  controller.setAlias(deviceId, alias);
                },
                icon: const Icon(Icons.edit),
                tooltip: 'Rename',
              ),
              IconButton(
                onPressed: () async {
                  await controller.disconnectDevice(device);
                  Navigator.of(context).pop();
                },
                icon: const Icon(Icons.link_off),
                tooltip: 'Disconnect',
              )
            ],
          ),
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.grey[50]!,
                  Colors.white,
                ],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  // Header with battery and timestamp
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Health Dashboard",
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey[800],
                                ),
                          ),
                          Text(
                            messages.isNotEmpty
                                ? "Updated ${DateFormat('hh:mm a').format(messages.last.timestamp)}"
                                : "No data yet",
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      if (batteryValue.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              vertical: 8, horizontal: 12),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF4CAF50), Color(0xFF8BC34A)],
                            ),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.green.withOpacity(0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.battery_full,
                                  size: 18, color: Colors.white),
                              const SizedBox(width: 6),
                              Text(
                                batteryValue,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Dashboard Grid
                  Expanded(
                    child: _buildDashboard(latestData),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDashboard(Map<String, dynamic> latestData) {
    final configs = getSensorConfigs();

    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 1.1,
      ),
      itemCount: configs.length,
      itemBuilder: (context, index) {
        final sensorKey = configs.keys.elementAt(index);
        final config = configs[sensorKey]!;

        // Get the value for this sensor
        String value = "---";
        String cleanKey = sensorKey.toLowerCase().replaceAll(':', '');

        // Look for the sensor data in latest data
        for (var entry in latestData.entries) {
          String entryKey = entry.key.toLowerCase().replaceAll(':', '');
          if (entryKey == cleanKey) {
            value = entry.value.toString();
            break;
          }
        }

        return _buildSensorCard(config, value);
      },
    );
  }

  Widget _buildSensorCard(SensorCardConfig config, String value) {
    return Container(
      decoration: BoxDecoration(
        gradient: config.gradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: config.gradient.colors.first.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Icon and title
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  config.icon,
                  color: Colors.white,
                  size: 28,
                ),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.trending_up,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ],
            ),

            // Value
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      config.title,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (config.unit.isNotEmpty) ...[
                      const SizedBox(width: 4),
                      Text(
                        config.unit,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.7),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Helper: robust JSON parsing
  Map<String, dynamic>? _parseJson(String msgStr) {
    try {
      return jsonDecode(msgStr);
    } catch (_) {
      // Try to parse key:value pairs
      final normalized =
          msgStr.replaceAll(';', ',').replaceAll('|', ',').replaceAll(' ', '');
      final parts = normalized.split(',');
      final Map<String, dynamic> map = {};
      for (final p in parts) {
        final idx = p.indexOf(':');
        if (idx > 0 && idx < p.length - 1) {
          final key = p.substring(0, idx);
          final valueStr = p.substring(idx + 1);
          final value = _coerceValue(valueStr);
          map[key] = value;
        }
      }
      return map.isNotEmpty ? map : null;
    }
  }

  dynamic _coerceValue(String v) {
    final intVal = int.tryParse(v);
    if (intVal != null) return intVal;
    final doubleVal = double.tryParse(v);
    if (doubleVal != null) return doubleVal;
    final lower = v.toLowerCase();
    if (lower == 'true') return true;
    if (lower == 'false') return false;
    return v;
  }

  Future<String?> _promptAlias(BuildContext context,
      {String initial = ''}) async {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Device Alias'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'Enter device name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
