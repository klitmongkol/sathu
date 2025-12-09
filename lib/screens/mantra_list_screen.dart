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
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final mantras = snapshot.data!;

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
