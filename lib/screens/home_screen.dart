import 'package:flutter/material.dart';

import 'mantra_page.dart';
import 'prayer_page.dart';
import 'settings_page.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _pages = [
    const Center(child: Text('หน้าหลัก')),
    const MantraPage(),
    const PrayerPage(),
    const SettingsPage(),
  ];

  final List<String> _titles = [
    'หน้าหลัก',
    'รายการคาถา',
    'รายการบทสวด',
    'ตั้งค่า',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_titles[_currentIndex])),
      body: _pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'หน้าหลัก'),
          BottomNavigationBarItem(icon: Icon(Icons.book), label: 'คาถา'),
          BottomNavigationBarItem(icon: Icon(Icons.menu_book), label: 'บทสวด'),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'ตั้งค่า'),
        ],
        onTap: (index) {
          setState(() => _currentIndex = index);
        },
      ),
    );
  }
}
