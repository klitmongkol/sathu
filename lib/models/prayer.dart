import 'prayer_type.dart';

class Prayer {
  final String id; 
  final String title;
  final PrayerType type;
  final String? audio;
  final String? text;
  final List<String> lines;
  final List<KaraokeChar> karaoke;

  Prayer({
    required this.id,
    required this.title,
    required this.type,
    this.audio,
    this.text,
    this.lines = const [],
    this.karaoke = const [],
  });

  factory Prayer.fromJson(Map<String, dynamic> json) {
    return Prayer(
      id: json['title'] ?? '', 
      title: json['title'] ?? '',
      type: json['type'] == 'mantra' ? PrayerType.mantra : PrayerType.prayer,
      audio: json['audio'],
      text: json['text'],
      lines: (json['lines'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      karaoke: (json['karaoke'] as List<dynamic>?)?.map((e) => KaraokeChar.fromJson(e)).toList() ?? [],
    );
  }
}

class KaraokeChar {
  final String char;
  final double time;
  final int? line; 

  KaraokeChar({required this.char, required this.time, this.line});

  factory KaraokeChar.fromJson(Map<String, dynamic> json) {
    return KaraokeChar(
      char: json['char'] ?? '',
      time: (json['time'] ?? 0).toDouble(),
      line: json['line'], 
    );
  }
}