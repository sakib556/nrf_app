import 'dart:async';

import 'package:get/get.dart';

import '../services/ble_service.dart';
import '../services/log_service.dart';

class BleController extends GetxController {
  final BleService _service = BleService();

  final RxBool isConnected = false.obs;
  final RxDouble temperature = RxDouble(double.nan);
  final RxDouble humidity = RxDouble(double.nan);
  final RxDouble pressure = RxDouble(double.nan);
  final RxDouble gas = RxDouble(double.nan);

  StreamSubscription<bool>? _connSub;
  StreamSubscription<double>? _tSub;
  StreamSubscription<double>? _hSub;
  StreamSubscription<double>? _pSub;
  StreamSubscription<double>? _gSub;

  @override
  void onInit() {
    super.onInit();
    Get.put(LogService(), permanent: true).d('[CTRL] init');
    _connSub = _service.connectionStream.listen((v) => isConnected.value = v);
    _tSub = _service.temperatureStream.listen((v) => temperature.value = v);
    _hSub = _service.humidityStream.listen((v) => humidity.value = v);
    _pSub = _service.pressureStream.listen((v) => pressure.value = v);
    _gSub = _service.gasStream.listen((v) => gas.value = v);
    _service.startAutoConnect();
  }

  @override
  void onClose() {
    _connSub?.cancel();
    _tSub?.cancel();
    _hSub?.cancel();
    _pSub?.cancel();
    _gSub?.cancel();
    _service.dispose();
    super.onClose();
  }

  Future<void> disconnect() => _service.disconnect();
}
