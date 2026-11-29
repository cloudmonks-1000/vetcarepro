import 'dart:async';
import 'dart:io';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'mqtt_service.dart';

class ConnectivityService extends GetxController {
  static ConnectivityService get to => Get.find();

  final RxBool _isConnected = false.obs;
  final RxString _connectionType = 'none'.obs;
  final RxBool _isEnabled = true.obs;

  Timer? _connectivityTimer;

  bool get isConnected => _isEnabled.value ? _isConnected.value : false;
  String get connectionType => _connectionType.value;
  bool get isEnabled => _isEnabled.value;

  @override
  void onInit() {
    super.onInit();
    startConnectivityCheck();
  }

  @override
  void onClose() {
    _connectivityTimer?.cancel();
    super.onClose();
  }

  void startConnectivityCheck() {
    // Check connectivity immediately
    _checkConnectivity();

    // Check every 5 seconds
    _connectivityTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_isEnabled.value) {
        _checkConnectivity();
      }
    });
  }

  void toggleInternetConnection() {
    _isEnabled.value = !_isEnabled.value;
    print(
        '🌐 Internet connection ${_isEnabled.value ? "enabled" : "disabled"}');
    print(
        '🌐 Current status - Enabled: ${_isEnabled.value}, Connected: ${_isConnected.value}');
    print('🌐 Connection type: ${_connectionType.value}');

    if (_isEnabled.value) {
      print('🔄 Internet enabled - checking connectivity...');
      _checkConnectivity();
    } else {
      print('❌ Internet disabled - setting to disconnected');
      _isConnected.value = false;
      _connectionType.value = 'none';
      print('❌ Internet status updated - Connected: ${_isConnected.value}');

      // Force MQTT to disconnect when internet is disabled
      try {
        final mqttService = Get.find<MqttService>();
        if (mqttService.isConnected) {
          print('🔌 Disconnecting MQTT due to internet being disabled');
          mqttService.disconnect();
        }
      } catch (e) {
        print('❌ Error disconnecting MQTT: $e');
      }
    }
  }

  Future<void> _checkConnectivity() async {
    try {
      print('🔍 Checking internet connectivity...');

      // Try multiple methods to check internet connectivity
      bool isConnected = false;

      // Method 1: Try Google DNS
      try {
        final result = await InternetAddress.lookup('8.8.8.8');
        isConnected = result.isNotEmpty && result[0].rawAddress.isNotEmpty;
        print('📡 Google DNS check: $isConnected');
      } catch (e) {
        print('❌ Google DNS failed: $e');
      }

      // Method 2: Try Cloudflare DNS if Google fails
      if (!isConnected) {
        try {
          final result = await InternetAddress.lookup('1.1.1.1');
          isConnected = result.isNotEmpty && result[0].rawAddress.isNotEmpty;
          print('📡 Cloudflare DNS check: $isConnected');
        } catch (e) {
          print('❌ Cloudflare DNS failed: $e');
        }
      }

      // Method 3: Try any public IP if DNS fails
      if (!isConnected) {
        try {
          final result = await InternetAddress.lookup('208.67.222.222');
          isConnected = result.isNotEmpty && result[0].rawAddress.isNotEmpty;
          print('📡 OpenDNS check: $isConnected');
        } catch (e) {
          print('❌ OpenDNS failed: $e');
        }
      }

      print('📡 Final Internet status: $isConnected');
      print('📡 Previous status: ${_isConnected.value}');
      print('📡 Status changed: ${isConnected != _isConnected.value}');

      if (isConnected != _isConnected.value) {
        print('🔄 Connectivity changed: ${_isConnected.value} -> $isConnected');
        _isConnected.value = isConnected;
        _connectionType.value = isConnected ? 'any_internet' : 'none';
        print('🔄 Updated connection type: ${_connectionType.value}');

        // Show notification when connectivity changes
        if (isConnected) {
          print('✅ Internet connected - switching to MQTT data');
          Get.snackbar(
            'Internet Connected',
            'Switching to MQTT server data',
            snackPosition: SnackPosition.TOP,
            backgroundColor: Get.theme.colorScheme.primary,
            colorText: Colors.white,
            duration: const Duration(seconds: 2),
          );
        } else {
          print('❌ Internet disconnected - switching to Bluetooth data');
          Get.snackbar(
            'No Internet',
            'Switching to Bluetooth data',
            snackPosition: SnackPosition.TOP,
            backgroundColor: Get.theme.colorScheme.error,
            colorText: Colors.white,
            duration: const Duration(seconds: 2),
          );
        }
      }
    } on SocketException catch (e) {
      print('🚫 Socket exception: $e');
      if (_isConnected.value) {
        _isConnected.value = false;
        _connectionType.value = 'none';
        print('❌ Internet disconnected due to socket exception');
        Get.snackbar(
          'No Internet',
          'Switching to Bluetooth data',
          snackPosition: SnackPosition.TOP,
          backgroundColor: Get.theme.colorScheme.error,
          colorText: Colors.white,
          duration: const Duration(seconds: 2),
        );
      }
    }
  }

  // Manual connectivity check
  Future<bool> checkConnectivityNow() async {
    try {
      final result = await InternetAddress.lookup('google.com');
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } on SocketException catch (_) {
      return false;
    }
  }
}
