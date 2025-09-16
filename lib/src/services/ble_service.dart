import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:get/get.dart';
import 'log_service.dart';
import 'package:permission_handler/permission_handler.dart';

class BleService {
  BleService({this.targetName = 'XIAO_BME680'});

  final String targetName;

  // UUIDs from device code
  static final Guid serviceUuid = Guid('0000180F-0000-1000-8000-00805F9B34FB');
  static final Guid tempUuid = Guid('00002A6E-0000-1000-8000-00805F9B34FB');
  static final Guid humidityUuid = Guid('00002A6F-0000-1000-8000-00805F9B34FB');
  static final Guid pressureUuid = Guid('00002A6D-0000-1000-8000-00805F9B34FB');
  // Custom ones are 16-bit in sketch; use 128-bit Vendor Specific base as BLE spec suggests we must know full UUID.
  // For simplicity, map 0x2BD3 and 0x2BD4 to Bluetooth base as well
  static final Guid gasUuid = Guid('00002BD3-0000-1000-8000-00805F9B34FB');
  static final Guid connectedUuid = Guid(
    '00002BD4-0000-1000-8000-00805F9B34FB',
  );

  final StreamController<bool> _connectionStreamController =
      StreamController.broadcast();
  Stream<bool> get connectionStream => _connectionStreamController.stream;

  final StreamController<double> _tempController = StreamController.broadcast();
  final StreamController<double> _humidityController =
      StreamController.broadcast();
  final StreamController<double> _pressureController =
      StreamController.broadcast();
  final StreamController<double> _gasController = StreamController.broadcast();

  Stream<double> get temperatureStream => _tempController.stream;
  Stream<double> get humidityStream => _humidityController.stream;
  Stream<double> get pressureStream => _pressureController.stream;
  Stream<double> get gasStream => _gasController.stream;

  BluetoothDevice? _device;
  Timer? _reconnectTimer;
  bool _isConnecting = false;

  Future<void> startAutoConnect({
    Duration interval = const Duration(seconds: 10),
  }) async {
    Get.put(
      LogService(),
      permanent: true,
    ).d('[BLE] startAutoConnect interval=${interval.inSeconds}s');
    _reconnectTimer?.cancel();
    await _tryConnectOnce();
    _reconnectTimer = Timer.periodic(interval, (_) async {
      if (_device == null || _device!.isDisconnected) {
        Get.find<LogService>().d('[BLE] periodic reconnect tick');
        await _tryConnectOnce();
      }
    });
  }

  Future<void> _tryConnectOnce() async {
    if (_isConnecting) return;
    _isConnecting = true;
    try {
      final log = Get.find<LogService>();
      log.d('[BLE] tryConnectOnce: starting');
      // Request permissions on Android 12+ at runtime via plugin helpers
      if (Platform.isAndroid) {
        log.d('[BLE] ensuring adapter ON');
        await FlutterBluePlus.turnOn();
        // Request runtime permissions depending on API level
        final scan = await Permission.bluetoothScan.request();
        final connect = await Permission.bluetoothConnect.request();
        // On older Android, location may be required for scan
        final location = await Permission.location.request();
        log.d(
          '[BLE] perm scan=${scan.isGranted} connect=${connect.isGranted} loc=${location.isGranted}',
        );
      }

      // Scan for target by name
      log.d('[BLE] startScan 5s');
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 5));
      log.d('[BLE] waiting for scanResults');
      await Future.delayed(const Duration(seconds: 5));
      final scanResults = await FlutterBluePlus.scanResults.first;
      log.d('[BLE] scanResults count=${scanResults.length}');
      await FlutterBluePlus.stopScan();

      BluetoothDevice? picked;
      for (final r in scanResults) {
        final name = r.advertisementData.advName;
        log.d('[BLE] seen device name="$name" id=${r.device.remoteId.str}');
        if (name == targetName) {
          picked = r.device;
          break;
        }
      }
      if (picked == null) {
        log.d('[BLE] target not found');
        return;
      }
      _device = picked;

