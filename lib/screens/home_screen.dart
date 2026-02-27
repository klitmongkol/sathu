import 'package:flutter/material.dart';

import '../models/prayer.dart';
import '../services/prayer_service.dart';
import 'mantra_page.dart';
import 'prayer_detail_screen.dart';
import 'prayer_page.dart';
import 'settings_page.dart'; // ตรวจสอบว่ามีไฟล์ชื่อนี้จริง

class HomeScreen extends StatefulWidget {
  final bool isDarkMode;
  final double fontSizeModifier;
  final Function(bool) onThemeChanged;
  final Function(double) onFontSizeChanged;

  const HomeScreen({
    super.key,
    required this.isDarkMode,
    required this.fontSizeModifier,
    required this.onThemeChanged,
    required this.onFontSizeChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  // ✅ แก้ Error: ย้ายฟังก์ชันมาไว้ใน State
  Widget _buildDashboard() {
    return FutureBuilder<List<Prayer>>(
      future: PrayerService.loadFavorites(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final favs = snapshot.data ?? [];
        if (favs.isEmpty) {
          return const Center(child: Text('ยังไม่มีรายการบันทึก\nกดไอคอนคั่นหน้าเพื่อบันทึก'));
        }
        return ListView.builder(
          itemCount: favs.length,
          itemBuilder: (context, index) {
            final p = favs[index];
            return ListTile(
              leading: const Icon(Icons.bookmark, color: Colors.orange),
              title: Text(p.title),
              onTap: () => Navigator.push(
                context, 
                MaterialPageRoute(builder: (_) => PrayerDetailScreen(prayer: p))
              ).then((_) => setState(() {})),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // ✅ แก้ Error: สร้าง List ของหน้าใน build เพื่อให้เข้าถึง widget. ได้
    final List<Widget> pages = [
      _buildDashboard(),
      const MantraPage(),
      const PrayerPage(),
      SettingsPage( // ตรวจสอบว่าใน settings_page.dart ชื่อคลาสคือ SettingsPage
        isDarkMode: widget.isDarkMode,
        fontSizeModifier: widget.fontSizeModifier,
        onThemeChanged: widget.onThemeChanged,
        onFontSizeChanged: widget.onFontSizeChanged,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sathu App'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        type: BottomNavigationBarType.fixed,
        onTap: (i) => setState(() => _currentIndex = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.bookmarks), label: 'ที่บันทึก'),
          BottomNavigationBarItem(icon: Icon(Icons.auto_awesome), label: 'คาถา'),
          BottomNavigationBarItem(icon: Icon(Icons.menu_book), label: 'บทสวด'),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'ตั้งค่า'),
        ],
      ),
    );
  }
}