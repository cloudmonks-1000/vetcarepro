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
  // Nordic UART Service (NUS) UUIDs commonly used by ESP32 UART examples
  static final Guid nusService = Guid("6E400001-B5A3-F393-E0A9-E50E24DCCA9E");
  static final Guid nusTxChar =
      Guid("6E400002-B5A3-F393-E0A9-E50E24DCCA9E"); // write to peripheral
  static final Guid nusRxChar =
      Guid("6E400003-B5A3-F393-E0A9-E50E24DCCA9E"); // notify from peripheral

  bool _isScanning = false;
  final RxMap<String, BluetoothConnectionState> _deviceStates =
      <String, BluetoothConnectionState>{}.obs;
  final RxMap<String, String> _lastDataByDevice = <String, String>{}.obs;
  final RxMap<String, List<BleMessage>> _messagesByDevice =
      <String, List<BleMessage>>{}.obs;
  final RxMap<String, String> _aliasesByDeviceId = <String, String>{}.obs;
  BluetoothDevice? _currentDevice;
  BluetoothCharacteristic? _currentTxChar; // for sending to current device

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

  // Expose all device ids that have messages
  List<String> get loggedDeviceIds {
    return _messagesByDevice.keys.toList(growable: false);
  }

  // Expose a combined view of last data for quick listing
  Map<String, String> get lastDataByDeviceSnapshot {
    return Map<String, String>.from(_lastDataByDevice);
  }

  // Aliases: set/get/clear
  String aliasFor(String deviceId) {
    return _aliasesByDeviceId[deviceId] ?? '';
  }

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
    if (name.isNotEmpty) return name;
    return id;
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

    // re-discover if services reset (bonding, firmware update, etc.)
    device.onServicesReset.listen((_) async {
      if (_currentDevice?.remoteId.str == device.remoteId.str) {
        await _discoverAndSubscribe(device);
      }
    });

    _deviceStates[device.remoteId.str] = BluetoothConnectionState.connecting;
    update();

    try {
      await _connectWithRetry(device);
      await device.connectionState
          .where((s) => s == BluetoothConnectionState.connected)
          .first;

      if (Platform.isAndroid) {
        try {
          await device.requestMtu(512);
        } catch (_) {}
      }

      _deviceStates[device.remoteId.str] = BluetoothConnectionState.connected;
      update();
      Get.snackbar('Connected',
          'Connected to ${device.platformName.isNotEmpty ? device.platformName : device.remoteId.str}');

      // init log list
      _messagesByDevice.putIfAbsent(device.remoteId.str, () => <BleMessage>[]);

      await _discoverAndSubscribe(device);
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
    } catch (_) {}
    _deviceStates[device.remoteId.str] = BluetoothConnectionState.disconnected;
    _lastDataByDevice.remove(device.remoteId.str);
    _messagesByDevice.remove(device.remoteId.str);
    if (_currentDevice?.remoteId.str == device.remoteId.str) {
      _currentDevice = null;
      _currentTxChar = null;
    }
    update();
    Get.snackbar('Disconnected',
        'Disconnected from ${device.platformName.isNotEmpty ? device.platformName : device.remoteId.str}',
        snackPosition: SnackPosition.BOTTOM);
  }

  Future<void> _discoverAndSubscribe(BluetoothDevice device) async {
    final List<BluetoothService> services = await device.discoverServices();

    // Prefer NUS characteristics if present
    BluetoothCharacteristic? rx;
    BluetoothCharacteristic? tx;
    for (final s in services) {
      if (s.uuid == nusService) {
        for (final c in s.characteristics) {
          if (c.uuid == nusRxChar) rx = c;
          if (c.uuid == nusTxChar) tx = c;
        }
        break;
      }
    }

    if (rx != null) {
      try {
        final sub = rx.onValueReceived.listen((value) {
          final decoded = _decodeValue(value);
          _lastDataByDevice[device.remoteId.str] = decoded;
          _messagesByDevice.putIfAbsent(
              device.remoteId.str, () => <BleMessage>[]);
          _messagesByDevice[device.remoteId.str]!
              .add(BleMessage(data: decoded, timestamp: DateTime.now()));
          update();
        });
        device.cancelWhenDisconnected(sub);
        await rx.setNotifyValue(true);
        // initial read to trigger value if any
        try {
          final v = await rx.read();
          if (v.isNotEmpty) {
            final decoded = _decodeValue(v);
            _lastDataByDevice[device.remoteId.str] = decoded;
            _messagesByDevice[device.remoteId.str]!
                .add(BleMessage(data: decoded, timestamp: DateTime.now()));
          }
        } catch (_) {}
      } catch (_) {}
    }

    if (tx != null) {
      _currentTxChar = tx;
    }

    // Fallback: subscribe to any notify/indicate if NUS not found
    if (rx == null) {
      for (final s in services) {
        for (final c in s.characteristics) {
          final canNotify = c.properties.notify || c.properties.indicate;
          if (canNotify) {
            try {
              final sub = c.onValueReceived.listen((value) {
                final decoded = _decodeValue(value);
                _lastDataByDevice[device.remoteId.str] = decoded;
                _messagesByDevice.putIfAbsent(
                    device.remoteId.str, () => <BleMessage>[]);
                _messagesByDevice[device.remoteId.str]!
                    .add(BleMessage(data: decoded, timestamp: DateTime.now()));
                update();
              });
              device.cancelWhenDisconnected(sub);
              await c.setNotifyValue(true);
              try {
                final v = await c.read();
                if (v.isNotEmpty) {
                  final decoded = _decodeValue(v);
                  _lastDataByDevice[device.remoteId.str] = decoded;
                  _messagesByDevice[device.remoteId.str]!.add(
                      BleMessage(data: decoded, timestamp: DateTime.now()));
                }
              } catch (_) {}
              break;
            } catch (_) {}
          }
        }
      }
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
    try {
      final s = utf8.decode(value);
      if (s.isNotEmpty) return s;
    } catch (_) {}
    return value.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
  }

  Stream<List<ScanResult>> get scanResults => FlutterBluePlus.scanResults;
}
