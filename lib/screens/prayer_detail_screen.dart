// lib/screens/prayer_detail_screen.dart
import 'package:flutter/material.dart';

import '../models/prayer.dart';
import '../models/prayer_type.dart';

class PrayerDetailScreen extends StatelessWidget {
  final Prayer prayer;

  const PrayerDetailScreen({
    super.key,
    required this.prayer,
  });

  @override
  Widget build(BuildContext context) {
    // 🧘‍♂️ กรณีเป็น "คาถา"
    if (prayer.type == PrayerType.mantra) {
      return Scaffold(
        appBar: AppBar(title: Text(prayer.title)),
        body: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: prayer.lines.isNotEmpty ? prayer.lines.length : 1,
          itemBuilder: (context, index) {
            if (prayer.lines.isNotEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  prayer.lines[index],
                  style: const TextStyle(
                    fontSize: 24,
                    height: 1.6,
                  ),
                  textAlign: TextAlign.center,
                ),
              );
            } else {
              return Center(
                child: Text(
                  prayer.text ?? '',
                  style: const TextStyle(
                    fontSize: 24,
                    height: 1.6,
                  ),
                  textAlign: TextAlign.center,
                ),
              );
            }
          },
        ),
      );
    }

    // 🙏 กรณีเป็น "บทสวด"
    return Scaffold(
      appBar: AppBar(title: Text(prayer.title)),
      body: const Center(
        child: Text(
          'โหมดบทสวดยังไม่เปิดใช้งาน',
          style: TextStyle(fontSize: 20),
        ),
      ),
    );
  }
}
