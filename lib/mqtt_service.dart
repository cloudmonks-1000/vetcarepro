import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'connectivity_service.dart';

class MqttService extends GetxController {
  static MqttService get to => Get.find();

  MqttServerClient? _client;
  final RxBool _isConnected = false.obs;
  final RxMap<String, dynamic> latestDataStream = <String, dynamic>{}.obs;
  final RxList<Map<String, dynamic>> _messageHistory =
      <Map<String, dynamic>>[].obs;

  static const String broker = 'broker.emqx.io';
  static const int port = 1883;
  static const String clientId = 'Flutter_Client_01';
  static const String pubTopic = 'health/esp32/data';
  static const String subTopic = 'health/esp32/cmd';

  // ---------------------------------------------------------------------------
  // DUMMY DATA (sensor ki jagah)
  // ---------------------------------------------------------------------------
  // Flow:
  //   dummy generator --publish--> broker (health/esp32/data)
  //   app --subscribe--> broker (health/esp32/data) --> UI update
  // Isliye agar koi aur client (MQTT Explorer, mobile app, etc.) isi topic par
  // publish karega toh app mein bhi wahi data dikhega.
  static const bool enableDummyData = true; // false karke band kar sakte ho
  static const Duration dummyInterval = Duration(seconds: 3);
  // Bahar se message aane par itni der dummy publish rukega, taaki bahar wala
  // data screen par dikhta rahe (turant overwrite na ho).
  static const Duration externalPauseDuration = Duration(seconds: 15);

  Timer? _dummyTimer;
  final Random _rng = Random();
  String? _lastDummyPayload; // apna publish pehchanne ke liye
  DateTime _pauseDummyUntil = DateTime.fromMillisecondsSinceEpoch(0);

  double _dTempF = 101.5;
  int _dBpm = 90;
  int _dSpo2 = 98;
  int _dSteps = 0;
  int _dBatt = 100;

  bool get isConnected => _isConnected.value;
  Map<String, dynamic> get latestData => latestDataStream;
  List<Map<String, dynamic>> get messageHistory => _messageHistory;

  @override
  void onInit() {
    super.onInit();
    connectToBroker();
  }

  @override
  void onClose() {
    _stopDummyData();
    disconnect();
    super.onClose();
  }

  Future<void> connectToBroker() async {
    try {
      print('🚀 Starting MQTT connection to $broker:$port');
      _client = MqttServerClient(broker, clientId);
      _client!.port = port;
      _client!.logging(on: true);
      _client!.keepAlivePeriod = 20;
      _client!.connectTimeoutPeriod = 5000;
      _client!.onDisconnected = _onDisconnected;
      _client!.onConnected = _onConnected;
      _client!.onSubscribed = _onSubscribed;

      final connMessage = MqttConnectMessage()
          .withClientIdentifier(clientId)
          .withWillTopic('willtopic')
          .withWillMessage('Will message')
          .startClean()
          .withWillQos(MqttQos.atLeastOnce);

      _client!.connectionMessage = connMessage;

      try {
        print('🔌 Attempting MQTT connection...');
        await _client!.connect();
        print('✅ MQTT connection attempt completed');
      } catch (e) {
        print('❌ MQTT connection error: $e');
        _isConnected.value = false;
        return;
      }

      if (_client!.connectionStatus?.state == MqttConnectionState.connected) {
        print('🎉 MQTT Connected successfully!');
        _isConnected.value = true;
        _subscribeToTopic();
        _listenToMessages();
        _startDummyData(); // ✅ dummy sensor start
        Get.snackbar(
          'MQTT Connected',
          'Connected to broker successfully',
          snackPosition: SnackPosition.TOP,
          backgroundColor: Get.theme.colorScheme.primary,
          colorText: Colors.white,
          duration: const Duration(seconds: 2),
        );
      } else {
        print(
            '❌ MQTT connection failed. Status: ${_client!.connectionStatus?.state}');
        _isConnected.value = false;
      }
    } catch (e) {
      print('💥 MQTT setup error: $e');
      _isConnected.value = false;
    }
  }

  void _onConnected() {
    print('🎉 MQTT Connected to broker');
    _isConnected.value = true;
  }

