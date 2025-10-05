import 'package:hive_flutter/hive_flutter.dart';
class HiveService {
  static final Map<String, Box> _cache = {};

  static Future<void> init() async {
    await Hive.initFlutter();
  }

  static Future<Box> openBox(String name) async {
    if (_cache.containsKey(name)) return _cache[name]!;
    final box = await Hive.openBox(name);
    _cache[name] = box;
    return box;
  }

  static Box getBox(String name) {
    if (!_cache.containsKey(name)) {
      throw Exception('Box $name not opened yet');
    }
    return _cache[name]!;
  }
}
