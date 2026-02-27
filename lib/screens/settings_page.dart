import 'package:flutter/material.dart';

class SettingsPage extends StatelessWidget {
  final bool isDarkMode;
  final double fontSizeModifier;
  final Function(bool) onThemeChanged;
  final Function(double) onFontSizeChanged;

  const SettingsPage({
    super.key,
    required this.isDarkMode,
    required this.fontSizeModifier,
    required this.onThemeChanged,
    required this.onFontSizeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        const Padding(
          padding: EdgeInsets.all(16.0),
          child: Text("การตั้งค่าทั่วไป", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange)),
        ),
        
        // สลับโหมดมืด
        SwitchListTile(
          title: const Text("โหมดมืด (Dark Mode)"),
          subtitle: const Text("เปลี่ยนหน้าตาแอปให้ถนอมสายตาในที่มืด"),
          secondary: const Icon(Icons.dark_mode),
          value: isDarkMode,
          onChanged: onThemeChanged,
        ),

        const Divider(),

        // ปรับขนาดตัวอักษร
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.format_size, color: Colors.grey),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("ขนาดตัวอักษรบทสวด"),
                    Slider(
                      value: fontSizeModifier,
                      min: 0.8,
                      max: 2.0,
                      divisions: 6,
                      label: "${(fontSizeModifier * 100).toInt()}%",
                      onChanged: onFontSizeChanged,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const Divider(),

        // เกี่ยวกับศาสนา
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: const Text("เกี่ยวกับแอป"),
          subtitle: const Text("เวอร์ชัน 1.0.0 (ธรรมะสวัสดี)"),
          onTap: () {
            showAboutDialog(
              context: context,
              applicationName: "Sathu App",
              applicationVersion: "1.0.0",
              applicationIcon: const Icon(Icons.auto_awesome, color: Colors.orange, size: 40),
            );
          },
        ),
      ],
    );
  }
}