  void _onDisconnected() {
    print('💔 MQTT Disconnected from broker');
    _isConnected.value = false;
    _stopDummyData();

    Timer(const Duration(seconds: 5), () {
      if (!_isConnected.value) {
        try {
          final connectivityService = Get.find<ConnectivityService>();
          if (connectivityService.isEnabled &&
              connectivityService.isConnected) {
            print('🔄 Attempting MQTT reconnection...');
            connectToBroker();
          } else {
            print(
                '❌ Skipping MQTT reconnection - internet disabled or not connected');
          }
        } catch (e) {
          print('❌ Error checking connectivity for MQTT reconnection: $e');
        }
      }
    });
  }

  void _onSubscribed(String topic) {
    print('📡 MQTT Subscribed to topic: $topic');
  }

  void _subscribeToTopic() {
    if (_client != null && _isConnected.value) {
      _client!.subscribe(pubTopic, MqttQos.atLeastOnce);
    }
  }

  // ---------------------------------------------------------------------------
  // Dummy data generator
  // ---------------------------------------------------------------------------
  void _startDummyData() {
    if (!enableDummyData) return;
    _dummyTimer?.cancel();
    print('🧪 Dummy data publisher started (every ${dummyInterval.inSeconds}s)');
    _publishDummyOnce(); // pehla data turant
    _dummyTimer = Timer.periodic(dummyInterval, (_) => _publishDummyOnce());
  }

  void _stopDummyData() {
    _dummyTimer?.cancel();
    _dummyTimer = null;
  }

  void _publishDummyOnce() {
    if (_client == null || !_isConnected.value) return;

    // Bahar se data aaya hai toh kuch der dummy publish mat karo
    if (DateTime.now().isBefore(_pauseDummyUntil)) {
      print('⏸️ Dummy paused (external data active)');
      return;
    }

    // Random-walk: values smoothly change hoti hain
    _dTempF = (_dTempF + (_rng.nextDouble() - 0.5) * 0.4).clamp(99.5, 103.5);
    _dBpm = (_dBpm + _rng.nextInt(7) - 3).clamp(70, 130);
    _dSpo2 = (_dSpo2 + _rng.nextInt(3) - 1).clamp(94, 100);
    _dSteps += _rng.nextInt(16);
    _dBatt = _dBatt <= 5 ? 100 : (_rng.nextInt(4) == 0 ? _dBatt - 1 : _dBatt);

    final payload = jsonEncode({
      'TempF': double.parse(_dTempF.toStringAsFixed(1)),
      'BPM': _dBpm,
      'SpO2': _dSpo2,
      'Steps': _dSteps,
      'Batt': _dBatt,
      'Pitch': _rng.nextInt(61) - 30,
      'Roll': _rng.nextInt(61) - 30,
    });

    _lastDummyPayload = payload;
    final builder = MqttClientPayloadBuilder()..addString(payload);
    _client!.publishMessage(pubTopic, MqttQos.atLeastOnce, builder.payload!);
    print('🧪 Dummy published to $pubTopic: $payload');
  }

