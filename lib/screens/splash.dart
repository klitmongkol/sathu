// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/splash.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  หน้าเปิดแอป = ภาพเต็มจอ + ของสี่อย่างวางชิดล่าง
//    ตราสัญลักษณ์ · ข้อความต้อนรับ · หลอดโหลด · ปุ่มเข้าก่อน
//
//  ═══ เพิ่มตัวเลขเมื่อ ๗ ธ.ค. ๒๕๖๙ ═══
//
//  ★ หลักเดิมยังถูก — ผู้ใช้มาสวดมนต์ ไม่ได้มาดูรายงาน ★
//
//  ที่เพิ่มตัวเลขไม่ใช่เพราะหลักนั้นผิด แต่เพราะหลอดสูงสามพิกเซล
//  บนภาพพื้นหลังที่มีลวดลาย มองไม่ออกว่ามันขยับ
//  ผู้ใช้จึงแยกไม่ออกว่าแอปกำลังทำงานหรือค้างไปแล้ว แล้วปิดทิ้งกลางคัน
//
//  ★ "เหลืออีกกี่บท" ไม่ใช่รายงาน มันคือคำตอบว่าต้องรออีกนานไหม ★
//  ส่วนรายชื่อไฟล์ยังไม่ใส่ อันนั้นเป็นรายงานจริง ๆ และไม่มีใครอยากอ่าน
//
//  ★ อย่าสับสนกับอีกเรื่อง ★
//  อาการ "เปิดแอปมาแล้วไม่มีเนื้อหาเลย" ไม่ได้เกิดจากหน้านี้
//  มันเกิดจากสวิตช์ "โหลดเฉพาะตอนต่อ WiFi" ที่เคยตั้งต้นเป็นเปิด
//  แก้ที่ Prefs.wifiOnly แล้ว คนละเรื่องกับตัวเลขบนหลอดนี้
//
//  ★ หน้านี้ปิดเอฟเฟกต์พื้นหลังทั้งหมด (ไม่มี AmbientBackground)
//    เอฟเฟกต์ยังทำงานตามปกติทุกหน้าหลังจากนี้ ★
//
//  ภาพพื้นหลังอยู่ที่ assets/splash/splash_bg.png
//  เปลี่ยนภาพได้โดยวางไฟล์ใหม่ทับที่พาธเดิม ไม่ต้องแก้โค้ดบรรทัดใด
//
//  หน้านี้จะไม่โผล่ทุกครั้ง — ถ้า catalog_revision เท่าเดิม
//  จะข้ามภายในเสี้ยววินาที
// ═══════════════════════════════════════════════════════════════

import 'dart:async';

import 'package:flutter/material.dart';

import '../prefs.dart';
import '../sync.dart';
import '../theme.dart';
import 'pages.dart' show fmtSize;

/// พาธเดียวที่โค้ดรู้จัก — เปลี่ยนไฟล์ที่พาธนี้ได้เลย
const String _kSplashImage = 'assets/splash/splash_bg.png';

/// สีพื้นใต้ภาพ ใช้ตอนภาพยังไม่ทันขึ้นและตอนไล่เฉดด้านล่าง
const Color _kInk = Color(0xFF0D0906);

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
  void didChangeDependencies() {
    super.didChangeDependencies();
    // โหลดภาพเข้าแคชก่อนวาด กันภาพกระพริบตอนเฟรมแรก
    precacheImage(const AssetImage(_kSplashImage), context);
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
      backgroundColor: _kInk,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ๑ · ภาพเต็มจอ ครอบทั้งใต้แถบสถานะและแถบล่าง
          Image.asset(
            _kSplashImage,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),

          // ๒ · ไล่เฉดมืดครึ่งล่าง ให้ตัวหนังสืออ่านออกทุกภาพ
          Align(
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              widthFactor: 1,
              heightFactor: 0.46,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x000D0906),
                      Color(0xE00D0906),
                      Color(0xF70D0906),
                    ],
                    stops: [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
          ),

          // ๓ · ของทั้งสี่อย่าง ชิดล่าง ห่างขอบจอ 96
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(30, 0, 30, 96),
              child: ListenableBuilder(
                listenable: e,
                builder: (context, _) {
                  final p = e.bootProgress;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Sigil(size: 78, glow: 40),
                      const SizedBox(height: 26),
                      Text(
                        _welcome,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: T.serif,
                          fontSize: 17,
                          height: 2.0,
                          color: T.ivory.withValues(alpha: 0.94),
                          shadows: const [
                            Shadow(
                              color: Color(0xCC000000),
                              blurRadius: 12,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 26),
                      _progress(e, p),
                      const SizedBox(height: 26),
                      SizedBox(
                        height: 34,
                        child: _canSkip
                            ? OutlinedButton(
                                onPressed: widget.onDone,
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                      color: T.gold.withValues(alpha: 0.42)),
                                  foregroundColor: T.ash,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16),
                                ),
                                child: const Text('เข้าใช้งานก่อน',
                                    style: TextStyle(fontSize: 13)),
                              )
                            : null,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// หลอดโหลดพร้อมตัวเลข
  ///
  /// ★ หลอดสูง ๗ ไม่ใช่ ๓ และกว้างเต็มขอบ ไม่ใช่ ๑๘๐ ★
  /// ของเดิมสูงสามพิกเซลบนภาพที่มีลวดลาย มองไม่ออกว่าขยับ
  ///
  /// ★ ตัวเลขหายไปเองเมื่อโหลดเสร็จ ★
  /// bootItemsTotal เป็นศูนย์แปลว่าไม่มีอะไรต้องโหลด
  /// เช่นเปิดแอปรอบที่สองซึ่งของครบอยู่แล้ว ตอนนั้นไม่ต้องรายงานอะไร
  Widget _progress(SyncEngine e, double value) {
    final total = e.bootItemsTotal;
    final showNumbers = total > 0 && !_finished;
    final pct = (value.clamp(0.0, 1.0) * 100).round();

    return Column(
      children: [
        if (showNumbers) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  'กำลังโหลด ${_thai(e.bootItemsDone + 1 > total ? total : e.bootItemsDone + 1)}'
                  ' จาก ${_thai(total)} บท',
                  style: TextStyle(
                    fontSize: 13,
                    color: T.ivory.withValues(alpha: 0.95),
                    shadows: const [
                      Shadow(color: Color(0xCC000000), blurRadius: 10),
                    ],
                  ),
                ),
              ),
              Text(
                '${_thai(pct)}%',
                style: TextStyle(
                  fontSize: 12.5,
                  color: T.ash.withValues(alpha: 0.95),
                  shadows: const [
                    Shadow(color: Color(0xCC000000), blurRadius: 10),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
        ],
        Container(
          height: 7,
          decoration: BoxDecoration(
            color: T.gold.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: T.gold.withValues(alpha: 0.35)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: value.clamp(0.02, 1.0),
                child: const DecoratedBox(
                  decoration: BoxDecoration(gradient: T.giltGradient),
                ),
              ),
            ),
          ),
        ),
        if (showNumbers) ...[
          const SizedBox(height: 7),
          Text(
            '${fmtSize(e.bootBytesDone)} จาก ${fmtSize(e.bootBytesTotal)}',
            style: TextStyle(
              fontSize: 11.5,
              color: T.ash.withValues(alpha: 0.9),
              shadows: const [
                Shadow(color: Color(0xCC000000), blurRadius: 10),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static String _thai(int n) {
    const d = ['๐', '๑', '๒', '๓', '๔', '๕', '๖', '๗', '๘', '๙'];
    return n.toString().split('').map((c) => d[int.parse(c)]).join();
  }
}
