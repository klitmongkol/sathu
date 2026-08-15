// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/player.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  หน้าสวดมนต์ — เล่นเสียงพร้อมไฮไลต์คาราโอเกะทีละพยางค์
//
//  หลักที่ยึด
//    · ตัวอักษรใหญ่ อ่านได้จากระยะวางมือถือบนโต๊ะหมู่
//    · บรรทัดปัจจุบันอยู่กลางจอเสมอ ไม่ต้องเลื่อนตามเอง
//    · แตะบรรทัดไหนก็กระโดดไปท่อนนั้น สำหรับคนสวดค้างไว้
//    · ไม่มีอะไรกะพริบหรือเด้ง สมาธิสำคัญกว่าลูกเล่น
// ═══════════════════════════════════════════════════════════════

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:just_audio/just_audio.dart';

import '../bundled.dart';
import '../karaoke.dart';
import '../theme.dart';

class PlayerScreen extends StatefulWidget {
  final BundledItem item;

  const PlayerScreen({super.key, required this.item});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with SingleTickerProviderStateMixin {
  final _player = AudioPlayer();
  final _scroll = ScrollController();

  /// positionStream ของ just_audio ส่งค่ามาราว 5 ครั้งต่อวินาที
  /// ซึ่งหยาบเกินไปสำหรับพยางค์ที่ยาว 300 ms — ไฮไลต์จะกระตุก
  /// จึงอ่าน _player.position เองทุกเฟรมแทน ค่านั้นคำนวณจาก
  /// จุดอ้างอิงล่าสุดบวกเวลาที่ผ่านไป ละเอียดพอสำหรับคาราโอเกะ
  Ticker? _ticker;

  KaraokeDoc? _doc;
  String? _error;

  Duration _pos = Duration.zero;
  int _line = -1;
  int _token = -1;

  /// หยุดเลื่อนอัตโนมัติชั่วคราวเมื่อผู้ใช้เลื่อนเอง
  bool _userScrolling = false;
  Timer? _resumeAuto;

  static const _lineExtent = 108.0;

  @override
  void initState() {
    super.initState();
    _load();
    _scroll.addListener(_onUserScroll);
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _resumeAuto?.cancel();
    _scroll.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final doc = KaraokeDoc.fromJson(await widget.item.loadData());

      if (widget.item.audioAsset != null) {
        await _player.setAsset(widget.item.audioAsset!);
      }

      _ticker = createTicker((_) => _onTick(_player.position))..start();

      if (!mounted) return;
      setState(() => _doc = doc);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'เปิดบทนี้ไม่ได้\n$e');
    }
  }

  void _onTick(Duration p) {
    final doc = _doc;
    if (doc == null || !mounted) return;

    final li = doc.lineAt(p);
    final ti = doc.tokenAt(li, p);

    // แถบเวลาขยับทุก 1 วินาทีก็พอ ไม่ต้องวาดใหม่ทุกเฟรม
    final secondChanged = p.inSeconds != _pos.inSeconds;

    if (li == _line && ti == _token && !secondChanged) {
      _pos = p;
      return;
    }

    final lineChanged = li != _line;
    setState(() {
      _pos = p;
      _line = li;
      _token = ti;
    });

    if (lineChanged && li >= 0) _center(li);
  }

  void _center(int index) {
    if (_userScrolling || !_scroll.hasClients) return;

    final viewport = _scroll.position.viewportDimension;
    final target = (index * _lineExtent) - (viewport / 2) + (_lineExtent / 2);
    final clamped = target.clamp(0.0, _scroll.position.maxScrollExtent);

    _scroll.animateTo(
      clamped,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  void _onUserScroll() {
    if (_scroll.position.userScrollDirection == ScrollDirection.idle) return;
    _userScrolling = true;
    _resumeAuto?.cancel();
    // กลับมาเลื่อนเองหลังผู้ใช้หยุดแตะ 4 วินาที
    _resumeAuto = Timer(const Duration(seconds: 4), () {
      _userScrolling = false;
      if (_line >= 0) _center(_line);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: T.voidBg,
      appBar: AppBar(
        backgroundColor: T.shrine,
        elevation: 0,
        iconTheme: const IconThemeData(color: T.goldDim),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.item.title,
                style: const TextStyle(fontFamily: T.serif, fontSize: 17)),
            if (widget.item.subtitle != null)
              Text(widget.item.subtitle!,
                  style: const TextStyle(fontSize: 10.5, color: T.ash)),
          ],
        ),
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Text(_error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: T.ember, fontSize: 13)),
              ),
            )
          : _doc == null
              ? const Center(
                  child:
                      CircularProgressIndicator(color: T.goldDim, strokeWidth: 2))
              : Column(
                  children: [
                    Expanded(child: _lyrics()),
                    _controls(),
                  ],
                ),
    );
  }

  // ══════════════ เนื้อบทสวด ══════════════

  Widget _lyrics() {
    final doc = _doc!;
    if (doc.isEmpty) {
      return const Center(
        child: Text('บทนี้ยังไม่มีคาราโอเกะ',
            style: TextStyle(color: T.ash, fontSize: 13)),
      );
    }

    return ShaderMask(
      // จางที่ขอบบนล่าง ดึงสายตาเข้ากลางจอ
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          Colors.white,
          Colors.white,
          Colors.transparent
        ],
        stops: [0.0, 0.16, 0.84, 1.0],
      ).createShader(r),
      blendMode: BlendMode.dstIn,
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 22),
        itemCount: doc.lines.length,
        itemBuilder: (context, i) => _lineWidget(doc.lines[i], i),
      ),
    );
  }

  Widget _lineWidget(KLine line, int index) {
    final isCurrent = index == _line;
    final isPast = _line >= 0 && index < _line;

    return GestureDetector(
      onTap: () {
        _player.seek(line.start);
        setState(() {
          _line = index;
          _token = -1;
        });
        _center(index);
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: _lineExtent),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: AnimatedOpacity(
          opacity: isCurrent ? 1.0 : (isPast ? 0.3 : 0.48),
          duration: const Duration(milliseconds: 300),
          child: Wrap(
            spacing: 2,
            runSpacing: 6,
            children: [
              for (var i = 0; i < line.visible.length; i++)
                _tokenWidget(
                  line.visible[i],
                  isCurrent && i <= _token,
                  isCurrent,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tokenWidget(KToken token, bool sung, bool onCurrentLine) {
    return AnimatedDefaultTextStyle(
      duration: const Duration(milliseconds: 180),
      style: TextStyle(
        fontFamily: T.serif,
        fontSize: onCurrentLine ? 27 : 21,
        height: 1.5,
        color: sung ? T.goldLit : T.ivory,
        shadows: sung
            ? const [Shadow(color: Color(0x88DCAE4E), blurRadius: 16)]
            : null,
      ),
      child: Text(token.text),
    );
  }

  // ══════════════ แถบควบคุม ══════════════

  Widget _controls() {
    final total =
        _player.duration ?? Duration(milliseconds: widget.item.audioDurationMs);
    final maxMs = total.inMilliseconds == 0 ? 1 : total.inMilliseconds;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
      decoration: const BoxDecoration(
        color: T.shrine,
        border: Border(top: BorderSide(color: T.hair)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 2,
              activeTrackColor: T.gold,
              inactiveTrackColor: T.goldDeep.withValues(alpha: 0.4),
              thumbColor: T.goldLit,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: Slider(
              value: _pos.inMilliseconds.clamp(0, maxMs).toDouble(),
              max: maxMs.toDouble(),
              onChanged: (v) => _player.seek(Duration(milliseconds: v.round())),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_fmt(_pos),
                    style: const TextStyle(fontSize: 11, color: T.ash)),
                Text(_fmt(total),
                    style: const TextStyle(fontSize: 11, color: T.ash)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _iconBtn(Icons.replay_10, () => _nudge(-10)),
              const SizedBox(width: 22),
              _playButton(),
              const SizedBox(width: 22),
              _iconBtn(Icons.forward_10, () => _nudge(10)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _playButton() {
    return StreamBuilder<PlayerState>(
      stream: _player.playerStateStream,
      builder: (context, snap) {
        final state = snap.data;
        final playing = state?.playing ?? false;
        final done = state?.processingState == ProcessingState.completed;

        return GestureDetector(
          onTap: () {
            if (done) {
              _player.seek(Duration.zero);
              _player.play();
            } else if (playing) {
              _player.pause();
            } else {
              _player.play();
            }
          },
          child: Gilt(
            radius: 40,
            padding: const EdgeInsets.all(15),
            child: Icon(
              done
                  ? Icons.replay
                  : playing
                      ? Icons.pause
                      : Icons.play_arrow,
              color: T.voidBg,
              size: 30,
            ),
          ),
        );
      },
    );
  }

  Widget _iconBtn(IconData icon, VoidCallback onTap) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(icon, color: T.goldDim, size: 26),
    );
  }

  void _nudge(int seconds) {
    var target = _pos + Duration(seconds: seconds);
    if (target < Duration.zero) target = Duration.zero;
    final total = _player.duration;
    if (total != null && target > total) target = total;
    _player.seek(target);
  }

  String _fmt(Duration d) {
    final s = d.inSeconds;
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }
}
