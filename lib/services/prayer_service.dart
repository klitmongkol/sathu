// lib/services/prayer_service.dart
import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/prayer.dart';
import '../models/prayer_type.dart';

class PrayerService {
  static Future<List<Prayer>> loadPrayers() async {
    final String jsonString =
        await rootBundle.loadString('assets/data/prayers.json');
    final List<dynamic> jsonList = json.decode(jsonString);
    return jsonList.map((e) => Prayer.fromJson(e)).toList();
  }

  static Future<List<Prayer>> loadOnlyPrayers() async {
    final list = await loadPrayers();
    return list.where((p) => p.type == PrayerType.prayer).toList();
  }

  static Future<List<Prayer>> loadOnlyMantras() async {
    final list = await loadPrayers();
    return list.where((p) => p.type == PrayerType.mantra).toList();
  }
}
