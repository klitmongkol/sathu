import 'dart:async'; // ✅ เพิ่มตัวนี้

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../models/prayer.dart';
import '../models/prayer_type.dart';
import '../services/favorite_service.dart';

class PrayerDetailScreen extends StatefulWidget {
  final Prayer prayer;
  const PrayerDetailScreen({super.key, required this.prayer});

  @override
  State<PrayerDetailScreen> createState() => _PrayerDetailScreenState();
}

class _PrayerDetailScreenState extends State<PrayerDetailScreen> {
  final AudioPlayer _player = AudioPlayer();
  int _activeIndex = -1;
  bool _isFav = false;
  StreamSubscription? _playerCompleteSubscription; // ✅ ตัวแปรไว้เก็บการฟังเสียงจบ

  @override
  void initState() {
    super.initState();
    _checkFavorite();
    _startPlaying();
  }

  Future<void> _checkFavorite() async {
    bool fav = await FavoriteService.isFavorite(widget.prayer.id);
    if (mounted) setState(() => _isFav = fav);
  }

  void _startPlaying() async {
    if (widget.prayer.type == PrayerType.prayer && widget.prayer.audio != null) {
      try {
        await _player.play(AssetSource(widget.prayer.audio!));
        
        // 1. ติดตามตำแหน่งเวลาเพื่อทำคาราโอเกะ
        _player.onPositionChanged.listen((pos) {
          if (mounted) _updateIndex(pos.inMilliseconds / 1000.0);
        });

        // 2. ✅ ดักฟังเมื่อไฟล์เสียงเล่นจบ
        _playerCompleteSubscription = _player.onPlayerComplete.listen((event) {
          if (mounted) {
            // หน่วงเวลาเล็กน้อย 1-2 วินาทีเพื่อให้คนใช้ได้เตรียมใจก่อนเด้งออก
            Future.delayed(const Duration(seconds: 1), () {
              if (mounted) Navigator.pop(context); 
            });
          }
        });
      } catch (e) {
        debugPrint("Error playing audio: $e");
      }
    }
  }

  void _updateIndex(double time) {
    int idx = -1;
    for (int i = 0; i < widget.prayer.karaoke.length; i++) {
      if (time >= widget.prayer.karaoke[i].time) idx = i;
      else break;
    }
    if (_activeIndex != idx) setState(() => _activeIndex = idx);
  }

  @override
  void dispose() {
    _playerCompleteSubscription?.cancel(); // ✅ ยกเลิกการฟังเสียงเมื่อออกจากหน้า
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final karaoke = widget.prayer.karaoke;
    int currentLine = (_activeIndex >= 0 && _activeIndex < karaoke.length) 
        ? (karaoke[_activeIndex].line ?? -1) : -1;

    double baseFontSize = Theme.of(context).textTheme.bodyLarge?.fontSize ?? 22;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.prayer.title),
        actions: [
          IconButton(
            icon: Icon(_isFav ? Icons.bookmark : Icons.bookmark_border),
            color: _isFav ? Colors.orange : null,
            onPressed: () async {
              await FavoriteService.toggleFavorite(widget.prayer.id);
              _checkFavorite();
            },
          )
        ],
      ),
      body: widget.prayer.type == PrayerType.mantra
          ? Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Text(
                  widget.prayer.text ?? 'ไม่มีข้อมูลข้อความ',
                  style: TextStyle(fontSize: baseFontSize, height: 1.5),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : Container(
              width: double.infinity,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(20),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 4,
                runSpacing: 8,
                children: karaoke.map((item) {
                  if (item.line != currentLine) return const SizedBox.shrink();
                  int i = karaoke.indexOf(item);
                  return AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 150),
                    style: TextStyle(
                      fontSize: baseFontSize + 10,
                      fontWeight: FontWeight.bold,
                      color: i <= _activeIndex ? Colors.orange : Colors.grey.shade300,
                    ),
                    child: Text(item.char),
                  );
                }).toList(),
              ),
            ),
    );
  }
}