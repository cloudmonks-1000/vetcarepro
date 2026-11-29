import 'dart:io';
import 'package:get/get.dart';
import 'mqtt_service.dart';

class NetworkService extends GetxController {
  late MqttService _mqttService;

  @override
  void onInit() {
    super.onInit();
    _mqttService = Get.find<MqttService>();
  }

  // Check internet connectivity
  Future<bool> hasInternetConnection() async {
    try {
      final result = await InternetAddress.lookup('google.com');
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } on SocketException catch (_) {
      return false;
    }
  }

  // Get latest sensor data from MQTT
  Map<String, dynamic>? getLatestSensorData() {
    print('🔍 NetworkService: Getting latest sensor data...');
    print('🔍 MQTT connected: ${_mqttService.isConnected}');

    if (!_mqttService.isConnected) {
      print('❌ MQTT not connected, returning null');
      return null;
    }

    final data = _mqttService.getLatestSensorData();
    print('📊 NetworkService: Latest sensor data: $data');
    return data;
  }

  // Get historical data from MQTT message history
  List<Map<String, dynamic>> getHistoricalData({int limit = 50}) {
    if (!_mqttService.isConnected) {
      return [];
    }

    final history = _mqttService.messageHistory;
    if (limit > history.length) {
      return List.from(history);
    }

    return history.take(limit).toList();
  }

  // Check if MQTT is connected
  bool isMqttConnected() {
    return _mqttService.isConnected;
  }

  // Get connection status
  String getConnectionStatus() {
    return _mqttService.getConnectionStatus();
  }

  // Send command to ESP32 via MQTT
  Future<void> sendCommandToEsp32(String command) async {
    if (_mqttService.isConnected) {
      await _mqttService.publishMessage('health/esp32/cmd', command);
    }
  }

  // Get latest raw data from MQTT
  Map<String, dynamic> getLatestRawData() {
    return _mqttService.latestData;
  }
}
