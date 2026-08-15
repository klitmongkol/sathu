// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/splash.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  หน้าเปิดแอปมีแค่ 3 อย่าง
//    ตราสัญลักษณ์ · ข้อความต้อนรับ · หลอดโหลด
//
//  ไม่มีรายชื่อไฟล์ ไม่มีเปอร์เซ็นต์ ไม่มีสถิติ
//  ผู้ใช้มาสวดมนต์ ไม่ได้มาดูรายงาน
//
//  หน้านี้จะไม่โผล่ทุกครั้ง — ถ้า catalog_revision เท่าเดิม
//  จะข้ามภายในเสี้ยววินาที
// ═══════════════════════════════════════════════════════════════

import 'dart:async';

import 'package:flutter/material.dart';

import '../background.dart';
import '../prefs.dart';
import '../sync.dart';
import '../theme.dart';

class SplashScreen extends StatefulWidget {
  final SyncEngine engine;
  final Prefs prefs;
  final VoidCallback onDone;

  const SplashScreen({
    super.key,
    required this.engine,
    required this.prefs,
    required this.onDone,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _canSkip = false;
  bool _finished = false;
  Timer? _skipTimer;

  /// ข้อความต้อนรับ — ของจริงมาจาก ui_versions.welcome_text
  /// เปลี่ยนจากหลังบ้านได้โดยไม่ต้องอัปเดตแอป
  String get _welcome =>
      widget.engine.welcomeText ?? 'ขอให้การสวดมนต์วันนี้\nนำความสงบมาสู่ใจ';

  @override
  void initState() {
    super.initState();
    // ถ้าเน็ตช้า อย่าให้ผู้ใช้ติดอยู่หน้านี้
    _skipTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && !_finished) setState(() => _canSkip = true);
    });
    _boot();
  }

  @override
  void dispose() {
    _skipTimer?.cancel();
    super.dispose();
  }

  Future<void> _boot() async {
    await widget.engine.init();
    await widget.engine.sync();
    await widget.engine.downloadCore();

    if (!mounted) return;
    setState(() {
      _finished = true;
      _canSkip = false;
    });

    // ค้างครึ่งวินาทีให้เห็นว่าเสร็จ
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (mounted) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.engine;

    return Scaffold(
      body: AmbientBackground(
        prefs: widget.prefs,
        child: SafeArea(
          child: ListenableBuilder(
            listenable: e,
            builder: (context, _) {
              final p = e.bootProgress;
              return Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 30),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Sigil(size: 78, glow: 40),
                      const SizedBox(height: 18),
                      const GiltText('สาธุ', size: 26, spacing: 4),
                      const SizedBox(height: 12),
                      Text(
                        _welcome,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: T.serif,
                          fontSize: 16,
                          height: 1.9,
                          color: T.ivory.withValues(alpha: 0.85),
                        ),
                      ),
                      const SizedBox(height: 34),
                      _bar(p),
                      const SizedBox(height: 10),
                      Text(
                        _finished ? 'พร้อมแล้ว' : e.bootMessage,
                        style: const TextStyle(fontSize: 11, color: T.ash),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        height: 34,
                        child: _canSkip
                            ? OutlinedButton(
                                onPressed: widget.onDone,
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: T.hair),
                                  foregroundColor: T.ash,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14),
                                ),
                                child: const Text('เข้าใช้งานก่อน',
                                    style: TextStyle(fontSize: 12)),
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _bar(double value) {
    return Container(
      width: 196,
      height: 6,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: T.gold.withValues(alpha: 0.28)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: value.clamp(0.02, 1.0),
            child: Container(
              decoration: BoxDecoration(
                gradient: T.giltGradient,
                boxShadow: [
                  BoxShadow(
                      color: T.goldLit.withValues(alpha: 0.6), blurRadius: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
