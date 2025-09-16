import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'src/ui/home_page.dart';
import 'src/controllers/ble_controller.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'nRF Sensor',
      home: Builder(
        builder: (context) {
          Get.put(BleController());
          return const HomePage();
        },
      ),
    );
  }
}
