import 'dart:collection';

import 'package:get/get.dart';

class LogService extends GetxService {
  static const int maxEntries = 500;

  final RxList<String> _entries = <String>[].obs;
  UnmodifiableListView<String> get entries => UnmodifiableListView(_entries);

  void d(String message) {
    final now = DateTime.now().toIso8601String();
    final line = '[$now] $message';
    _entries.add(line);
    print(line);
    if (_entries.length > maxEntries) {
      _entries.removeRange(0, _entries.length - maxEntries);
    }
  }

  void clear() => _entries.clear();
}
