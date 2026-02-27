import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/prayer.dart';
import 'favorite_service.dart';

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
    'assets/data/prayers/บทให้พร.json',
    'assets/data/prayers/บทให้พร-ยัสมิง.json',
  ];

  static Future<List<Prayer>> _loadFromFiles(List<String> files) async {
    final List<Prayer> result = [];
    for (var file in files) {
      try {
        final String response = await rootBundle.loadString(file);
        final data = json.decode(response);
        result.add(Prayer.fromJson(data));
      } catch (e) {
        print('Error loading $file: $e');
      }
    }
    return result;
  }

  static Future<List<Prayer>> loadOnlyMantras() => _loadFromFiles(mantraFiles);
  static Future<List<Prayer>> loadOnlyPrayers() => _loadFromFiles(prayerFiles);

  // ฟังก์ชันใหม่สำหรับหน้าแรก
  static Future<List<Prayer>> loadFavorites() async {
    final favIds = await FavoriteService.getFavoriteIds();
    final all = [...await loadOnlyMantras(), ...await loadOnlyPrayers()];
    return all.where((p) => favIds.contains(p.id)).toList();
  }
}