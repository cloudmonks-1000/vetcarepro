import 'dart:convert';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:io' show Platform;

class BleMessage {
  final String data;
  final DateTime timestamp;

  BleMessage({required this.data, required this.timestamp});

  Map<String, dynamic> toJson() => {
        'data': data,
        'timestamp': timestamp.toIso8601String(),
      };

  factory BleMessage.fromJson(Map<String, dynamic> json) => BleMessage(
        data: json['data'],
        timestamp: DateTime.parse(json['timestamp']),
      );
}

class BleController extends GetxController {
  // Nordic UART Service (NUS)
  static final Guid nusService = Guid("6E400001-B5A3-F393-E0A9-E50E24DCCA9E");
  static final Guid nusTxChar = Guid("6E400002-B5A3-F393-E0A9-E50E24DCCA9E");
  static final Guid nusRxChar = Guid("6E400003-B5A3-F393-E0A9-E50E24DCCA9E");

  bool _isScanning = false;
  final RxMap<String, BluetoothConnectionState> _deviceStates =
      <String, BluetoothConnectionState>{}.obs;
  final RxMap<String, String> _lastDataByDevice = <String, String>{}.obs;
  final RxMap<String, List<BleMessage>> _messagesByDevice =
      <String, List<BleMessage>>{}.obs;
  final RxMap<String, String> _aliasesByDeviceId = <String, String>{}.obs;
  final Map<String, String> _partialBufferByDevice = <String, String>{};
  BluetoothDevice? _currentDevice;
  BluetoothCharacteristic? _currentTxChar;

  Future<bool> _ensurePermissions() async {
    final Map<Permission, PermissionStatus> statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();

    final bool scanGranted =
        statuses[Permission.bluetoothScan]?.isGranted ?? false;
    final bool connectGranted =
        statuses[Permission.bluetoothConnect]?.isGranted ?? false;
    final bool locationGranted =
        statuses[Permission.locationWhenInUse]?.isGranted ?? false;

    return (scanGranted && connectGranted) ||
        (scanGranted && connectGranted && locationGranted);
  }

  Future<bool> _ensureAdaptersOn() async {
    final isOn = await FlutterBluePlus.isOn;
    if (!isOn) {
      try {
        await FlutterBluePlus.turnOn();
      } catch (_) {}
    }

    try {
      final service = await Permission.location.serviceStatus;
      if (service.isDisabled) {
        await openAppSettings();
        return false;
      }
    } catch (_) {}

    return await FlutterBluePlus.isOn;
  }

