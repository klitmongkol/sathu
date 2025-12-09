import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../models/prayer.dart';
import '../models/prayer_type.dart'; // <-- เพิ่มบรรทัดนี้

class PrayerDetailScreen extends StatefulWidget {
  final Prayer prayer;

  const PrayerDetailScreen({super.key, required this.prayer});

  @override
  State<PrayerDetailScreen> createState() => _PrayerDetailScreenState();
}

class _PrayerDetailScreenState extends State<PrayerDetailScreen> {
  final AudioPlayer _player = AudioPlayer();
  int _activeIndex = -1;

  @override
  void initState() {
    super.initState();
    _playPrayer();
  }

  Future<void> _playPrayer() async {
    if (widget.prayer.type != PrayerType.mantra) {
      final audioPath = widget.prayer.audio;
      if (audioPath != null) {
        await _player.play(AssetSource(audioPath));
        await _player.resume();
      }

      double prevTime = 0;
      for (int i = 0; i < widget.prayer.karaoke.length; i++) {
        final char = widget.prayer.karaoke[i];
        final currentTime = char.time ?? 0;
        final delay = currentTime - prevTime;
        await Future.delayed(Duration(milliseconds: (delay * 1000).round()));
        if (!mounted) return;
        setState(() => _activeIndex = i);
        prevTime = currentTime;
      }
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.prayer.type == PrayerType.mantra) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.prayer.title)),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              widget.prayer.text ?? '',
              style: const TextStyle(fontSize: 24, height: 1.6),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final karaoke = widget.prayer.karaoke;
    return Scaffold(
      appBar: AppBar(title: Text(widget.prayer.title)),
      body: Center(
        child: Wrap(
          alignment: WrapAlignment.center,
          children: List.generate(karaoke.length, (index) {
            final char = karaoke[index].char;
            return AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 60),
              style: TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.bold,
                color: index <= _activeIndex
                    ? Colors.orange
                    : Colors.grey.shade700,
              ),
              child: Text(char),
            );
          }),
        ),
      ),
    );
  }
}
