// lib/services/prayer_service.dart
import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/prayer.dart';

class PrayerService {
  static const List<String> mantraFiles = [
    'assets/data/mantras/คาถาแผ่เมตตา.json',
    'assets/data/mantras/คาถามหาลาภ.json',
    'assets/data/mantras/คาถาเมตตามหานิยม.json',
    'assets/data/mantras/คาถาชนะอุปสรรค.json',
    'assets/data/mantras/คาถามงคลชีวิต.json',
    'assets/data/mantras/คาถาแคล้วคลาดปลอดภัย.json',
    'assets/data/mantras/คาถาเสริมสติปัญญา.json',
    'assets/data/mantras/คาถาให้กำลังใจ.json',
    'assets/data/mantras/คาถาเสริมโชคลาภ.json',
    'assets/data/mantras/คาถาภาวนาก่อนนอน.json',
    'assets/data/mantras/คาถาปลอดภัย.json',
    'assets/data/mantras/คาถาจิตสงบ.json',
  ];

  static const List<String> prayerFiles = [
    'assets/data/prayers/บทสวดพระพุทธ.json',
    'assets/data/prayers/บทสวดพุทธชัยมงคลคาถา.json',
  ];

  static Future<List<Prayer>> _loadFromFiles(List<String> files) async {
    final List<Prayer> result = [];

    for (final path in files) {
      final jsonString = await rootBundle.loadString(path);
      final Map<String, dynamic> jsonMap = json.decode(jsonString);
      result.add(Prayer.fromJson(jsonMap));
    }

    return result;
  }

  static Future<List<Prayer>> loadOnlyMantras() async {
    return _loadFromFiles(mantraFiles);
  }

  static Future<List<Prayer>> loadOnlyPrayers() async {
    return _loadFromFiles(prayerFiles);
  }
}