      // If already connecting/connected, handle gracefully
      final currentState = await _device!.connectionState.first;
      log.d('[BLE] current state before connect=$currentState');
      if (currentState == BluetoothConnectionState.disconnected) {
        log.d(
          '[BLE] connecting to ${_device!.remoteId.str} (autoConnect=false)',
        );
        await _device!.connect(
          timeout: const Duration(seconds: 10),
          autoConnect: false,
        );
      } else if (currentState == BluetoothConnectionState.connecting) {
        log.d('[BLE] already connecting, waiting up to 10s');
        await _device!.connectionState
            .firstWhere((s) => s != BluetoothConnectionState.connecting)
            .timeout(const Duration(seconds: 10));
      } else {
        log.d('[BLE] already connected, proceeding');
      }

      final finalState = await _device!.connectionState.first;
      log.d('[BLE] state after connect=$finalState');
      if (finalState != BluetoothConnectionState.connected) {
        log.d('[BLE] not connected after attempt; aborting this cycle');
        return;
      }
      _connectionStreamController.add(true);
      // Small settle delay before discovery
      await Future.delayed(const Duration(milliseconds: 200));

      // Discover services
      final services = await _device!.discoverServices();
      log.d('[BLE] discovered services=${services.length}');
      final envService = services.firstWhere(
        (s) => s.uuid == serviceUuid,
        orElse: () => services.isNotEmpty ? services.first : services.last,
      );
      log.d('[BLE] using service ${envService.uuid.str}');

      // Find chars
      BluetoothCharacteristic? tempChar;
      BluetoothCharacteristic? humidityChar;
      BluetoothCharacteristic? pressureChar;
      BluetoothCharacteristic? gasChar;

      for (final c in envService.characteristics) {
        log.d('[BLE] char ${c.uuid.str} props=${c.properties}');
        if (c.uuid == tempUuid) {
          log.d('[BLE] temp char ${c.uuid.str}');
          tempChar = c;
        }
        if (c.uuid == humidityUuid) {
          log.d('[BLE] humidity char ${c.uuid.str}');
          humidityChar = c;
        }
        if (c.uuid == pressureUuid) {
          log.d('[BLE] pressure char ${c.uuid.str}');
          pressureChar = c;
        }
        if (c.uuid == gasUuid) {
          log.d('[BLE] gas char ${c.uuid.str}');
          gasChar = c;
        }
        // connected characteristic ignored in app; we infer via connection state
      }

      Future<void> _subscribe(
        BluetoothCharacteristic? c,
        void Function(double) onValue,
      ) async {
        if (c == null) return;
        log.d('[BLE] subscribe ${c.uuid.str}');
        await c.setNotifyValue(true);
        c.onValueReceived.listen((data) {
          log.d('[BLE] notify ${c.uuid.str} len=${data.length}');
          if (data.length >= 4) {
            final value = _bytesToFloat32(data);
            onValue(value);
            log.d('[BLE] value ${c.uuid.str} = $value');
          }
        });
        // also read initial
        final init = await c.read();
        log.d('[BLE] read init ${c.uuid.str} len=${init.length}');
        if (init.length >= 4) onValue(_bytesToFloat32(init));
      }

      await _subscribe(tempChar, _tempController.add);
      await _subscribe(humidityChar, _humidityController.add);
      await _subscribe(pressureChar, _pressureController.add);
      await _subscribe(gasChar, _gasController.add);

      // monitor connection
      _device!.connectionState.listen((s) {
        final connected = s == BluetoothConnectionState.connected;
        _connectionStreamController.add(connected);
        log.d('[BLE] state=${s.toString()}');
      });
    } catch (e, st) {
      // log error and let periodic retry handle next attempt
      try {
        final stateDesc = _device == null
            ? 'no_device'
            : (await _device!.connectionState.first).toString();
        Get.find<LogService>().d(
          '[BLE] error during connect: $e state=$stateDesc',
        );
      } catch (_) {}
    } finally {
      _isConnecting = false;
    }
  }

  Future<void> disconnect() async {
    _reconnectTimer?.cancel();
    if (_device != null) {
      try {
        await _device!.disconnect();
      } catch (_) {}
    }
  }

  void dispose() {
    _reconnectTimer?.cancel();
    _tempController.close();
    _humidityController.close();
    _pressureController.close();
    _gasController.close();
    _connectionStreamController.close();
  }

  static double _bytesToFloat32(List<int> bytes) {
    final b = bytes.sublist(0, 4);
    final bd = ByteData.sublistView(Uint8List.fromList(b));
    return bd.getFloat32(0, Endian.little);
  }
}
