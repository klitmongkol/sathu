// ═══════════════════════════════════════════════════════════════
//  PATH: lib/main.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  โครงสามชั้นที่แยกกัน
//    หน้าเปิดแอป — เห็นครั้งแรกครั้งเดียว
//    footer      — ที่อยู่ระดับแอป 5 ช่อง หน้าหลักอยู่ตรงกลาง
//    ตะแกรง      — ประตูเข้าหมวดเนื้อหา เพิ่มได้ไม่จำกัด
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

import 'background.dart';
import 'prefs.dart';
import 'screens/home.dart';
import 'screens/pages.dart';
import 'screens/settings.dart';
import 'screens/splash.dart';
import 'sync.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SathuApp());
}

class SathuApp extends StatefulWidget {
  const SathuApp({super.key});

  @override
  State<SathuApp> createState() => _SathuAppState();
}

class _SathuAppState extends State<SathuApp> {
  final engine = SyncEngine();
  final prefs = Prefs();

  bool _booted = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    prefs.load().then((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'สาธุ',
      debugShowCheckedModeBanner: false,
      theme: T.theme(),
      home: !_ready
          ? const Scaffold(body: SizedBox.shrink())
          : _booted
              ? Shell(engine: engine, prefs: prefs)
              : SplashScreen(
                  engine: engine,
                  prefs: prefs,
                  onDone: () => setState(() => _booted = true),
                ),
    );
  }
}

// ══════════════ เปลือกหลัก ══════════════

class Shell extends StatefulWidget {
  final SyncEngine engine;
  final Prefs prefs;

  const Shell({super.key, required this.engine, required this.prefs});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  /// 0 วันนี้ · 1 ว่าง · 2 หน้าหลัก · 3 บันทึก · 4 ตั้งค่า
  int _tab = 2;

  /// หมวดที่กำลังเปิดอยู่ — null คือหน้าหลัก
  KindTile? _openKind;

  bool _showDownloads = false;

  void _go(int i) {
    setState(() {
      _tab = i;
      _openKind = null;
      _showDownloads = false;
    });
  }

  String get _title {
    if (_showDownloads) return 'กำลังโหลด';
    if (_openKind != null) return _openKind!.label;
    return switch (_tab) {
      0 => 'วันนี้',
      3 => 'บันทึก',
      4 => 'ตั้งค่า',
      _ => 'สาธุ',
    };
  }

  bool get _canGoBack => _showDownloads || _openKind != null;