  Future<void> scanDevices() async {
    if (_isScanning) return;

    final hasPerm = await _ensurePermissions();
    if (!hasPerm) {
      Get.snackbar('Permission', 'Bluetooth permissions are required');
      return;
    }

    final adaptersOk = await _ensureAdaptersOn();
    if (!adaptersOk) {
      Get.snackbar('Bluetooth', 'Please turn on Bluetooth and Location');
      return;
    }

    _isScanning = true;
    try {
      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 15),
      );
    } finally {
      _isScanning = false;
    }
  }

  Future<void> stopScan() async {
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}
  }

  BluetoothConnectionState connectionStateFor(BluetoothDevice device) {
    return _deviceStates[device.remoteId.str] ??
        BluetoothConnectionState.disconnected;
  }

  bool isConnected(BluetoothDevice device) {
    return connectionStateFor(device) == BluetoothConnectionState.connected;
  }

  String lastDataFor(BluetoothDevice device) {
    return _lastDataByDevice[device.remoteId.str] ?? '';
  }

  List<BleMessage> messagesFor(String deviceId) {
    return _messagesByDevice[deviceId] ?? const [];
  }

  /// Get parsed sensor data as Map for a device
  /// Returns null if no data or parsing fails
  Map<String, dynamic>? getParsedData(String deviceId) {
    final messages = messagesFor(deviceId);
    if (messages.isEmpty) {
      print('⚠️ getParsedData: No messages for device $deviceId');
      return null;
    }

    try {
      final lastMessage = messages.last;
      print(
          '🔍 getParsedData: Last message data length: ${lastMessage.data.length}');
      print(
          '🔍 getParsedData: Last message data preview: ${lastMessage.data.substring(0, lastMessage.data.length > 200 ? 200 : lastMessage.data.length)}');

      // Try to parse as JSON
      final parsed = json.decode(lastMessage.data) as Map<String, dynamic>;
      print('✅ getParsedData: Successfully parsed JSON: $parsed');
      return parsed;
    } catch (e) {
      print('⚠️ getParsedData: Failed to parse data for $deviceId: $e');
      print('⚠️ getParsedData: Raw data: ${messages.last.data}');
      return null;
    }
  }

  List<String> get loggedDeviceIds =>
      _messagesByDevice.keys.toList(growable: false);
  Map<String, String> get lastDataByDeviceSnapshot =>
      Map<String, String>.from(_lastDataByDevice);

  String aliasFor(String deviceId) => _aliasesByDeviceId[deviceId] ?? '';

  void setAlias(String deviceId, String alias) {
    if (alias.trim().isEmpty) {
      _aliasesByDeviceId.remove(deviceId);
    } else {
      _aliasesByDeviceId[deviceId] = alias.trim();
    }
    update();
  }

  void clearAlias(String deviceId) {
    _aliasesByDeviceId.remove(deviceId);
    update();
  }

  String displayNameFor(BluetoothDevice device) {
    final String id = device.remoteId.str;
    final String alias = aliasFor(id);
    if (alias.isNotEmpty) return alias;
    final String name = device.platformName.isNotEmpty
        ? device.platformName
        : (device.advName.isNotEmpty ? device.advName : '');
    return name.isNotEmpty ? name : id;
  }

  Future<void> _disconnectCurrentIfNeeded() async {
    final dev = _currentDevice;
    if (dev == null) return;
    try {
      await dev.disconnect();
    } catch (_) {}
    _deviceStates[dev.remoteId.str] = BluetoothConnectionState.disconnected;
    update();
  }

  // 🔧 UPDATED FUNCTION BELOW (Fix for reconnect not showing in pairing)
  Future<bool> connectToDevice(BluetoothDevice device) async {
    await stopScan();

    final current = connectionStateFor(device);
    if (current == BluetoothConnectionState.connected ||
        current == BluetoothConnectionState.connecting) {
      return current == BluetoothConnectionState.connected;
    }

    if (_currentDevice != null &&
        _currentDevice!.remoteId.str != device.remoteId.str) {
      await _disconnectCurrentIfNeeded();
    }

    _currentDevice = device;
    _currentTxChar = null;

    device.connectionState.listen((BluetoothConnectionState state) {
      _deviceStates[device.remoteId.str] = state;
      update();
    });

    device.onServicesReset.listen((_) async {
      if (_currentDevice?.remoteId.str == device.remoteId.str) {
        await _discoverAndSubscribe(device);
      }
    });

    _deviceStates[device.remoteId.str] = BluetoothConnectionState.connecting;
    update();

    try {
      print('🔌 Connecting to device: ${device.remoteId.str}');
      await Future.delayed(const Duration(milliseconds: 500));

      await _connectWithRetry(device);

      // Wait for connection with timeout
      try {
        await device.connectionState
            .where((s) => s == BluetoothConnectionState.connected)
            .timeout(const Duration(seconds: 30))
            .first;
        print('✅ Device connected');
      } catch (e) {
        print('❌ Connection timeout: $e');
        throw Exception('Connection timeout');
      }

      if (Platform.isAndroid) {
        try {
          await device.requestMtu(512);
          print('✅ MTU requested');
        } catch (e) {
          print('⚠️ MTU request failed: $e');
        }
      }

      _deviceStates[device.remoteId.str] = BluetoothConnectionState.connected;
      update();

      Get.snackbar(
        'Connected',
        'Connected to ${device.platformName.isNotEmpty ? device.platformName : device.remoteId.str}',
        snackPosition: SnackPosition.BOTTOM,
      );

      _messagesByDevice.putIfAbsent(device.remoteId.str, () => <BleMessage>[]);

      print('🔍 Starting service discovery and subscription...');
      await _discoverAndSubscribe(device);
      print('✅ Connection and subscription complete');
      return true;
    } catch (e) {
      _deviceStates[device.remoteId.str] =
          BluetoothConnectionState.disconnected;
      update();
      Get.snackbar('Connection failed', e.toString(),
          snackPosition: SnackPosition.BOTTOM);
      return false;
    }
  }

  Future<void> _connectWithRetry(BluetoothDevice device) async {
    try {
      await device.connect(
          timeout: const Duration(seconds: 20), autoConnect: false);
      return;
    } catch (e) {
      if (Platform.isAndroid) {
        try {
          final bsSub = device.bondState.listen((_) {});
          device.cancelWhenDisconnected(bsSub, next: true);
          await device.createBond();
        } catch (_) {}
      }
      await device.connect(
          timeout: const Duration(seconds: 25), autoConnect: true, mtu: null);
    }
  }

  Future<void> disconnectDevice(BluetoothDevice device) async {
    try {
      await device.disconnect();
      await Future.delayed(const Duration(milliseconds: 300));
    } catch (_) {}
    final deviceId = device.remoteId.str;
    _deviceStates[deviceId] = BluetoothConnectionState.disconnected;
    _lastDataByDevice.remove(deviceId);
    _messagesByDevice.remove(deviceId);
    _partialBufferByDevice.remove(deviceId); // Clear buffer on disconnect
    if (_currentDevice?.remoteId.str == deviceId) {
      _currentDevice = null;
      _currentTxChar = null;
    }
    update();
    Get.snackbar(
      'Disconnected',
      'Disconnected from ${device.platformName.isNotEmpty ? device.platformName : deviceId}',
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  Future<void> _discoverAndSubscribe(BluetoothDevice device) async {
    try {
      print('🔍 Discovering services for device: ${device.remoteId.str}');
      final List<BluetoothService> services = await device.discoverServices();
      print('✅ Found ${services.length} services');

      BluetoothCharacteristic? rx;
      BluetoothCharacteristic? tx;

      // Log all services and characteristics for debugging
      for (final s in services) {
        print('📡 Service: ${s.uuid}');
        for (final c in s.characteristics) {
          print('  └─ Characteristic: ${c.uuid}');
          print(
              '     Properties: read=${c.properties.read}, write=${c.properties.write}, notify=${c.properties.notify}, indicate=${c.properties.indicate}');
        }

        if (s.uuid == nusService) {
          for (final c in s.characteristics) {
            if (c.uuid == nusRxChar) {
              rx = c;
              print('✅ Found NUS RX characteristic');
            }
            if (c.uuid == nusTxChar) {
              tx = c;
              print('✅ Found NUS TX characteristic');
            }
          }
        }
      }

      bool subscribed = false;

      // Try NUS RX characteristic first
      if (rx != null) {
        try {
          print('📥 Subscribing to NUS RX characteristic...');
          final sub = rx.onValueReceived.listen((value) {
            print('📨 Data received via NUS RX: ${value.length} bytes');
            print(
                '📨 First 50 bytes (hex): ${value.take(50).map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ')}');
            final decoded = _decodeValue(value);
            print('📨 Decoded to: ${decoded.length} chars');
            if (decoded.isNotEmpty) {
              _handleIncomingFragment(device.remoteId.str, decoded);
            } else {
              print('⚠️ Decoded string is empty, skipping fragment handler');
            }
          });
          device.cancelWhenDisconnected(sub);
          await rx.setNotifyValue(true);
          print('✅ Successfully subscribed to NUS RX');
          subscribed = true;

          // Try initial read
          try {
            final v = await rx.read();
            if (v.isNotEmpty) {
              print('📖 Initial read successful: ${v.length} bytes');
              final decoded = _decodeValue(v);
              if (decoded.isNotEmpty) {
                _handleIncomingFragment(device.remoteId.str, decoded);
              }
            }
          } catch (e) {
            print('⚠️ Initial read failed: $e');
          }
        } catch (e) {
          print('❌ Failed to subscribe to NUS RX: $e');
          Get.snackbar(
              'Subscription Error', 'Failed to subscribe to NUS RX: $e',
              snackPosition: SnackPosition.BOTTOM);
        }
      }

      if (tx != null) {
        _currentTxChar = tx;
        print('✅ TX characteristic set');
      }

      // Fallback: subscribe to ALL notify/indicate characteristics
      if (!subscribed) {
        print(
            '🔍 NUS not found, searching for notify/indicate characteristics...');
        int subscribedCount = 0;

        for (final s in services) {
          for (final c in s.characteristics) {
            final canNotify = c.properties.notify || c.properties.indicate;
            if (canNotify) {
              try {
                print('📥 Subscribing to characteristic: ${c.uuid}');
                final sub = c.onValueReceived.listen((value) {
                  print(
                      '📨 Data received via ${c.uuid}: ${value.length} bytes');
                  final decoded = _decodeValue(value);
                  if (decoded.isNotEmpty) {
                    _handleIncomingFragment(device.remoteId.str, decoded);
                  }
                });
                device.cancelWhenDisconnected(sub);
                await c.setNotifyValue(true);
                print('✅ Successfully subscribed to ${c.uuid}');
                subscribedCount++;

                // Try initial read
                try {
                  final v = await c.read();
                  if (v.isNotEmpty) {
                    print(
                        '📖 Initial read successful from ${c.uuid}: ${v.length} bytes');
                    final decoded = _decodeValue(v);
                    if (decoded.isNotEmpty) {
                      _handleIncomingFragment(device.remoteId.str, decoded);
                    }
                  }
                } catch (e) {
                  print('⚠️ Initial read failed for ${c.uuid}: $e');
                }
              } catch (e) {
                print('❌ Failed to subscribe to ${c.uuid}: $e');
              }
            }
          }
        }

        if (subscribedCount > 0) {
          print('✅ Subscribed to $subscribedCount characteristic(s)');
          Get.snackbar('Subscribed',
              'Subscribed to $subscribedCount data characteristic(s)',
              snackPosition: SnackPosition.BOTTOM);
        } else {
          print('❌ No notify/indicate characteristics found!');
          Get.snackbar('Warning',
              'No data characteristics found. Device may not be sending data.',
              snackPosition: SnackPosition.BOTTOM);
        }
      }
    } catch (e) {
      print('❌ Error in _discoverAndSubscribe: $e');
      Get.snackbar('Discovery Error', 'Failed to discover services: $e',
          snackPosition: SnackPosition.BOTTOM);
    }
    update();
  }

  Future<void> sendTextToCurrent(String text) async {
    final dev = _currentDevice;
    final tx = _currentTxChar;
    if (dev == null || tx == null) {
      Get.snackbar('Not connected', 'No active device or TX characteristic');
      return;
    }
    try {
      await tx.write(utf8.encode(text), withoutResponse: false, timeout: 15);
      Get.snackbar('Sent', text, snackPosition: SnackPosition.BOTTOM);
    } catch (e) {
      Get.snackbar('Send failed', e.toString(),
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  String _decodeValue(List<int> value) {
    if (value.isEmpty) return '';

    // Try to decode as UTF-8
    try {
      final s = utf8.decode(value, allowMalformed: true);
      print(
          '📝 Decoded ${value.length} bytes to ${s.length} chars: ${s.substring(0, s.length > 100 ? 100 : s.length)}...');
      return s;
    } catch (e) {
      // If UTF-8 decode fails, try to decode with replacement characters
      print('⚠️ UTF-8 decode failed: $e, trying with allowMalformed...');
      try {
        final s = utf8.decode(value, allowMalformed: true);
        return s;
      } catch (_) {
        // Last resort: convert bytes to string representation
        print(
            '⚠️ All UTF-8 decode attempts failed, converting bytes to string');
        return String.fromCharCodes(value.where((b) => b >= 32 && b <= 126));
      }
    }
  }

  void _handleIncomingFragment(String deviceId, String fragment) {
    if (fragment.isEmpty) {
      print('⚠️ Empty fragment received for $deviceId');
      return;
    }

    print('📦 Processing fragment for $deviceId: ${fragment.length} chars');
    print(
        '📦 First 200 chars: ${fragment.substring(0, fragment.length > 200 ? 200 : fragment.length)}');

    // Remove null bytes and other control characters, but keep newlines and tabs
    final clean = fragment
        .replaceAll(RegExp(r'\x00+'), '') // Remove null bytes
        .replaceAll(RegExp(r'[\x01-\x08\x0B-\x0C\x0E-\x1F]'),
            ''); // Remove other control chars except \n, \r, \t

    if (clean.isEmpty) {
      print('⚠️ Fragment became empty after cleaning');
      return;
    }

    print('📦 Cleaned fragment: ${clean.length} chars');

    // Get previous buffer for this device
    final prev = _partialBufferByDevice[deviceId] ?? '';
    final combined = prev + clean;

    // Update buffer
    _partialBufferByDevice[deviceId] = combined;

    // Look for complete JSON blocks
    final start = combined.indexOf('{');
    if (start == -1) {
      // No JSON start found, keep buffer for next fragment
      print(
          '⚠️ No JSON start found in combined buffer (${combined.length} chars), buffering...');
      print(
          '📦 Buffer preview: ${combined.substring(0, combined.length > 200 ? 200 : combined.length)}');
      return;
    }

    print('✅ Found JSON start at position $start');

    // Find matching closing brace
    int braceCount = 0;
    int end = -1;
    bool inString = false;
    bool escapeNext = false;

    for (int i = start; i < combined.length; i++) {
      if (escapeNext) {
        escapeNext = false;
        continue;
      }

      if (combined[i] == '\\') {
        escapeNext = true;
        continue;
      }

      if (combined[i] == '"') {
        inString = !inString;
        continue;
      }

      if (!inString) {
        if (combined[i] == '{') braceCount++;
        if (combined[i] == '}') {
          braceCount--;
          if (braceCount == 0) {
            end = i;
            break;
          }
        }
      }
    }

    if (end != -1 && end > start) {
      final jsonStr = combined.substring(start, end + 1);
      print(
          '📋 Extracted JSON string (${jsonStr.length} chars): ${jsonStr.substring(0, jsonStr.length > 200 ? 200 : jsonStr.length)}...');
      if (_tryParseJsonAndEmit(deviceId, jsonStr)) {
        // Keep leftover data after the JSON
        final leftover = combined.substring(end + 1).trim();
        _partialBufferByDevice[deviceId] = leftover;
        print(
            '✅ JSON parsed successfully, leftover buffer: ${leftover.length} chars');
      } else {
        print('❌ JSON parse failed, keeping in buffer');
      }
    } else {
      print('⚠️ No valid JSON end found, buffering for next fragment');
    }
  }

  bool _tryParseJsonAndEmit(String deviceId, String s) {
    try {
      final parsed = json.decode(s);
      if (parsed is Map<String, dynamic>) {
        final pretty = json.encode(parsed);
        print('✅ BLE JSON parsed for $deviceId: $pretty');
        _emitDecodedString(deviceId, pretty);
        return true;
      }
    } catch (e) {
      print('⚠️ JSON parse failed: $e');
    }
    return false;
  }

  void _emitDecodedString(String deviceId, String decoded) {
    print('💾 Emitting decoded string for $deviceId: ${decoded.length} chars');
    _lastDataByDevice[deviceId] = decoded;
    _messagesByDevice.putIfAbsent(deviceId, () => <BleMessage>[]);
    _messagesByDevice[deviceId]!
        .add(BleMessage(data: decoded, timestamp: DateTime.now()));
    print(
        '💾 Total messages for $deviceId: ${_messagesByDevice[deviceId]!.length}');
    print('🔄 Calling update() to refresh UI...');
    update();
    print('✅ Update() called');
  }

  Stream<List<ScanResult>> get scanResults => FlutterBluePlus.scanResults;
}
