import 'package:flutter/material.dart';

import '../models/prayer.dart';
import '../services/prayer_service.dart';
import 'prayer_detail_screen.dart';

class PrayerListScreen extends StatelessWidget {
  const PrayerListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Prayer>>(
      future: PrayerService.loadOnlyPrayers(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final list = snapshot.data!;

        return ListView.builder(
          itemCount: list.length,
          itemBuilder: (context, index) {
            final p = list[index];

            return ListTile(
              leading: const Icon(Icons.menu_book),
              title: Text(p.title),

              // ✅ ตรงนี้คือที่เพิ่ม
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PrayerDetailScreen(prayer: p),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
