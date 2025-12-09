import 'package:flutter/material.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ตั้งค่า')),
      body: ListView(
        children: const [
          ListTile(
            leading: Icon(Icons.dark_mode),
            title: Text('โหมดมืด'),
          ),
          ListTile(
            leading: Icon(Icons.text_fields),
            title: Text('ขนาดตัวอักษร'),
          ),
          ListTile(
            leading: Icon(Icons.volume_up),
            title: Text('เสียงบทสวด'),
          ),
        ],
      ),
    );
  }
}