  void _listenToMessages() {
    print('👂 Setting up MQTT message listener...');
    _client!.updates?.listen((List<MqttReceivedMessage<MqttMessage?>>? c) {
      final recMess = c![0].payload as MqttPublishMessage;
      final pt =
          MqttPublishPayload.bytesToStringAsString(recMess.payload.message);

      // Ye message humara apna dummy hai ya kisi aur ne publish kiya?
      final bool isExternal = pt != _lastDummyPayload;
      if (isExternal) {
        _pauseDummyUntil = DateTime.now().add(externalPauseDuration);
        print('📥 External publish detected - dummy paused for '
            '${externalPauseDuration.inSeconds}s');
      }

      final timestamp = DateTime.now();
      final formattedTime =
          '${timestamp.day}/${timestamp.month}/${timestamp.year} ${timestamp.hour}:${timestamp.minute.toString().padLeft(2, '0')}:${timestamp.second.toString().padLeft(2, '0')}';

      print('📨 MQTT Data Received at $formattedTime');

      try {
        final data = jsonDecode(pt);

        final dynamic tempF = data['TempF'];
        final dynamic tempC = data['temperature'];
        final dynamic hr = data['BPM'] ?? data['heartrate'];
        final dynamic spo2 = data['SpO2'] ?? data['spo2'];
        final dynamic steps = data['Steps'];
        final dynamic batt = data['Batt']; // ✅ battery value
        final dynamic pitch = data['Pitch'];
        final dynamic roll = data['Roll'];

        print('⏰ Time: $formattedTime');
        if (tempF != null)
          print('🌡️ TempF: $tempF °F');
        else if (tempC != null) print('🌡️ TempC: $tempC °C');
        if (hr != null) print('❤️ BPM: $hr');
        if (spo2 != null) print('🩸 SpO2: $spo2 %');
        if (steps != null) print('🚶 Steps: $steps');
        if (batt != null)
          print('🔋 Batt: $batt %'); // ✅ now shown as percentage
        if (pitch != null || roll != null) {
          print('🧭 Pitch/Roll: $pitch / $roll');
        }

        // Merge: agar bahar se sirf ek field (jaise {"BPM":120}) aaye toh
        // baaki values gayab na ho, sirf wahi field update ho.
        if (data is Map<String, dynamic>) {
          latestDataStream.addAll(data);
        } else {
          latestDataStream.value = data;
        }

        _messageHistory.insert(0, {
          'data': data,
          'timestamp': formattedTime,
          'raw_timestamp': timestamp.millisecondsSinceEpoch,
        });

        if (_messageHistory.length > 100) {
          _messageHistory.removeRange(100, _messageHistory.length);
        }

        print('🔄 Updated latest data and message history');
        update();
      } catch (e) {
        print('❌ Error parsing MQTT message: $e');
        print('❌ Raw message: $pt');
      }
    });
  }

  Future<void> publishMessage(String topic, String message) async {
    if (_client != null && _isConnected.value) {
      final builder = MqttClientPayloadBuilder();
      builder.addString(message);
      _client!.publishMessage(topic, MqttQos.atLeastOnce, builder.payload!);
    }
  }

  void disconnect() {
    _stopDummyData();
    if (_client != null) {
      _client!.disconnect();
      _client = null;
      _isConnected.value = false;
    }
  }

  // ✅ Battery integration added here too
  Map<String, dynamic> getLatestSensorData() {
    if (latestDataStream.isEmpty) {
      print('❌ MQTT: No data available in stream');
      return {};
    }

    print('🔍 MQTT: Raw data from stream: $latestDataStream');

    final mapped = <String, dynamic>{};

    try {
      if (latestDataStream.containsKey('TempF')) {
        final tf = latestDataStream['TempF'];
        mapped['tempf'] = tf.toString();
      } else if (latestDataStream.containsKey('temperature')) {
        final tc = latestDataStream['temperature'];
        if (tc is num) {
          final f = (tc * 9 / 5) + 32;
          mapped['tempf'] = f.toStringAsFixed(1);
        } else {
          mapped['tempf'] = tc.toString();
        }
      }

      if (latestDataStream.containsKey('BPM')) {
        mapped['bpm'] = latestDataStream['BPM'].toString();
      } else if (latestDataStream.containsKey('heartrate')) {
        mapped['bpm'] = latestDataStream['heartrate'].toString();
      }

      if (latestDataStream.containsKey('SpO2')) {
        mapped['spo2'] = latestDataStream['SpO2'].toString();
      } else if (latestDataStream.containsKey('spo2')) {
        mapped['spo2'] = latestDataStream['spo2'].toString();
      }

      if (latestDataStream.containsKey('Steps')) {
        mapped['steps'] = latestDataStream['Steps'].toString();
      }

      // ✅ Battery mapping added
      if (latestDataStream.containsKey('Batt')) {
        mapped['battery'] = latestDataStream['Batt'].toString();
      }

      print('✅ MQTT: Converted data: $mapped');
      return mapped;
    } catch (e) {
      print('❌ MQTT: Error converting data: $e');
      return {};
    }
  }

  String getConnectionStatus() {
    if (_isConnected.value) {
      return 'Connected to MQTT Broker';
    } else {
      return 'Disconnected from MQTT Broker';
    }
  }
}