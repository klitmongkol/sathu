import 'package:flutter/material.dart';

import '../models/prayer.dart';
import '../services/prayer_service.dart';
import 'prayer_detail_screen.dart';

class PrayerPage extends StatefulWidget {
  const PrayerPage({super.key});

  @override
  State<PrayerPage> createState() => _PrayerPageState();
}

class _PrayerPageState extends State<PrayerPage> {
  List<Prayer> _prayers = [];

  @override
  void initState() {
    super.initState();
    _loadPrayers();
  }

  Future<void> _loadPrayers() async {
    final prayers = await PrayerService.loadOnlyPrayers(); // หรือ loadOnlyMantras()
    setState(() => _prayers = prayers);
  }

  @override
  Widget build(BuildContext context) {
    if (_prayers.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return Scaffold(
      body: ListView.builder(
        itemCount: _prayers.length,
        itemBuilder: (context, index) {
          final prayer = _prayers[index];
          return ListTile(
            title: Text(prayer.title),
            trailing: const Icon(Icons.play_arrow),
            onTap: () {
              // ไปหน้ารายละเอียดบทสวด (คาราโอเกะ)
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PrayerDetailScreen(prayer: prayer),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
