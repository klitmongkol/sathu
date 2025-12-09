import 'package:flutter/material.dart';

import '../models/prayer.dart';
import '../services/prayer_service.dart';
import 'prayer_detail_screen.dart';

class MantraListScreen extends StatelessWidget {
  const MantraListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Prayer>>(
      future: PrayerService.loadOnlyMantras(),
      builder: (context, snapshot) {
        // กำลังโหลด
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        // กรณีเกิด Error
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'เกิดข้อผิดพลาด:\n${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final mantras = snapshot.data ?? [];

        // ไม่มีข้อมูล
        if (mantras.isEmpty) {
          return const Center(child: Text('ไม่มีข้อมูลคาถา'));
        }

        // แสดงรายการ
        return ListView.builder(
          itemCount: mantras.length,
          itemBuilder: (context, index) {
            final m = mantras[index];
            return ListTile(
              title: Text(m.title),
              leading: const Icon(Icons.auto_awesome),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PrayerDetailScreen(prayer: m),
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
