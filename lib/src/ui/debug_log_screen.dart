import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../services/log_service.dart';

class DebugLogScreen extends StatelessWidget {
  const DebugLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final log = Get.find<LogService>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Debug Logs'),
        actions: [
          IconButton(
            tooltip: 'Clear',
            onPressed: log.clear,
            icon: const Icon(Icons.delete_forever),
          ),
        ],
      ),
      body: Obx(() {
        final lines = log.entries;
        return Padding(
          padding: const EdgeInsets.all(12),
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
      }),
    );
  }
}
