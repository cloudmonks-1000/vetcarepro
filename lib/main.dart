import 'package:bluetoothapp/ble_controller.dart';
import 'package:bluetoothapp/network_service.dart';
import 'package:bluetoothapp/mqtt_service.dart';
import 'package:bluetoothapp/connectivity_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import 'chatbot_screen.dart';
import 'logs.dart';

class VetColors {
  static const primaryBlue = Color(0xFF2E86AB);
  static const secondaryTeal = Color(0xFF0FA3B1);
  static const accentGreen = Color(0xFF4ECDC4);
  static const warningOrange = Color(0xFFF9844A);
  static const errorRed = Color(0xFFE74C3C);
  static const backgroundGrey = Color(0xFFF8FAFC);
  static const cardWhite = Color(0xFFFFFFFF);
  static const textDark = Color(0xFF2D3748);
  static const textLight = Color(0xFF718096);
}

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

void main() {
  Get.put(BleController(), permanent: true);
  Get.put(MqttService(), permanent: true);
  Get.put(NetworkService(), permanent: true);
  Get.put(ConnectivityService(), permanent: true);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'VetCare Pro - AI Monitoring',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: VetColors.primaryBlue,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: VetColors.backgroundGrey,
        appBarTheme: const AppBarTheme(
          backgroundColor: VetColors.primaryBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
        ),
        cardTheme: CardThemeData(
          color: VetColors.cardWhite,
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: VetColors.secondaryTeal,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
      home: const MyHomePage(),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  void _showScanDialog(BleController controller) {
    showDialog(
      context: context,
      builder: (BuildContext context) =>
          _ScanDevicesDialog(controller: controller),
    );
  }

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
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.pets, size: 24),
            ),
            const SizedBox(width: 12),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "VetCare Pro",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                Text(
                  "IoT Health Monitor",
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w300),
                ),
              ],
            ),
          ],
        ),
        actions: [
          // Internet Toggle Button
          GetBuilder<ConnectivityService>(
            builder: (connectivityService) => Container(
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: connectivityService.isEnabled
                    ? Colors.white.withOpacity(0.2)
                    : Colors.red.withOpacity(0.3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: IconButton(
                tooltip: connectivityService.isEnabled
                    ? 'Disable Internet'
                    : 'Enable Internet',
                icon: Icon(
                  connectivityService.isEnabled ? Icons.wifi : Icons.wifi_off,
                  color: connectivityService.isEnabled
                      ? Colors.white
                      : Colors.red[300],
                ),
                onPressed: () {
                  connectivityService.toggleInternetConnection();
                },
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              tooltip: 'Scan Devices',
              icon: const Icon(Icons.bluetooth_searching),
              onPressed: () => _showScanDialog(Get.find<BleController>()),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              tooltip: 'Health Records',
              icon: const Icon(Icons.analytics_outlined),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const LogsScreen()),
                );
              },
            ),
          )
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: VetColors.secondaryTeal,
        tooltip: 'Chatbot',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ChatbotScreen()),
        ),
        child: const Icon(Icons.smart_toy, color: Colors.white),
      ),
      body: GetBuilder<BleController>(
        builder: (BleController controller) {
          // Find connected device
          BluetoothDevice? connectedDevice;

          // Check for connected devices from scan results
          return StreamBuilder<List<ScanResult>>(
            stream: controller.scanResults,
            builder: (context, snapshot) {
              if (snapshot.hasData) {
                for (var result in snapshot.data!) {
                  if (controller.connectionStateFor(result.device) ==
                      BluetoothConnectionState.connected) {
                    connectedDevice = result.device;
                    break;
                  }
                }
              }

              // Also check logged devices for data
              if (connectedDevice == null) {
                final loggedIds = controller.loggedDeviceIds;
                if (loggedIds.isNotEmpty) {
                  // Use the first logged device ID to show dashboard
                  final deviceId = loggedIds.first;
                  final messages = controller.messagesFor(deviceId);
                  if (messages.isNotEmpty) {
                    // Show dashboard with device ID
                    // Show dashboard using device ID
                    return _buildIntegratedDashboard(controller, null,
                        deviceId: deviceId);
                  }
                }
              }

              if (connectedDevice != null) {
                // Show integrated dashboard
                return _buildIntegratedDashboard(controller, connectedDevice!);
              } else {
                // Check if we have MQTT data available
                final networkService = Get.find<NetworkService>();
                final connectivityService = Get.find<ConnectivityService>();

                // Use GetBuilder to listen to MQTT updates
                return GetBuilder<MqttService>(
                  builder: (mqttService) {
                    // Check if we have MQTT data available
                    bool hasMqttData = connectivityService.isEnabled &&
                        connectivityService.isConnected &&
                        mqttService.isConnected &&
                        networkService.getLatestSensorData() != null;

                    // Check if we have Bluetooth data available
                    bool hasBluetoothData =
                        controller.loggedDeviceIds.isNotEmpty;

                    if (hasMqttData) {
                      // Show dashboard with MQTT data
                      return _buildIntegratedDashboard(controller, null,
                          deviceId: 'mqtt_device');
                    } else if (hasBluetoothData) {
                      // Show dashboard with Bluetooth data
                      final deviceId = controller.loggedDeviceIds.first;
                      return _buildIntegratedDashboard(controller, null,
                          deviceId: deviceId);
                    } else {
                      // Show connection screen
                      return _buildConnectionScreen(controller);
                    }
                  },
                );
              }
            },
          );
        },
      ),
    );
  }

  Widget _buildConnectionScreen(BleController controller) {
    final connectivityService = Get.find<ConnectivityService>();
    final mqttService = Get.find<MqttService>();

    return Obx(() => SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 90),
            child: Column(
              children: [
                // Welcome Header
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [VetColors.primaryBlue, VetColors.secondaryTeal],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: VetColors.primaryBlue.withOpacity(0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.pets,
                        color: Colors.white,
                        size: 48,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        "IoT Pet Health Monitoring",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "Connect your pet's wearable device to start monitoring vital signs in real-time",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: FilledButton.icon(
                          onPressed: () => _showScanDialog(controller),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 12),
                          ),
                          icon: const Icon(Icons.bluetooth_searching,
                              color: Colors.white),
                          label: const Text(
                            "Find Pet Monitors",
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Features Grid
                _buildFeatureGrid(),

                // Internet & MQTT Status Card
                const SizedBox(height: 24),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: connectivityService.isEnabled
                        ? (mqttService.isConnected
                            ? VetColors.accentGreen.withOpacity(0.1)
                            : VetColors.warningOrange.withOpacity(0.1))
                        : VetColors.errorRed.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: connectivityService.isEnabled
                          ? (mqttService.isConnected
                              ? VetColors.accentGreen
                              : VetColors.warningOrange)
                          : VetColors.errorRed,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        connectivityService.isEnabled
                            ? (mqttService.isConnected
                                ? Icons.cloud_done
                                : Icons.cloud_off)
                            : Icons.wifi_off,
                        color: connectivityService.isEnabled
                            ? (mqttService.isConnected
                                ? VetColors.accentGreen
                                : VetColors.warningOrange)
                            : VetColors.errorRed,
                        size: 32,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              connectivityService.isEnabled
                                  ? (mqttService.isConnected
                                      ? "MQTT Server Connected"
                                      : "Internet Enabled - MQTT Disconnected")
                                  : "Internet Disabled",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: connectivityService.isEnabled
                                    ? (mqttService.isConnected
                                        ? VetColors.accentGreen
                                        : VetColors.warningOrange)
                                    : VetColors.errorRed,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              connectivityService.isEnabled
                                  ? (mqttService.isConnected
                                      ? "Receiving data from ESP32 via MQTT"
                                      : "Waiting for MQTT connection...")
                                  : "Tap WiFi button to enable internet",
                              style: const TextStyle(
                                fontSize: 14,
                                color: VetColors.textLight,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ));
  }

  Widget _buildFeatureGrid() {
    final features = [
      {
        'icon': Icons.favorite,
        'title': 'Heart Rate',
        'desc': 'Real-time cardiac monitoring',
        'color': VetColors.errorRed,
      },
      {
        'icon': Icons.thermostat,
        'title': 'Temperature',
        'desc': 'Body temperature tracking',
        'color': VetColors.warningOrange,
      },
      {
        'icon': Icons.directions_walk,
        'title': 'Activity',
        'desc': 'Steps and movement data',
        'color': VetColors.accentGreen,
      },
      {
        'icon': Icons.bloodtype,
        'title': 'SpO2',
        'desc': 'Blood oxygen levels',
        'color': VetColors.primaryBlue,
      },
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 1.2,
      ),
      itemCount: features.length,
      itemBuilder: (context, index) {
        final feature = features[index];
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: VetColors.cardWhite,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: (feature['color'] as Color).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  feature['icon'] as IconData,
                  color: feature['color'] as Color,
                  size: 24,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                feature['title'] as String,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: VetColors.textDark,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                feature['desc'] as String,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: VetColors.textLight,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildIntegratedDashboard(
      BleController controller, BluetoothDevice? device,
      {String? deviceId}) {
    final String actualDeviceId = deviceId ?? device!.remoteId.str;
    final messages = controller.messagesFor(actualDeviceId);
    final networkService = Get.find<NetworkService>();
    final connectivityService = Get.find<ConnectivityService>();

    return GetBuilder<MqttService>(
      builder: (mqttService) {
        // Get latest sensor data - prioritize MQTT if internet is available
        Map<String, dynamic> latestData = {};
        String batteryValue = '';
        String dataSource = 'Bluetooth';
        String connectionStatus = 'Bluetooth Connected';

        // Check if we should use MQTT data
        print('🔍 Dashboard: Checking data sources...');
        print('🔍 Internet enabled: ${connectivityService.isEnabled}');
        print('🔍 Internet connected: ${connectivityService.isConnected}');
        print(
            '🔍 Internet connection type: ${connectivityService.connectionType}');
        print('🔍 MQTT connected: ${mqttService.isConnected}');

        // Only use MQTT data if internet is enabled AND connected AND MQTT is connected
        if (connectivityService.isEnabled &&
            connectivityService.isConnected &&
            mqttService.isConnected) {
          print(
              '✅ Both internet and MQTT connected, trying to get MQTT data...');
          final mqttData = networkService.getLatestSensorData();
          print('📊 MQTT data received: $mqttData');

          if (mqttData != null && mqttData.isNotEmpty) {
            latestData = mqttData;
            dataSource = 'MQTT Server';
            connectionStatus = networkService.getConnectionStatus();
            print('✅ Using MQTT data: $latestData');
          } else {
            print('❌ MQTT data is null or empty, falling back to Bluetooth');
          }
        } else {
          print('❌ Internet disabled or not connected, using Bluetooth data');
        }

        // Always try Bluetooth data as fallback or primary source
        print('🔍 Checking Bluetooth data for device: $actualDeviceId');
        print('🔍 Messages count: ${messages.length}');
        if (latestData.isEmpty && messages.isNotEmpty) {
          print('🔍 Trying to parse Bluetooth data...');
          // Use the new helper method to get parsed data directly
          final parsed = controller.getParsedData(actualDeviceId);
          print('🔍 getParsedData returned: $parsed');
          if (parsed != null && parsed.isNotEmpty) {
            latestData = parsed;
            dataSource = 'Bluetooth';
            connectionStatus = 'Bluetooth Connected';
            if (parsed.containsKey("Batt")) {
              batteryValue = "${parsed["Batt"]}V";
            }
            print('✅ Using Bluetooth data: $latestData');
          } else {
            // Fallback to old parsing method if helper fails
            print('🔍 getParsedData failed, trying fallback parsing...');
            try {
              final rawMsg = messages.last;
              print('🔍 Raw message data length: ${rawMsg.data.length}');
              print(
                  '🔍 Raw message data preview: ${rawMsg.data.substring(0, rawMsg.data.length > 200 ? 200 : rawMsg.data.length)}');
              final msgStr = rawMsg.data.trim().replaceAll(RegExp(r'\x00'), '');
              print('🔍 Cleaned message string length: ${msgStr.length}');
              final lastMsg = _parseJson(msgStr);
              print('🔍 Parsed JSON result: $lastMsg');
              if (lastMsg != null) {
                latestData = lastMsg;
                dataSource = 'Bluetooth';
                connectionStatus = 'Bluetooth Connected';
                if (lastMsg.containsKey("Batt")) {
                  batteryValue = "${lastMsg["Batt"]}V";
                }
                print('✅ Using fallback parsed data: $latestData');
              } else {
                print('⚠️ _parseJson returned null');
              }
            } catch (e) {
              print('❌ Error parsing Bluetooth data: $e');
              print('❌ Stack trace: ${StackTrace.current}');
            }
          }
        } else if (messages.isEmpty) {
          print('⚠️ No messages available for device: $actualDeviceId');
        } else {
          print('⚠️ latestData is not empty, skipping Bluetooth parsing');
        }

        return SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 90),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Device Status Header
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [VetColors.accentGreen, VetColors.secondaryTeal],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: VetColors.accentGreen.withOpacity(0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.pets,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  dataSource == 'MQTT Server'
                                      ? Icons.cloud_done
                                      : Icons.bluetooth_connected,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  dataSource.toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              device != null
                                  ? controller.displayNameFor(device)
                                  : controller
                                          .aliasFor(actualDeviceId)
                                          .isNotEmpty
                                      ? controller.aliasFor(actualDeviceId)
                                      : "Pet Monitor",
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              dataSource == 'MQTT Server'
                                  ? connectionStatus
                                  : (messages.isNotEmpty
                                      ? "Last updated: ${DateFormat('hh:mm a').format(messages.last.timestamp)}"
                                      : "Waiting for data..."),
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.9),
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (batteryValue.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.battery_full,
                                  size: 16, color: Colors.white),
                              const SizedBox(width: 4),
                              Text(
                                batteryValue,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Health Metrics Title
                const Text(
                  "Real-time Health Metrics",
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: VetColors.textDark,
                  ),
                ),
                const SizedBox(height: 16),

                // Dashboard Grid
                _buildHealthDashboard(latestData),

                const SizedBox(height: 24),

                // Quick Actions
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: VetColors.cardWhite,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: InkWell(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const LogsScreen()),
                            );
                          },
                          child: Column(
                            children: [
                              Icon(
                                Icons.analytics,
                                color: VetColors.primaryBlue,
                                size: 32,
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                "View Records",
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: VetColors.textDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: VetColors.cardWhite,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: InkWell(
                          onTap: () => _showScanDialog(controller),
                          child: Column(
                            children: [
                              Icon(
                                Icons.bluetooth_searching,
                                color: VetColors.accentGreen,
                                size: 32,
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                "Add Device",
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: VetColors.textDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHealthDashboard(Map<String, dynamic> latestData) {
    final configs = getSensorConfigs();

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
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
                  child: const Icon(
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
}

// Scan Devices Dialog
class _ScanDevicesDialog extends StatefulWidget {
  final BleController controller;

  const _ScanDevicesDialog({required this.controller});

  @override
  State<_ScanDevicesDialog> createState() => _ScanDevicesDialogState();
}

class _ScanDevicesDialogState extends State<_ScanDevicesDialog> {
  @override
  void initState() {
    super.initState();
    widget.controller.scanDevices();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Container(
        width: double.maxFinite,
        constraints: const BoxConstraints(maxHeight: 500),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: VetColors.primaryBlue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.bluetooth_searching,
                    color: VetColors.primaryBlue,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    "Scan for Pet Monitors",
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: VetColors.textDark,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Device List
            Flexible(
              child: StreamBuilder<List<ScanResult>>(
                stream: widget.controller.scanResults,
                builder: (context, snapshot) {
                  if (snapshot.hasData && snapshot.data!.isNotEmpty) {
                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: snapshot.data!.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final data = snapshot.data![index];
                        final device = data.device;
                        final state =
                            widget.controller.connectionStateFor(device);

                        return Container(
                          decoration: BoxDecoration(
                            color: VetColors.backgroundGrey,
                            borderRadius: BorderRadius.circular(12),
                            border: state == BluetoothConnectionState.connected
                                ? Border.all(
                                    color: VetColors.accentGreen, width: 2)
                                : null,
                          ),
                          child: ListTile(
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: state ==
                                          BluetoothConnectionState.connected
                                      ? [
                                          VetColors.accentGreen,
                                          VetColors.secondaryTeal
                                        ]
                                      : [
                                          VetColors.primaryBlue,
                                          VetColors.secondaryTeal
                                        ],
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.pets,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              widget.controller.displayNameFor(device),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              '${device.remoteId.str.substring(0, 8)}... • RSSI ${data.rssi}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing:
                                state == BluetoothConnectionState.connected
                                    ? const Icon(Icons.check_circle,
                                        color: VetColors.accentGreen)
                                    : const Icon(Icons.bluetooth),
                            onTap: () async {
                              if (state != BluetoothConnectionState.connected) {
                                final ok = await widget.controller
                                    .connectToDevice(device);
                                if (ok) {
                                  Navigator.pop(context, device);
                                }
                              } else {
                                Navigator.pop(context, device);
                              }
                            },
                          ),
                        );
                      },
                    );
                  } else {
                    return Container(
                      padding: const EdgeInsets.all(40),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(
                            color: VetColors.primaryBlue,
                          ),
                          SizedBox(height: 16),
                          Text(
                            "Scanning for devices...",
                            style: TextStyle(
                              color: VetColors.textLight,
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                },
              ),
            ),

            const SizedBox(height: 16),

            // Scan Button
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => widget.controller.scanDevices(),
                icon: const Icon(Icons.refresh),
                label: const Text("Refresh Scan"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}