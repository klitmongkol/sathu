// lib/models/prayer.dart
import 'prayer_type.dart';

class Prayer {
  final String title;
  final PrayerType type;
  final String? audio;
  final String? text;
  final List<String> lines;
  final List<KaraokeChar> karaoke;

  Prayer({
    required this.title,
    required this.type,
    this.audio,
    this.text,
    this.lines = const [],
    this.karaoke = const [],
  });

  factory Prayer.fromJson(Map<String, dynamic> json) {
    return Prayer(
      title: json['title'] ?? '',
      type: json['type'] == 'mantra'
          ? PrayerType.mantra
          : PrayerType.prayer,
      audio: json['audio'],
      text: json['text'],
      lines: (json['lines'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      karaoke: (json['karaoke'] as List<dynamic>?)
              ?.map((e) => KaraokeChar.fromJson(e))
              .toList() ??
          [],
    );
  }
}

class KaraokeChar {
  final String char;
  final double time;

  KaraokeChar({
    required this.char,
    required this.time,
  });

  factory KaraokeChar.fromJson(Map<String, dynamic> json) {
    return KaraokeChar(
      char: json['char'] ?? '',
      time: (json['time'] ?? 0).toDouble(),
    );
  }
}
