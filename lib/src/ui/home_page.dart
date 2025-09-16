import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/ble_controller.dart';
import '../services/log_service.dart';
import 'debug_log_screen.dart';

class HomePage extends GetView<BleController> {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('XIAO BME680'),
        actions: [
          Obx(
            () => Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Row(
                  children: [
                    Icon(
                      controller.isConnected.value
                          ? Icons.bluetooth_connected
                          : Icons.bluetooth_disabled,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      controller.isConnected.value
                          ? 'Connected'
                          : 'Disconnected',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: Obx(() {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _tile('Temperature', controller.temperature.value, '°C'),
            _tile('Humidity', controller.humidity.value, '%'),
            _tile('Pressure', controller.pressure.value, 'hPa'),
            _tile('Gas', controller.gas.value, 'kΩ'),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: controller.disconnect,
              child: const Text('Disconnect'),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Debug Logs',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Clear',
                      onPressed: Get.find<LogService>().clear,
                      icon: const Icon(Icons.delete_forever),
                    ),
                    IconButton(
                      tooltip: 'Fullscreen',
                      onPressed: () => Get.to(() => const DebugLogScreen()),
                      icon: const Icon(Icons.fullscreen),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            _logs(),
          ],
        );
      }),
    );
  }

  Widget _tile(String title, double value, String unit) {
    final text = value.isNaN ? '--' : value.toStringAsFixed(2);
    return Card(
      child: ListTile(
        title: Text(title),
        trailing: Text(
          '$text $unit',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _logs() {
    final log = Get.find<LogService>();
    return Obx(() {
      final lines = log.entries;
      return Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade400),
          borderRadius: BorderRadius.circular(8),
        ),
        constraints: const BoxConstraints(maxHeight: 240),
        child: Scrollbar(
          child: ListView.builder(
            itemCount: lines.length,
            itemBuilder: (_, i) => Text(
              lines[i],
              style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
            ),
          ),
        ),
      );
    });
  }
}