  Widget _page() {
    if (_showDownloads) return DownloadsScreen(engine: widget.engine);
    if (_openKind != null) {
      return CategoryScreen(engine: widget.engine, tile: _openKind!);
    }
    return switch (_tab) {
      0 => const _TodayPlaceholder(),
      3 => SavedScreen(engine: widget.engine),
      4 => SettingsScreen(
          prefs: widget.prefs,
          engine: widget.engine,
          onOpenDownloads: () => setState(() => _showDownloads = true),
        ),
      _ => HomeScreen(
          engine: widget.engine,
          onOpenKind: (t) => setState(() => _openKind = t),
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    // หน้าที่มีตัวอักษรเยอะ ให้เอฟเฟกต์เบาลงอัตโนมัติ
    final contentScreen = _openKind != null || _showDownloads || _tab != 2;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AmbientBackground(
        prefs: widget.prefs,
        contentScreen: contentScreen,
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            _topBar(),
            Expanded(child: _page()),
          ]),
        ),
      ),
      bottomNavigationBar: _footer(),
    );
  }

  Widget _topBar() {
    return ListenableBuilder(
      listenable: widget.engine,
      builder: (context, _) {
        final pending = widget.engine.pending.length;

        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          child: Row(children: [
            if (_canGoBack)
              GestureDetector(
                onTap: () => setState(() {
                  _showDownloads = false;
                  _openKind = null;
                }),
                child: const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Text('‹', style: TextStyle(fontSize: 22, color: T.ash)),
                ),
              )
            else ...[
              const Sigil(size: 26),
              const SizedBox(width: 9),
            ],
            if (_canGoBack)
              Text(_title,
                  style: const TextStyle(fontFamily: T.serif, fontSize: 17))
            else
              GiltText(_title, size: 17, spacing: 1),
            const Spacer(),

            // ไอคอนกำลังโหลด — ไม่มีอะไรโหลดก็ซ่อนไปเลย
            // คนที่ไม่สนใจจะไม่เห็นมันตลอดชีวิตการใช้งาน
            if (pending > 0 && !_showDownloads)
              GestureDetector(
                onTap: () => setState(() => _showDownloads = true),
                child: Stack(clipBehavior: Clip.none, children: [
                  const Padding(
                    padding: EdgeInsets.all(3),
                    child: Text('↓',
                        style: TextStyle(fontSize: 17, color: T.gold)),
                  ),
                  Positioned(
                    top: -3,
                    right: -6,
                    child: Gilt(
                      radius: 8,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 1),
                      child: Text('$pending',
                          style: const TextStyle(
                              fontSize: 8.5,
                              color: Color(0xFF241A08),
                              fontWeight: FontWeight.w600)),
                    ),
                  ),
                ]),
              ),
          ]),
        );
      },
    );
  }

  // ══ footer 5 ช่อง · หน้าหลักตรงกลาง · ฟอนต์ใหญ่ ══
  Widget _footer() {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xF0100C08),
        border: Border(top: BorderSide(color: T.hair)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Stack(clipBehavior: Clip.none, children: [
            Row(children: [
              _tabItem(0, '☀', 'วันนี้'),
              const Expanded(child: SizedBox()), // ช่องว่าง — เติมทีหลัง
              const Expanded(child: SizedBox()), // ที่ของปุ่มกลาง
              _tabItem(3, '♡', 'บันทึก'),
              _tabItem(4, '⚙', 'ตั้งค่า'),
            ]),

            // ปุ่มกลาง — วงกลมทองยกขึ้น
            // นิ้วโป้งเอื้อมง่ายที่สุด และเป็นจุดกลับบ้านเสมอ
            Positioned(
              left: 0,
              right: 0,
              top: -24,
              child: Center(
                child: GestureDetector(
                  onTap: () => _go(2),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: T.giltGradient,
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: const Color(0xFF100C08), width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: T.gold
                                .withValues(alpha: _tab == 2 ? 0.5 : 0.34),
                            blurRadius: _tab == 2 ? 32 : 22,
                          ),
                          BoxShadow(
                              color: Colors.black.withValues(alpha: 0.55),
                              blurRadius: 14,
                              offset: const Offset(0, 4)),
                        ],
                      ),
                      child: const Text('๛',
                          style: TextStyle(
                              fontSize: 22,
                              color: Color(0xFF2A1F0C),
                              fontFamily: T.serif,
                              height: 1)),
                    ),
                    const SizedBox(height: 4),
                    Text('หน้าหลัก',
                        style: TextStyle(
                            fontSize: 11.5,
                            color: _tab == 2 ? T.goldLit : T.ash)),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _tabItem(int index, String glyph, String label) {
    final on = _tab == index && _openKind == null && !_showDownloads;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _go(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (on)
              Container(
                width: 22,
                height: 1,
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  color: T.gold,
                  boxShadow: [
                    BoxShadow(
                        color: T.gold.withValues(alpha: 0.7), blurRadius: 8),
                  ],
                ),
              )
            else
              const SizedBox(height: 7),
            Text(glyph,
                style: TextStyle(
                    fontSize: 18,
                    height: 1,
                    color: on ? T.goldLit : T.ash.withValues(alpha: 0.75))),
            const SizedBox(height: 3),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 11.5, color: on ? T.goldLit : T.ash)),
          ],
        ),
      ),
    );
  }
}

/// แท็บ "วันนี้" ยังไม่มีของจริง — ต้องรอระบบกิจวัตรกับการเตือนความจำ
class _TodayPlaceholder extends StatelessWidget {
  const _TodayPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(34),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('☀',
              style: TextStyle(
                  fontSize: 34, color: T.ash.withValues(alpha: 0.55))),
          const SizedBox(height: 14),
          const Text('กิจวัตรประจำวัน',
              style: TextStyle(fontFamily: T.serif, fontSize: 17)),
          const SizedBox(height: 8),
          const Text(
            'ตั้งชุดบทสวดที่ทำทุกวัน แล้วกดเข้ามาสวดต่อได้เลย\nกำลังพัฒนา',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: T.ash, height: 1.9),
          ),
        ]),
      ),
    );
  }
}
