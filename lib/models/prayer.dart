// lib/models/prayer.dart
import 'prayer_type.dart';

class KaraokeChar {
  final String char;
  final double time;

  KaraokeChar({required this.char, required this.time});

  factory KaraokeChar.fromJson(Map<String, dynamic> json) {
    return KaraokeChar(
      char: json['char'] as String? ?? '',
      time: (json['time'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class Prayer {
  final String title;
  final PrayerType type;
  final String? audio;
  final List<KaraokeChar> karaoke;
  final String? text; // <-- เพิ่ม field สำหรับ mantra

  Prayer({
    required this.title,
    required this.type,
    this.audio,
    required this.karaoke,
    this.text, // <-- constructor
  });

  factory Prayer.fromJson(Map<String, dynamic> json) {
    return Prayer(
      title: json['title'] as String? ?? '',
      type: prayerTypeFromString(json['type'] as String?),
      audio: json['audio'] as String?,
      karaoke: (json['karaoke'] as List<dynamic>?)
              ?.map((e) => KaraokeChar.fromJson(e as Map<String, dynamic>))
              .toList() ?? [],
      text: json['text'] as String?,
    );
  }
}
