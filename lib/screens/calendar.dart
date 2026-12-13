// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/calendar.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  ปฏิทินไทย — รายปีแบบโปสเตอร์ · รายเดือนแบบตาราง · โน้ตของผู้ใช้
//
//  ═══ โครงหน้า ═══
//
//    รายปี  ๑๒ กรอบเดือน เรียงสองคอลัมน์ เลื่อนลง
//      └ กดกรอบ → MonthScreen (list ของเดือนนั้น) ← ปุ่มย้อนกลับมาที่รายปี
//            └ กดแถว → แผ่นลอยรายละเอียดวัน
//                  └ กดเขียนโน้ต → NoteEditorScreen
//    รายเดือน  ตารางเจ็ดช่องแบบเดิม กดช่อง → แผ่นลอยอันเดียวกัน
//
//  ★ เปิดหมวดนี้มาเจอรายเดือนของเดือนปัจจุบันเสมอ ★
//  ไม่ต้องจำแท็บล่าสุด และไม่ใช่รายปี
//  คนเปิดปฏิทินส่วนใหญ่อยากดูว่าเดือนนี้วันพระตรงไหน ไม่ได้มาดูทั้งปี
//
//  ═══ กฎที่พลาดง่ายที่สุด ═══
//
//  ★ ๑ · หน้ารายปีต้องกรองด้วย uposatha || major || มีโน้ต ★
//
//  กรองด้วย uposatha อย่างเดียวจะทำวันเข้าพรรษาหายไปทั้งวัน
//  เพราะวันเข้าพรรษาเป็นแรม ๑ ค่ำ ซึ่งไม่ใช่วันพระ
//  และวันธรรมดาที่ผู้ใช้ปักโน้ตไว้ก็ต้องโผล่ในกรอบเดือนด้วย
//
//  ★ ๒ · month เป็น 88 ได้ ★
//
//  ๘๘ คือเดือน ๘ หลังของปีอธิกมาส ไม่ใช่ค่าพัง
//  ปี ๒๕๖๙ เป็นปีอธิกมาส เดือน ๘ หลังคือ ๑๕ ก.ค. ถึง ๑๓ ส.ค. (๓๐ วัน)
//  ★ อย่าจำเป็น ๒๒ ก.ค. ★ นั่นคือวันพระวันแรกของเดือนนั้น ไม่ใช่วันแรกของเดือน
//
//  ★ ๓ · กรอบคู่เดียวกันต้องสูงเท่ากัน ★
//
//  เจ้าของเลือกทาง ก — ยืดให้เท่ากัน เว้นว่างข้างล่างของกรอบที่สั้นกว่า
//  ปี ๒๕๖๙ กรกฎาคมมี ๕ แถว สิงหาคมมี ๔ แถว ถ้าไม่ยืดจะเหลื่อมกันทั้งตาราง
//  ทำด้วย IntrinsicHeight + stretch ไม่ใช่ตั้งความสูงตายตัว
//  เพราะจำนวนแถวเปลี่ยนตามโน้ตที่ผู้ใช้ปัก
//
//  ★ ๔ · ห้ามเดาวันสำคัญจากชื่อไทย ★
//
//  วันพระธรรมดากับวันมาฆบูชาเป็น group: buddha เหมือนกันทั้งคู่
//  ต่างกันแค่ชื่อ ซึ่งเจ้าของแก้ฝั่งเซิร์ฟได้ตลอด ใช้ major กับ uposatha เท่านั้น
// ═══════════════════════════════════════════════════════════════

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../calendar.dart';
import '../notes.dart';
import '../notify.dart';
import '../prefs.dart';
import '../save_button.dart';
import '../sync.dart';
import '../theme.dart';
import 'settings.dart' show GoldSwitch;

// ══════════════════════════════════════════════════════════
//  จานสีสว่างของหมวดปฏิทิน
//
//  ★ ใช้เฉพาะไฟล์นี้ ★
//
//  เจ้าของสั่งว่าให้สว่างขึ้นแค่หน้าปฏิทินก่อน ยังไม่แตะทั้งแอป
//  จึงไม่เอาไปใส่ theme.dart เพราะที่นั่นกระทบทุกหน้าในครั้งเดียว
//
//  ★ ถ้าวันหนึ่งจะให้ทั้งแอปสว่าง ★
//  ย้ายค่าพวกนี้ไป theme.dart แล้วลบคลาสนี้ทิ้ง อย่าปล่อยให้มีสองที่
//
//  ═══ ทำไมต้องสว่างขนาดนี้ ═══
//
//  ผู้ใช้หลักของหมวดนี้คือคนที่เปิดดูว่าวันพระวันไหน ซึ่งอายุมาก
//  ของเดิมข้างขึ้นข้างแรมเป็นตัว ๘ px สี T.ash บนพื้นเกือบดำ — อ่านไม่ออก
// ══════════════════════════════════════════════════════════

class _C {
  /// พื้นกรอบเดือน
  static const boxBg = Color(0xFF2A2219);

  /// พื้นหัวกรอบเดือน
  static const boxHead = Color(0xFF3B301F);

  /// เส้นคั่นแถวในกรอบ
  static const boxLine = Color(0x4DDCAE4E);

  /// ขอบกรอบ
  static const boxEdge = Color(0x99DCAE4E);

  /// บรรทัดเด่น — ข้างขึ้นข้างแรม
  static const text = Color(0xFFFBF4E6);

  /// บรรทัดรอง — วันในสัปดาห์
  static const text2 = Color(0xFFE7D2A8);

  /// ชื่อเดือน
  static const head = Color(0xFFFFF0C4);

  /// ชื่อวันสำคัญ
  static const jadeLit = Color(0xFFAEDCBE);

  /// หัวคอลัมน์
  static const hdrLabel = Color(0xFFC6A465);

  /// ส่วนสว่างของพระจันทร์
  static const moonLit = Color(0xFFF3DC94);

  /// ขอบดวงจันทร์
  static const moonEdge = Color(0xFF8A6F3E);

  /// เส้นในตารางรายเดือน
  ///
  /// ★ ต้องเห็นชัด ★
  /// เริ่มไว้ที่ 0x38 (๒๒%) แล้วจางเกินไป ยกเป็น 0x8C (๕๕%)
  /// จุดประสงค์ของเส้นคือให้ไล่สายตาตามแถวและคอลัมน์ได้ ถ้าต้องเพ่งหาก็ไม่มีประโยชน์
  static const gridLine = Color(0x8CDCAE4E);

  /// เส้นคั่นหัวตารางกับคำอธิบาย — เข้มกว่าเส้นในตาราง
  static const gridEdge = Color(0xD9DCAE4E);

  /// ส้มของโน้ตและโคมจีน
  static const ember2 = Color(0xFFDC8560);

  /// ฟ้าของวันคริสต์มาส
  static const frost = Color(0xFF9FB8DC);

  /// พื้นหลังของหน้าที่ push เข้ามาในหมวดนี้
  ///
  /// ★ สว่างกว่า T.voidBg ของทั้งแอป ★
  /// T.voidBg เกือบดำสนิท ตัวหนังสือสีงาช้างบนพื้นนั้นยังอ่านยากสำหรับคนสายตาไม่ดี
  static const pageBg = Color(0xFF18120C);

  /// ม่านพื้นหลังของหน้าหลักในหมวด
  ///
  /// ═══ ทำไมต้องมีม่าน ═══
  ///
  /// หน้าหลักของหมวดนั่งอยู่บนพื้นหลังของเปลือกแอป ซึ่งมาจาก background.dart
  /// ไฟล์นี้แก้ตรงนั้นไม่ได้ และเจ้าของสั่งว่าให้สว่างแค่หมวดปฏิทิน
  /// จึงปูม่านไล่สีอุ่นทับไว้เฉพาะในหมวดนี้
  ///
  /// ★ ทึบไม่สุด ★
  /// เหลือ 4% ให้แสงของฉากหลังเดิมเรืองผ่านขึ้นมาบ้าง ไม่งั้นหมวดนี้จะดูหลุด
  /// ออกจากแอปไปเลย เหมือนเปิดคนละโปรแกรม
  static const veilTop = Color(0xF5241A10);
  static const veilBottom = Color(0xF5170F08);
}

// ══════════════════════════════════════════════════════════
//  รูปพระจันทร์ตามข้างขึ้นข้างแรม
//
//  ═══ วาดเอง ไม่ใช้อิโมจิ ═══
//
//  ★ อิโมจิ 🌕🌗 สีคงที่ แก้ไม่ได้ ★
//  จะเป็นสีเทาฟ้าอยู่กลางธีมทองตลอดไป และหน้าตาต่างกันทุกยี่ห้อเครื่อง
//
//  ★ อิโมจิมีแค่แปดเฟส แต่เราต้องการสามสิบ ★
//  วันพระสี่แบบใช้อิโมจิได้ แต่วันที่ผู้ใช้ปักโน้ตเป็นวันไหนก็ได้
//  เช่นขึ้น ๑๐ ค่ำ ซึ่งไม่มีในชุดอิโมจิ
//
//  ═══ สูตร ═══
//
//  ขึ้น d ค่ำ  → สว่าง d/15      สว่างด้านขวา
//  แรม d ค่ำ  → สว่าง 1 − d/15   สว่างด้านซ้าย
//
//  ★ ข้างขึ้นสว่างขวา ข้างแรมสว่างซ้าย ★
//  ตามที่เห็นจริงในซีกโลกเหนือซึ่งรวมประเทศไทย
//  วาดกลับด้านคนที่ดูท้องฟ้าเป็นจะรู้ทันที
//
//  เส้นแบ่งสว่างมืดเป็นครึ่งวงรี กึ่งแกนยาว r·(1−2k) เมื่อ k คือสัดส่วนสว่าง
//  k = 0.5 ได้ศูนย์ คือเส้นตรง = ครึ่งดวงพอดี
// ══════════════════════════════════════════════════════════

class MoonPhase extends StatelessWidget {
  final Lunar lunar;
  final double size;

  const MoonPhase({super.key, required this.lunar, this.size = 14});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _MoonPainter(waxing: lunar.waxing, day: lunar.day),
        ),
      );
}

class _MoonPainter extends CustomPainter {
  final bool waxing;
  final int day;

  _MoonPainter({required this.waxing, required this.day});

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 0.8;
    if (r <= 0) return;
    final c = Offset(size.width / 2, size.height / 2);

    // จานมืด
    canvas.drawCircle(c, r, Paint()..color = _C.boxHead);

    var k = waxing ? day / 15.0 : 1 - day / 15.0;
    k = k.clamp(0.0, 1.0);

    if (k >= 0.985) {
      // เต็มดวง — วาดวงกลมเลย ไม่ต้องง้อส่วนโค้ง
      canvas.drawCircle(c, r, Paint()..color = _C.moonLit);
    } else if (k > 0.015) {
      final a = r * (1 - 2 * k);

      final path = Path()
        ..moveTo(c.dx, c.dy - r)
        // ครึ่งวงกลมด้านสว่าง
        ..arcToPoint(Offset(c.dx, c.dy + r),
            radius: Radius.circular(r), clockwise: true)
        // เส้นแบ่งสว่างมืด — ครึ่งวงรี
        //
        // ★ กึ่งแกนศูนย์ทำให้ arcToPoint วาดเพี้ยน ★
        // บังคับขั้นต่ำไว้ ตามองไม่เห็นความต่างที่ 0.01
        ..arcToPoint(Offset(c.dx, c.dy - r),
            radius: Radius.elliptical(a.abs().clamp(0.01, r), r),
            clockwise: a > 0)
        ..close();

      canvas.save();
      // ข้างแรมสว่างซ้าย — พลิกกระจกรอบแกนกลางแนวตั้ง
      if (!waxing) {
        canvas.translate(size.width, 0);
        canvas.scale(-1, 1);
      }
      canvas.drawPath(path, Paint()..color = _C.moonLit);
      canvas.restore();
    }

    // ขอบ — วาดทีหลังเพื่อให้ทับรอยต่อของส่วนสว่าง
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = _C.moonEdge,
    );
  }

  // ★ ต้องมี covariant ★
  //
  // ของแม่คือ shouldRepaint(CustomPainter oldDelegate)
  // เขียนทับด้วยชนิดที่แคบกว่าโดยไม่บอก covariant = invalid override
  @override
  bool shouldRepaint(covariant _MoonPainter old) =>
      old.waxing != waxing || old.day != day;
}

// ══════════════════════════════════════════════════════════
//  ไอคอนบอกชนิดวันในตารางรายเดือน
//
//  ═══ ทำไมต้องเป็นรูป ไม่ใช่จุดสี ═══
//
//  ของเดิมเป็นจุดสีล้วน ทอง เขียว ส้ม ฟ้า — ไม่มีใครรู้ว่าสีไหนแปลว่าอะไร
//  ต้องจำเอาเอง ซึ่งไม่มีใครจำ
//
//  ★ ธง ดาว หมุด ใช้ของ Material ★ ไม่ต้องวาด
//  ★ ธรรมจักรกับโคมจีนไม่มีใน Material ★ จึงวาดเองสองตัวนี้
//  ★ ดวงจันทร์ใช้ MoonPhase ที่มีอยู่แล้ว ★ บอกข้างขึ้นข้างแรมไปในตัว
// ══════════════════════════════════════════════════════════

/// ธรรมจักร — วันสำคัญทางพุทธ
///
/// ★ เลือกตัวนี้แทนเงาพระพุทธรูป ★
///
/// ที่ขนาด ๑๒ px องค์พระย่อเหลือแค่ก้อนทึบ ดูไม่ออกว่าเป็นอะไร
/// ส่วนธรรมจักรยังเห็นซี่ล้อ และเป็นสัญลักษณ์ที่ปฏิทินวันพระตามร้านสังฆภัณฑ์ใช้กัน
///
/// เปลี่ยนเป็นดอกบัวหรืออย่างอื่นได้โดยแก้ที่คลาสนี้คลาสเดียว
class DharmaWheel extends StatelessWidget {
  final double size;
  final Color color;

  const DharmaWheel({super.key, this.size = 12, this.color = _C.head});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _WheelPainter(color)),
      );
}

class _WheelPainter extends CustomPainter {
  final Color color;
  _WheelPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 1;
    if (r <= 0) return;
    final c = Offset(size.width / 2, size.height / 2);

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.width * 0.1).clamp(1.0, 2.0)
      ..color = color;
    canvas.drawCircle(c, r, ring);

    // ซี่ล้อแปดซี่ — อริยมรรคมีองค์แปด
    final spoke = Paint()
      ..strokeWidth = (size.width * 0.055).clamp(0.7, 1.4)
      ..color = color;
    for (var i = 0; i < 8; i++) {
      final a = math.pi * i / 4;
      canvas.drawLine(
        c + Offset(math.cos(a), math.sin(a)) * (r * 0.22),
        c + Offset(math.cos(a), math.sin(a)) * (r * 0.86),
        spoke,
      );
    }

    canvas.drawCircle(c, r * 0.22, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) => old.color != color;
}

/// โคมจีน — วันไหว้จีน
///
/// Material ไม่มีโคมจีน ตัวที่ใกล้ที่สุดคือ Icons.light ซึ่งเป็นหลอดไฟ ไม่เหมือน
class ChineseLantern extends StatelessWidget {
  final double size;
  final Color color;

  const ChineseLantern({super.key, this.size = 12, this.color = _C.ember2});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _LanternPainter(color)),
      );
}

class _LanternPainter extends CustomPainter {
  final Color color;
  _LanternPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 1;
    if (r <= 0) return;
    final c = Offset(size.width / 2, size.height / 2);
    final p = Paint()..color = color;
    final line = Paint()
      ..strokeWidth = (size.width * 0.09).clamp(0.8, 1.6)
      ..color = color;

    // คานบน
    canvas.drawLine(c + Offset(-r * 0.42, -r * 0.82),
        c + Offset(r * 0.42, -r * 0.82), line);
    // ตัวโคม
    canvas.drawOval(
      Rect.fromCenter(
          center: c + Offset(0, r * 0.02),
          width: r * 1.44,
          height: r * 1.56),
      p,
    );
    // พู่ห้อย
    canvas.drawLine(c + Offset(0, r * 0.8), c + Offset(0, r), line);
  }

  @override
  bool shouldRepaint(covariant _LanternPainter old) => old.color != color;
}

/// ไอคอนบอกชนิดของวันหนึ่งวัน เรียงตามลำดับความสำคัญ
///
/// ★ ช่องในตารางใส่ได้สองรูป ★
/// กว้างราว ๔๕ px สองรูป ๆ ละ ๑๒ บวกช่องไฟ พอดี สามรูปเริ่มเบียด
List<Widget> dayIcons(CalendarDay day) {
  final out = <Widget>[];
  if (day.uposatha) out.add(MoonPhase(lunar: day.lunar, size: 13));
  if (day.major) out.add(const DharmaWheel(size: 12));
  for (final e in day.events) {
    if (out.length >= 2) break;
    switch (e.group) {
      case 'state':
        out.add(const Icon(Icons.flag, size: 12, color: _C.jadeLit));
      case 'chinese':
        out.add(const ChineseLantern(size: 12));
      case 'christian':
        out.add(const Icon(Icons.star, size: 12, color: _C.frost));
    }
  }
  return out.take(2).toList();
}

// ══════════════════════════════════════════════════════════
//  หน้าหลักของหมวด — อยู่ในเปลือก Shell ไม่มี Scaffold ของตัวเอง
// ══════════════════════════════════════════════════════════

class CalendarScreen extends StatefulWidget {
  final SyncEngine engine;
  final Prefs prefs;
  final NoteStore notes;
  final Notifier notifier;

  /// เปิดบทจากรายการที่ผูกไว้กับวัน
  final void Function(String itemId)? onOpenItem;

  const CalendarScreen({
    super.key,
    required this.engine,
    required this.prefs,
    required this.notes,
    required this.notifier,
    this.onOpenItem,
  });

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  /// 0 = รายเดือน (ตาราง) · 1 = รายปี
  ///
  /// ★ ตั้งต้นเป็นรายเดือนเสมอ ★ ไม่จำค่าล่าสุด
  int _view = 0;

  /// ปีที่ดูอยู่ในหน้ารายปี — เป็น ค.ศ. แปลงเป็น พ.ศ. ตอนแสดงเท่านั้น
  late int _year;

  /// เดือนที่ดูอยู่ในแท็บรายเดือน
  late DateTime _month;

  /// วันที่เลือกในแท็บรายเดือน
  String? _picked;

  /// เลื่อนมาที่เดือนปัจจุบันไปแล้วหรือยัง
  ///
  /// ★ ทำครั้งเดียวต่อการเข้าแท็บรายปีหนึ่งรอบ ★
  ///
  /// ถ้าเลื่อนทุกครั้งที่วาดใหม่ ผู้ใช้จะเลื่อนไปดูเดือนอื่นไม่ได้เลย
  /// เพราะพอ engine แจ้งเปลี่ยน หน้าก็จะกระโดดกลับมาเอง
  ///
  /// ★ ถูกรีเซ็ตทุกครั้งที่กดแท็บรายปี ★
  /// กดรายเดือนแล้วกดรายปีใหม่ ต้องโฟกัสเดือนปัจจุบันให้อีกรอบ
  /// ไม่ใช่ค้างอยู่ตรงที่เลื่อนทิ้งไว้เมื่อครู่
  bool _focused = false;

  final _nowKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = DateTime(now.year, now.month);
    _picked = _fmt(now);
  }

  String _fmt(DateTime d) => '${d.year}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  void _shiftMonth(int n) {
    setState(() {
      _month = DateTime(_month.year, _month.month + n);
      // เปลี่ยนเดือนแล้วทิ้งวันที่เลือกไว้ ไม่งั้นรายละเอียดของเดือนเก่าค้างอยู่
      _picked = null;
    });
  }

  void _shiftYear(int n, CalendarDoc cal) {
    final y = _year + n;
    if (!_yearInRange(y, cal)) return;
    setState(() {
      _year = y;
      // ปีอื่นไม่มีเดือนปัจจุบัน จึงเริ่มที่มกราคมแทน
      _focused = true;
    });
  }

  /// ปีนี้มีข้อมูลไหม — อ่านจาก from/to ที่เซิร์ฟส่งมา ไม่ฝังช่วงปีไว้ในแอป
  bool _yearInRange(int y, CalendarDoc cal) {
    final from = int.tryParse(cal.from.split('-').first) ?? y;
    final to = int.tryParse(cal.to.split('-').first) ?? y;
    return y >= from && y <= to;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.engine, widget.notes]),
      builder: (context, _) {
        final cal = widget.engine.calendar;

        if (cal == null) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                'ยังไม่มีข้อมูลปฏิทิน\nลองซิงก์เมื่อมีเน็ต',
                textAlign: TextAlign.center,
                style: TextStyle(color: _C.text2, fontSize: 15, height: 1.75),
              ),
            ),
          );
        }

        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_C.veilTop, _C.veilBottom],
            ),
          ),
          child: Column(
            children: [
              _segBar(),
              Expanded(
                child: _view == 1 ? _yearView(cal) : _monthView(cal),
              ),
            ],
          ),
        );
      },
    );
  }

  // ══════════════ แถบสลับมุมมอง ══════════════

  Widget _segBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
      child: Row(
        children: [
          _segItem('รายเดือน', 0),
          _segItem('รายปี', 1),
          // ── ปุ่มตั้งค่าแจ้งเตือน ──
          //
          // ★ ย้ายมาจากหน้าตั้งค่าแล้ว ★ เจ้าของสั่งว่าต้องอยู่ในหมวดนี้
          // อย่าเติมกลับเข้าไปใน settings.dart อีก
          IconButton(
            onPressed: () => showNotifySheet(
              context,
              prefs: widget.prefs,
              notifier: widget.notifier,
            ),
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            padding: EdgeInsets.zero,
            icon: Icon(
              widget.prefs.anyNotifyOn
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_none,
              size: 25,
              color: widget.prefs.anyNotifyOn ? _C.head : _C.hdrLabel,
            ),
          ),
        ],
      ),
    );
  }

  Widget _segItem(String label, int v) {
    final on = _view == v;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() {
          // เข้าแท็บรายปีทีไร ต้องโฟกัสเดือนปัจจุบันใหม่ทุกครั้ง
          if (v == 1 && _view != 1) _focused = false;
          _view = v;
        }),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // เส้นทองเหนือป้าย — สำนวนเดียวกับแถบล่างของแอป
              Container(
                width: 22,
                height: 1,
                margin: const EdgeInsets.only(bottom: 6),
                decoration: on
                    ? BoxDecoration(
                        color: T.gold,
                        boxShadow: [
                          BoxShadow(
                            color: T.gold.withValues(alpha: 0.7),
                            blurRadius: 8,
                          ),
                        ],
                      )
                    : null,
              ),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  color: on ? _C.head : _C.text2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════
  //  รายปี — ๑๒ กรอบเดือน
  // ══════════════════════════════════════════════════════════

  Widget _yearView(CalendarDoc cal) {
    final now = DateTime.now();
    final thisYear = _year == now.year;

    // เลื่อนมาที่เดือนปัจจุบันทันทีที่วาดเสร็จ
    //
    // ★ ไม่มีอนิเมชัน ★
    // ถ้าให้ไหลลงมาให้ดู จะเสียเวลาราวครึ่งวินาทีทุกครั้งที่เข้าหน้านี้
    if (thisYear && !_focused) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _focused) return;
        final ctx = _nowKey.currentContext;
        if (ctx == null) return;
        _focused = true;
        // 0.32 = วางไว้ค่อนบน จะได้เห็นเดือนที่แล้วกับเดือนหน้าด้วย
        Scrollable.ensureVisible(ctx,
            alignment: 0.32, duration: Duration.zero);
      });
    }

    final rows = <Widget>[];
    for (var i = 1; i <= 12; i += 2) {
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: IntrinsicHeight(
          child: Row(
            // ★ ทาง ก ที่เจ้าของเลือก ★
            // กรอบคู่เดียวกันสูงเท่ากัน กรอบที่สั้นกว่าเว้นว่างข้างล่าง
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _monthBox(cal, i, thisYear, now.month)),
              const SizedBox(width: 7),
              Expanded(child: _monthBox(cal, i + 1, thisYear, now.month)),
            ],
          ),
        ),
      ));
    }

    // ★ ต้องเป็น SingleChildScrollView ไม่ใช่ ListView ★
    //
    // ListView วางเฉพาะลูกที่อยู่ในจอ กรอบธันวาคมซึ่งอยู่ล่างสุดจึงยังไม่ถูกสร้าง
    // _nowKey.currentContext เลยเป็น null ตลอด แล้ว ensureVisible ไม่เคยได้ทำงาน
    // ผลคือเปิดมาค้างอยู่ที่มกราคมทุกครั้ง
    //
    // ๑๒ กรอบไม่เยอะพอจะต้องวางแบบขี้เกียจ วางทีเดียวหมดแล้วเลื่อนได้จริง
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _yearBar(cal),
          _legend(),
          ...rows,
        ],
      ),
    );
  }

  Widget _yearBar(CalendarDoc cal) {
    var upo = 0, major = 0;
    for (final d in cal.days) {
      if (!d.date.startsWith('$_year-')) continue;
      if (d.uposatha) upo++;
      if (d.major) major++;
    }
    final notes = widget.notes.countInYear(_year);

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          _arrow(Icons.chevron_left, _yearInRange(_year - 1, cal)
              ? () => _shiftYear(-1, cal)
              : null),
          Expanded(
            child: Column(
              children: [
                Text(
                  thaiNum(_year + 543),
                  style: const TextStyle(
                      fontFamily: T.serif, fontSize: 20, color: _C.head),
                ),
                const SizedBox(height: 2),
                Text(
                  'วันพระ ${thaiNum(upo)} · วันสำคัญ ${thaiNum(major)}'
                  '${notes == 0 ? '' : ' · โน้ต ${thaiNum(notes)}'}',
                  style: const TextStyle(fontSize: 11.5, color: _C.text2),
                ),

              ],
            ),
          ),
          _arrow(Icons.chevron_right, _yearInRange(_year + 1, cal)
              ? () => _shiftYear(1, cal)
              : null),
        ],
      ),
    );
  }

  Widget _legend() {
    Widget item(Color c, String label, {bool glow = false}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c,
                  boxShadow: glow
                      ? [BoxShadow(color: c.withValues(alpha: 0.8), blurRadius: 6)]
                      : null,
                ),
              ),
              const SizedBox(width: 5),
              Text(label,
                  style: const TextStyle(fontSize: 11, color: _C.text2)),
            ],
          ),
        );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.only(top: 6, bottom: 9),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _C.boxLine)),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        runSpacing: 5,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                MoonPhase(
                    lunar: Lunar(waxing: true, day: 15, month: 1), size: 11),
                SizedBox(width: 5),
                Text('เต็มดวง',
                    style: TextStyle(fontSize: 11, color: _C.text2)),
              ],
            ),
          ),
          item(const Color(0xFFEFC878), 'วันพระ'),
          item(const Color(0xFFFFF0C4), 'วันสำคัญ', glow: true),
          item(const Color(0xFF8FBBA0), 'ไม่ใช่วันพระ'),
          item(const Color(0xFFDC8560), 'โน้ต'),
        ],
      ),
    );
  }

  /// หนึ่งกรอบเดือนในหน้ารายปี
  Widget _monthBox(CalendarDoc cal, int m, bool thisYear, int nowMonth) {
    final rows = yearRowsOf(cal, widget.notes, _year, m);
    final isNow = thisYear && m == nowMonth;

    return Container(
      key: isNow ? _nowKey : null,
      decoration: BoxDecoration(
        color: _C.boxBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isNow ? T.goldLit : _C.boxEdge,
          width: isNow ? 1.5 : 1,
        ),
        boxShadow: isNow
            ? [
                BoxShadow(
                  color: T.goldLit.withValues(alpha: 0.3),
                  blurRadius: 18,
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => MonthScreen(
              engine: widget.engine,
              prefs: widget.prefs,
              notes: widget.notes,
              notifier: widget.notifier,
              year: _year,
              month: m,
              onOpenItem: widget.onOpenItem,
            ),
          )),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── หัวกรอบ ──
              //
              // ★ เดือนปัจจุบันต้องมีป้ายข้อความด้วย ★
              // ใช้สีอย่างเดียวคนตาบอดสีแยกไม่ออก
              Container(
                padding: const EdgeInsets.symmetric(vertical: 7),
                color: isNow
                    ? T.gold.withValues(alpha: 0.28)
                    : _C.boxHead,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Text(
                      monthName(m),
                      style: TextStyle(
                        fontFamily: T.serif,
                        fontSize: 14,
                        color: isNow ? _C.head : const Color(0xFFF8E3AE),
                      ),
                    ),
                    if (isNow)
                      Positioned(
                        right: 5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: T.goldLit,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'เดือนนี้',
                            style: TextStyle(
                                fontSize: 9,
                                letterSpacing: 0.4,
                                color: Color(0xFF241A08)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // ── หัวคอลัมน์ ──
              //
              // ★ ต้องมี ★
              //
              // เลขในวงกลมลอยอยู่เฉย ๆ ไม่มีใครรู้ว่าคือวันที่หรือเลขอะไร
              // ความกว้าง 28 ต้องตรงกับความกว้างของ _bubble เป๊ะ
              // ไม่งั้นหัวคอลัมน์จะไม่อยู่ตรงกับเลขข้างล่าง
              Container(
                padding: const EdgeInsets.fromLTRB(7, 4, 7, 4),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: _C.boxLine)),
                ),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 28,
                      child: Text(
                        'วันที่',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 0.4,
                            color: _C.hdrLabel),
                      ),
                    ),
                    const SizedBox(width: 7),
                    const Expanded(
                      child: Text(
                        'ดวงจันทร์ · ข้างขึ้น–ข้างแรม',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 0.3,
                            color: _C.hdrLabel),
                      ),
                    ),
                  ],
                ),
              ),

              if (rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('—',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: T.goldDim)),
                )
              else
                for (var i = 0; i < rows.length; i++)
                  _boxRow(rows[i], first: i == 0),
            ],
          ),
        ),
      ),
    );
  }

  /// หนึ่งแถวในกรอบเดือน
  ///
  /// ═══ ลำดับบรรทัด ═══
  ///
  /// ★ ข้างขึ้นข้างแรมอยู่บน วันในสัปดาห์อยู่ล่าง ★
  ///
  /// โปสเตอร์กระดาษเรียงกลับกัน แต่ลอกมาตรง ๆ แล้วอ่านไม่รู้เรื่อง
  /// เพราะวันพระห่างกัน ๗ หรือ ๘ วัน ห่าง ๗ คือวันในสัปดาห์เดิมเป๊ะ
  /// วันในสัปดาห์จึงซ้ำเป็นคู่เสมอ ทุกเดือน ทุกปี — พุธ พุธ พฤหัส พฤหัส
  ///
  /// เอาบรรทัดที่ซ้ำไปไว้บนสุดและตัวใหญ่ กวาดตาลงมาแล้วไม่ได้ข้อมูลอะไรเลย
  /// บรรทัดที่ต่างกันจริงคือ ขึ้น ๘ · ขึ้น ๑๕ · แรม ๘ · แรม ๑๔ ต่างหาก
  Widget _boxRow(CalendarDay day, {required bool first}) {
    final n = day.parsed?.day ?? 0;
    final pins = widget.notes.countOn(day.date);
    final name = buddhaName(day);

    return Container(
      padding: const EdgeInsets.fromLTRB(7, 7, 7, 7),
      decoration: first
          ? null
          : const BoxDecoration(
              border: Border(top: BorderSide(color: _C.boxLine)),
            ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _bubble(day, n, pins),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ★ รูปพระจันทร์นำหน้า ไม่ใช่แทนข้อความ ★
                //
                // แทนข้อความไปเลยจะดูไม่ออกว่ากี่ค่ำ
                // ขึ้น ๑๔ กับ ขึ้น ๑๕ รูปแทบเหมือนกัน คนที่นับค่ำเป็นจะหงุดหงิด
                //
                // กรอบกว้างแค่ครึ่งจอ บรรทัดยาวอย่าง "ขึ้น ๑๕ เดือน ๘ หลัง"
                // จะตกลงไปสองบรรทัด ซึ่งยอมได้ เกิดแค่เดือนที่มีเดือน ๘ หลัง
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: MoonPhase(lunar: day.lunar, size: 14),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        lunarShortText(day.lunar),
                        style: const TextStyle(
                            fontSize: 13, height: 1.4, color: _C.text),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  weekdayName(day.parsed),
                  style: const TextStyle(
                      fontSize: 11.5, height: 1.45, color: _C.text2),
                ),
                if (name != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      name,
                      style: const TextStyle(
                          fontSize: 11, height: 1.45, color: _C.jadeLit),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// วงกลมเลขวัน — สีขอบบอกชนิดวัน จุดส้มบอกว่ามีโน้ต
  ///
  /// ★ ความกว้าง 28 ต้องตรงกับหัวคอลัมน์ "วันที่" ★ แก้ที่หนึ่งต้องแก้อีกที่
  Widget _bubble(CalendarDay day, int n, int pins) {
    final c = dayColor(day);
    final major = day.major && day.uposatha;

    return SizedBox(
      width: 28,
      height: 28,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: c, width: 1.5),
              color: major ? T.goldLit.withValues(alpha: 0.18) : null,
              boxShadow: major
                  ? [
                      BoxShadow(
                        color: T.goldLit.withValues(alpha: 0.5),
                        blurRadius: 8,
                      ),
                    ]
                  : null,
            ),
            child: Text(
              '$n',
              style: TextStyle(
                  fontFamily: T.serif, fontSize: 14.5, color: c, height: 1),
            ),
          ),
          if (pins > 0)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: T.ember,
                  border: Border.all(color: _C.boxBg, width: 1),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _arrow(IconData icon, VoidCallback? onTap) => IconButton(
        onPressed: onTap,
        constraints: const BoxConstraints(minWidth: 46, minHeight: 46),
        icon: Icon(icon,
            size: 28,
            color: onTap == null ? T.goldDim : _C.head),
      );

  // ══════════════════════════════════════════════════════════
  //  รายเดือน — ตารางเจ็ดช่อง
  // ══════════════════════════════════════════════════════════

  Widget _monthView(CalendarDoc cal) {
    final days = cal.month(_month.year, _month.month);

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _gridBar(days),
        _grid(cal, days),
      ],
    );
  }

  Widget _gridBar(List<CalendarDay> days) {
    // เดือนสากลหนึ่งเดือนคาบเดือนจันทรคติได้สองเดือน
    final lunar = <String>{};
    for (final d in days) {
      lunar.add('เดือน ${thaiNum(d.lunar.displayMonth)}'
          '${d.lunar.isLeapMonth ? ' หลัง' : ''}');
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
      child: Row(
        children: [
          _arrow(Icons.chevron_left, () => _shiftMonth(-1)),
          Expanded(
            child: Column(
              children: [
                Text(
                  '${monthName(_month.month)} ${thaiNum(_month.year + 543)}',
                  style: const TextStyle(
                      fontFamily: T.serif, fontSize: 20, color: _C.head),
                ),
                if (lunar.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(lunar.join(' · '),
                      style: const TextStyle(
                          fontSize: 12, color: _C.text2)),
                ],
              ],
            ),
          ),
          _arrow(Icons.chevron_right, () => _shiftMonth(1)),
        ],
      ),
    );
  }

  Widget _grid(CalendarDoc cal, List<CalendarDay> days) {
    if (days.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Text('ไม่มีข้อมูลเดือนนี้',
              style: TextStyle(color: _C.text2, fontSize: 14)),
        ),
      );
    }

    // ช่องว่างก่อนวันที่ 1 — weekday ของ Dart คือ 1=จันทร์ 7=อาทิตย์
    // ตารางเริ่มวันอาทิตย์ จึงต้องแปลง
    final first = DateTime(_month.year, _month.month, 1);
    final lead = first.weekday % 7;
    final today = _fmt(DateTime.now());

    // ★ ตารางนั่งบนแผ่นสว่าง ★
    // ของเดิมช่องทั้งเจ็ดลอยอยู่บนพื้นเกือบดำ เส้นขอบวันนี้แทบไม่เห็น
    //
    // ★ เส้นเต็มตาราง ★
    // ของเดิมไม่มีเส้นเลย มีแต่ช่องไฟ ไล่สายตาตามแถวหรือตามคอลัมน์ไม่ได้
    // ทุกช่องจึงมีขอบขวากับขอบล่าง ขอบซ้ายบนมาจากกรอบใหญ่
    // ★ ช่องว่างหัวท้ายเดือนต้องมีขอบด้วย ★ ไม่งั้นตารางจะแหว่ง
    final cells = <Widget>[];
    for (var i = 0; i < lead; i++) {
      cells.add(const _EmptyCell());
    }
    for (final d in days) {
      cells.add(_cell(cal, d, isToday: d.date == today));
    }
    while (cells.length % 7 != 0) {
      cells.add(const _EmptyCell());
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      padding: const EdgeInsets.fromLTRB(7, 8, 7, 9),
      decoration: BoxDecoration(
        color: _C.boxBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _C.boxEdge),
      ),
      child: Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: _C.gridEdge)),
            ),
            child: Row(
              children: [
                for (final n in const ['อา', 'จ', 'อ', 'พ', 'พฤ', 'ศ', 'ส'])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text(n,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 12.5, color: _C.hdrLabel)),
                    ),
                  ),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              border: Border(
                left: BorderSide(color: _C.gridEdge, width: 1.2),
                top: BorderSide(color: _C.gridEdge, width: 1.2),
              ),
            ),
            child: GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 7,
              childAspectRatio: 0.74,
              children: cells,
            ),
          ),
          _gridLegend(),
        ],
      ),
    );
  }

  /// คำอธิบายสัญลักษณ์ใต้ตาราง
  ///
  /// ★ แสดงครบทั้งหกชนิดเสมอ ★
  /// ไม่ใช่เฉพาะชนิดที่มีในเดือนนั้น ถ้าซ่อนไปมาผู้ใช้จะจำไม่ได้ว่ารูปไหนแปลว่าอะไร
  ///
  /// สองคอลัมน์สามแถว — เรียงแถวเดียวจะล้นเป็นสี่บรรทัด
  Widget _gridLegend() {
    Widget row(Widget icon, String label) => Row(
          children: [
            SizedBox(width: 16, child: Center(child: icon)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(label,
                  style: const TextStyle(fontSize: 11.5, color: _C.text2)),
            ),
          ],
        );

    const pairs = 3;
    final items = <Widget>[
      row(const MoonPhase(
          lunar: Lunar(waxing: true, day: 8, month: 1), size: 14), 'วันพระ'),
      row(const DharmaWheel(size: 13), 'วันสำคัญทางพุทธ'),
      row(const Icon(Icons.flag, size: 13, color: _C.jadeLit), 'วันหยุดราชการ'),
      row(const ChineseLantern(size: 13), 'วันไหว้จีน'),
      row(const Icon(Icons.star, size: 13, color: _C.frost), 'วันคริสต์มาส'),
      row(const Icon(Icons.push_pin, size: 13, color: _C.ember2), 'โน้ตของฉัน'),
    ];

    return Container(
      margin: const EdgeInsets.only(top: 9),
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 2),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _C.gridEdge)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < pairs; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i == pairs - 1 ? 0 : 7),
              child: Row(
                children: [
                  Expanded(child: items[i * 2]),
                  const SizedBox(width: 10),
                  Expanded(child: items[i * 2 + 1]),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// หนึ่งช่องวันในตาราง
  ///
  /// ═══ ลำดับในช่อง ═══
  ///
  ///   [ไอคอนชนิดวัน]   ← ไม่เกินสองรูป · หมุดโน้ตอยู่มุมขวาบนแยกต่างหาก
  ///        7
  ///     แรม ๑๓
  ///
  /// ★ ตัวหนังสือห้ามชนขอบ ★
  /// ของเดิมไม่มีระยะขอบเลย "ขึ้น ๑๕" เบียดจนติดเส้น
  /// ใส่ระยะขอบ ๓ px และลดขนาดลงหนึ่งขั้น พร้อมสั่งไม่ให้ตัดบรรทัด
  Widget _cell(CalendarDoc cal, CalendarDay day, {required bool isToday}) {
    final selected = _picked == day.date;
    final n = day.parsed?.day ?? 0;
    final pins = widget.notes.countOn(day.date);
    final icons = dayIcons(day);

    return GestureDetector(
      onTap: () {
        setState(() => _picked = day.date);
        showDaySheet(
          context,
          cal: cal,
          day: day,
          prefs: widget.prefs,
          notes: widget.notes,
          onOpenItem: widget.onOpenItem,
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: selected ? T.goldLit : Colors.transparent,
          border: const Border(
            right: BorderSide(color: _C.gridLine),
            bottom: BorderSide(color: _C.gridLine),
          ),
        ),
        child: Stack(
          children: [
            // ขอบ "วันนี้" วาดซ้อนด้านใน ไม่ไปแทนที่เส้นตาราง
            if (isToday && !selected)
              Positioned.fill(
                child: Container(
                  margin: const EdgeInsets.all(1.5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: T.goldLit, width: 1.5),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    height: 14,
                    child: icons.isEmpty
                        ? null
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < icons.length; i++) ...[
                                if (i > 0) const SizedBox(width: 3),
                                icons[i],
                              ],
                            ],
                          ),
                  ),
                  const SizedBox(height: 1),
                  Text('$n',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 15.5,
                        height: 1.1,
                        color: selected ? const Color(0xFF241A08) : _C.text,
                      )),
                  Text(
                    day.lunar.short,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: 9.5,
                      height: 1.15,
                      color: selected
                          ? const Color(0xCC241A08)
                          : _C.text2,
                    ),
                  ),
                ],
              ),
            ),
            // หมุดโน้ต — มุมขวาบน ไม่แย่งที่กับไอคอนชนิดวัน
            if (pins > 0)
              Positioned(
                top: 2,
                right: 2,
                child: Icon(Icons.push_pin,
                    size: 11,
                    color: selected
                        ? const Color(0xFF241A08)
                        : _C.ember2),
              ),
          ],
        ),
      ),
    );
  }
}

/// ช่องว่างหัวท้ายเดือน — ต้องมีเส้นเหมือนช่องจริง ไม่งั้นตารางแหว่ง
class _EmptyCell extends StatelessWidget {
  const _EmptyCell();

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          border: Border(
            right: BorderSide(color: _C.gridLine),
            bottom: BorderSide(color: _C.gridLine),
          ),
        ),
      );
}

// ══════════════════════════════════════════════════════════
//  เดือนที่ซูมเข้าไป — list ของเดือนนั้น
//
//  ★ เป็นหน้าที่ push เข้ามา ★
//  เจ้าของสั่งว่ากดย้อนกลับต้องกลับมาหน้ารายปี
//  ถ้าทำเป็นสลับ state ในหน้าเดิม ปุ่มย้อนกลับของเปลือกจะพาออกจากหมวดไปเลย
// ══════════════════════════════════════════════════════════

class MonthScreen extends StatelessWidget {
  final SyncEngine engine;
  final Prefs prefs;
  final NoteStore notes;
  final Notifier notifier;
  final int year;
  final int month;
  final void Function(String itemId)? onOpenItem;

  const MonthScreen({
    super.key,
    required this.engine,
    required this.prefs,
    required this.notes,
    required this.notifier,
    required this.year,
    required this.month,
    this.onOpenItem,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([engine, notes]),
      builder: (context, _) {
        final cal = engine.calendar;
        final rows =
            cal == null ? <CalendarDay>[] : yearRowsOf(cal, notes, year, month);

        var upo = 0, major = 0, pins = 0;
        for (final d in rows) {
          if (d.uposatha) upo++;
          if (d.major) major++;
          pins += notes.countOn(d.date);
        }

        return Scaffold(
          backgroundColor: _C.pageBg,
          appBar: AppBar(
            backgroundColor: _C.pageBg,
            elevation: 0,
            iconTheme: const IconThemeData(color: T.gold),
            title: Text(
              '${monthName(month)} ${thaiNum(year + 543)}',
              style: const TextStyle(
                  color: _C.head, fontSize: 20, fontFamily: T.serif),
            ),
            actions: [
              IconButton(
                onPressed: () => showNotifySheet(context,
                    prefs: prefs, notifier: notifier),
                icon: Icon(
                  prefs.anyNotifyOn
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_none,
                  size: 24,
                  color: prefs.anyNotifyOn ? T.gold : T.goldDim,
                ),
              ),
            ],
          ),
          body: cal == null
              ? const Center(
                  child: Text('ยังไม่มีข้อมูลปฏิทิน',
                      style: TextStyle(color: _C.text2, fontSize: 15)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        'วันพระ ${thaiNum(upo)} · วันสำคัญ ${thaiNum(major)}'
                        '${pins == 0 ? '' : ' · โน้ต ${thaiNum(pins)}'}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12, color: _C.text2),
                      ),
                    ),
                    if (rows.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Text('ไม่มีวันพระหรือวันสำคัญในเดือนนี้',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: _C.text2, fontSize: 14)),
                      )
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: _C.boxBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _C.boxEdge),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            for (var i = 0; i < rows.length; i++)
                              _row(context, cal, rows[i], first: i == 0),
                          ],
                        ),
                      ),
                  ],
                ),
        );
      },
    );
  }

  Widget _row(BuildContext context, CalendarDoc cal, CalendarDay day,
      {required bool first}) {
    final n = day.parsed?.day ?? 0;
    final pins = notes.countOn(day.date);
    final name = buddhaName(day);
    final others =
        day.events.where((e) => e.group != 'buddha').length;
    final c = dayColor(day);

    final (tag, tagColor) = switch ((day.uposatha, day.major)) {
      (true, true) => ('★ วันพระ · วันสำคัญ', T.goldLit),
      (false, true) => ('◆ วันสำคัญ · ไม่ใช่วันพระ', T.jade),
      (true, false) => ('● วันพระ', T.gold),
      _ => ('◇ วันธรรมดา', T.ember),
    };

    return Material(
      color: day.major && day.uposatha
          ? T.goldLit.withValues(alpha: 0.12)
          : Colors.transparent,
      child: InkWell(
        onTap: () => showDaySheet(
          context,
          cal: cal,
          day: day,
          prefs: prefs,
          notes: notes,
          onOpenItem: onOpenItem,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(9, 9, 9, 9),
          decoration: first
              ? null
              : const BoxDecoration(
                  border: Border(top: BorderSide(color: _C.boxLine)),
                ),
          // ★ ต้องมี IntrinsicHeight ครอบ ★
          //
          // แถบสีซ้ายใช้ CrossAxisAlignment.stretch เพื่อให้สูงเท่าแถว
          // แต่ stretch ต้องการความสูงที่มีขอบ ส่วนลูกของ ListView แนวตั้ง
          // ได้ความสูงแบบไม่มีขอบ แถวจึงพยายามสูงอนันต์
          // แล้วโยน RenderBox was not laid out ทั้งหน้าเป็นจอดำ
          child: IntrinsicHeight(
            child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 3,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: c,
                  borderRadius: BorderRadius.circular(2),
                  boxShadow: day.major && day.uposatha
                      ? [
                          BoxShadow(
                              color: c.withValues(alpha: 0.7), blurRadius: 6)
                        ]
                      : null,
                ),
              ),
              SizedBox(
                width: 24,
                child: Text(
                  '$n',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontFamily: T.serif, fontSize: 19, color: c),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tag,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                            color: tagColor)),
                    const SizedBox(height: 3),
                    // ★ ข้างขึ้นข้างแรมอยู่บน วันในสัปดาห์อยู่ล่าง ★
                    // เหตุผลเดียวกับกรอบเดือนในหน้ารายปี ดูคอมเมนต์ที่ _boxRow
                    // ★ ที่นี่กว้างพอ จึงใช้ lunar.text เต็ม มีคำว่า "ค่ำ" ★
                    Row(
                      children: [
                        MoonPhase(lunar: day.lunar, size: 17),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(day.lunar.text,
                              style: const TextStyle(
                                  fontSize: 13.5, height: 1.4, color: _C.text)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(weekdayName(day.parsed),
                        style: const TextStyle(
                            fontSize: 13.5, color: _C.text2)),
                    if (name != null || others > 0 || pins > 0) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 5,
                        runSpacing: 3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (name != null)
                            Text(name,
                                style: const TextStyle(
                                    fontSize: 12, color: _C.head)),
                          if (others > 0)
                            _chip('+${thaiNum(others)}',
                                const Color(0xFFEFC878)),
                          if (pins > 0)
                            _chip('📌 ${thaiNum(pins)}',
                                const Color(0xFFDC8560), fill: true),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 18, color: T.goldDim),
            ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(String s, Color c, {bool fill = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: c.withValues(alpha: 0.45)),
          color: fill ? c.withValues(alpha: 0.1) : null,
        ),
        child: Text(s, style: TextStyle(fontSize: 10, color: c)),
      );
}

// ══════════════════════════════════════════════════════════
//  แผ่นลอยรายละเอียดวัน
// ══════════════════════════════════════════════════════════

void showDaySheet(
  BuildContext context, {
  required CalendarDoc cal,
  required CalendarDay day,
  required Prefs prefs,
  required NoteStore notes,
  void Function(String itemId)? onOpenItem,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => _DaySheet(
      cal: cal,
      day: day,
      prefs: prefs,
      notes: notes,
      onOpenItem: onOpenItem,
    ),
  );
}

class _DaySheet extends StatelessWidget {
  final CalendarDoc cal;
  final CalendarDay day;
  final Prefs prefs;
  final NoteStore notes;
  final void Function(String itemId)? onOpenItem;

  const _DaySheet({
    required this.cal,
    required this.day,
    required this.prefs,
    required this.notes,
    this.onOpenItem,
  });

  @override
  Widget build(BuildContext context) {
    final d = day.parsed;

    return ListenableBuilder(
      listenable: notes,
      builder: (context, _) {
        final mine = notes.notesOn(day.date);

        return Container(
          margin: const EdgeInsets.all(10),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          decoration: BoxDecoration(
            color: _C.boxBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _C.boxEdge),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 3,
                margin: const EdgeInsets.only(top: 7),
                decoration: BoxDecoration(
                  color: T.goldDeep,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // ── หัวแผ่น ──
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(13, 11, 13, 9),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: _C.boxLine)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d == null
                          ? day.date
                          : '${d.day} ${monthName(d.month)} ${thaiNum(d.year + 543)}',
                      style: const TextStyle(
                          fontFamily: T.serif, fontSize: 19, color: _C.head),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        MoonPhase(lunar: day.lunar, size: 19),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                              '${weekdayName(d)} · ${day.lunar.text}',
                              style: const TextStyle(
                                  fontSize: 12.5, color: _C.text2)),
                        ),
                      ],
                    ),
                    if (day.uposatha || day.major) ...[
                      const SizedBox(height: 5),
                      Text(
                        day.uposatha && day.major
                            ? '★ วันพระ · วันสำคัญ'
                            : day.major
                                ? '◆ วันสำคัญ · ไม่ใช่วันพระ'
                                : '● วันพระ',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: day.major && !day.uposatha
                              ? const Color(0xFF8FBBA0)
                              : _C.head,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              Flexible(
                child: ListView(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  children: [
                    _label('เหตุการณ์',
                        day.events.isEmpty
                            ? null
                            : '${thaiNum(day.events.length)} รายการ'),
                    if (day.events.isEmpty)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(13, 0, 13, 4),
                        child: Text('ไม่มีเหตุการณ์ในวันนี้',
                            style: TextStyle(fontSize: 12, color: _C.text2)),
                      )
                    else
                      for (final e in day.events)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(13, 4, 13, 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 5,
                                height: 5,
                                margin: const EdgeInsets.only(top: 5),
                                decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: groupColor(e.group)),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(e.title,
                                    style: const TextStyle(
                                        fontSize: 14, color: _C.text)),
                              ),
                              Text(groupName(e.group),
                                  style: const TextStyle(
                                      fontSize: 10, color: _C.hdrLabel)),
                            ],
                          ),
                        ),

                    // ── โน้ตของผู้ใช้ ──
                    _label('โน้ตของฉัน',
                        mine.isEmpty
                            ? null
                            : '${thaiNum(mine.length)} รายการ'),
                    for (final n in mine)
                      _noteRow(context, n),
                    if (mine.isEmpty)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(13, 0, 13, 4),
                        child: Text('ยังไม่ได้ปักโน้ตไว้',
                            style: TextStyle(fontSize: 12, color: _C.text2)),
                      ),

                    Padding(
                      padding: const EdgeInsets.fromLTRB(13, 11, 13, 13),
                      child: Material(
                        color: T.gold.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(9),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(9),
                          onTap: () => _openEditor(context, null),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: T.hairLit),
                            ),
                            child: const Text('+ เขียนโน้ต',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 14.5, color: _C.head)),
                          ),
                        ),
                      ),
                    ),

                    // ── บทที่ผูกไว้กับวัน ──
                    //
                    // ★ จำนวนไม่เท่ากันในแต่ละวัน ★
                    // วันพระธรรมดาอาจได้ ๒ บท วันมาฆบูชาอาจได้ ๖ บท
                    // เพราะเซิร์ฟผูกบทกับกฎ วันที่เข้าหลายกฎจึงได้ของรวมกัน
                    if (day.practice.isNotEmpty) ...[
                      _label('บทสำหรับวันนี้', null),
                      for (final p in day.practice)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(13, 0, 13, 6),
                          child: GestureDetector(
                            onTap: () {
                              Navigator.of(context).pop();
                              onOpenItem?.call(p.id);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 12),
                              decoration: BoxDecoration(
                                color: T.gold.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: _C.boxEdge),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.play_arrow,
                                      size: 20, color: _C.head),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(p.title,
                                            style: const TextStyle(
                                                fontSize: 15, color: _C.text)),
                                        const SizedBox(height: 2),
                                        Text(kindName(p.kind),
                                            style: const TextStyle(
                                                fontSize: 11.5,
                                                color: _C.hdrLabel)),
                                      ],
                                    ),
                                  ),
                                  SaveButton(
                                      prefs: prefs, itemId: p.id, size: 20),
                                ],
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _label(String s, String? trailing) => Padding(
        padding: const EdgeInsets.fromLTRB(13, 11, 13, 5),
        child: Row(
          children: [
            Expanded(
              child: Text(s,
                  style: const TextStyle(
                      fontSize: 10.5, letterSpacing: 1.4, color: _C.hdrLabel)),
            ),
            if (trailing != null)
              Text(trailing,
                  style: const TextStyle(fontSize: 10.5, color: _C.text2)),
          ],
        ),
      );

  Widget _noteRow(BuildContext context, DayNote n) => InkWell(
        onTap: () => _openEditor(context, n),
        child: Container(
          padding: const EdgeInsets.fromLTRB(13, 7, 13, 7),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: _C.boxLine)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('📌', style: TextStyle(fontSize: 12)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(n.text,
                        style: const TextStyle(
                            fontSize: 13.5, height: 1.55, color: _C.text)),
                    const SizedBox(height: 2),
                    Text(leadText(n.leadDays),
                        style: const TextStyle(
                            fontSize: 10.5, color: Color(0xFFDC8560))),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 15, color: T.goldDeep),
            ],
          ),
        ),
      );

  void _openEditor(BuildContext context, DayNote? note) {
    // ★ จับ Navigator ไว้ก่อน pop ★
    // หลัง pop แล้ว context ของแผ่นลอยถูกถอดออกจากต้นไม้
    // เรียก Navigator.of(context) ตอนนั้นจะโยนทันที
    final nav = Navigator.of(context);
    nav.pop();
    nav.push(MaterialPageRoute(
      builder: (_) => NoteEditorScreen(
        notes: notes,
        date: day.date,
        subtitle: '${buddhaName(day) ?? weekdayName(day.parsed)}'
            ' · ${day.lunar.text}',
        lunar: day.lunar,
        note: note,
      ),
    ));
  }
}

// ══════════════════════════════════════════════════════════
//  ตัวเขียนโน้ต
// ══════════════════════════════════════════════════════════

class NoteEditorScreen extends StatefulWidget {
  final NoteStore notes;
  final String date;
  final String subtitle;

  /// ข้างขึ้นข้างแรมของวันนั้น — ใช้วาดดวงจันทร์ไว้ข้างคำบรรยาย
  final Lunar? lunar;

  /// null = เขียนใหม่
  final DayNote? note;

  const NoteEditorScreen({
    super.key,
    required this.notes,
    required this.date,
    required this.subtitle,
    this.lunar,
    this.note,
  });

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  late final TextEditingController _ctl;
  late int _lead;

  /// กรอกจำนวนวันเอง — null คือยังไม่ได้ใช้ช่องนี้
  int? _custom;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _ctl = TextEditingController(text: widget.note?.text ?? '');
    _lead = widget.note?.leadDays ?? kNoteNoLead;
    // ค่าที่ไม่อยู่ในปุ่มสำเร็จรูป แปลว่าผู้ใช้เคยกรอกเอง
    if (!kNoteLeadChoices.contains(_lead)) _custom = _lead;
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _ctl.text.trim();
    if (text.isEmpty || _saving) return;

    setState(() => _saving = true);
    try {
      await widget.notes.save(
        id: widget.note?.id,
        date: widget.date,
        text: text,
        leadDays: _lead,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('บันทึกโน้ตไม่สำเร็จ: $e',
              style: const TextStyle(fontSize: 14.5, color: _C.text)),
          backgroundColor: _C.boxBg,
        ),
      );
    }
  }

  Future<void> _delete() async {
    final note = widget.note;
    if (note == null) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _C.boxBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: _C.boxEdge),
        ),
        title: const Text('ลบโน้ตนี้',
            style: TextStyle(fontSize: 18.5, color: _C.head)),
        content: const Text('ลบแล้วเอากลับไม่ได้',
            style: TextStyle(fontSize: 14.5, color: _C.text2)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('ยกเลิก',
                style: TextStyle(fontSize: 15.5, color: _C.text2)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('ลบ',
                style: TextStyle(fontSize: 15.5, color: Color(0xFFF0B494))),
          ),
        ],
      ),
    );

    if (ok != true) return;
    await widget.notes.remove(note.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final d = DateTime.tryParse(widget.date);

    return Scaffold(
      backgroundColor: _C.pageBg,
      appBar: AppBar(
        backgroundColor: _C.pageBg,
        elevation: 0,
        iconTheme: const IconThemeData(color: T.goldLit, size: 26),
        title: Text(widget.note == null ? 'เขียนโน้ต' : 'แก้โน้ต',
            style: const TextStyle(
                color: _C.head, fontSize: 20, fontFamily: T.serif)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
        children: [
          Text(
            d == null
                ? widget.date
                : '${d.day} ${monthName(d.month)} ${thaiNum(d.year + 543)}',
            style: const TextStyle(
                fontFamily: T.serif, fontSize: 21, color: _C.head),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              if (widget.lunar != null) ...[
                MoonPhase(lunar: widget.lunar!, size: 18),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(widget.subtitle,
                    style: const TextStyle(
                        fontSize: 13.5, height: 1.5, color: _C.text2)),
              ),
            ],
          ),

          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: _C.boxBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _C.boxEdge),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: TextField(
              controller: _ctl,
              autofocus: widget.note == null,
              maxLines: null,
              minLines: 5,
              style: const TextStyle(
                  fontSize: 16.5, height: 1.65, color: _C.text),
              cursorColor: T.goldLit,
              decoration: const InputDecoration(
                border: InputBorder.none,
                hintText: 'เขียนสิ่งที่ต้องจำสำหรับวันนี้',
                hintStyle: TextStyle(fontSize: 15.5, color: _C.hdrLabel),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),

          const SizedBox(height: 18),
          const Text('เตือนล่วงหน้า',
              style: TextStyle(
                  fontSize: 12.5, letterSpacing: 1.2, color: _C.hdrLabel)),
          const SizedBox(height: 9),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final v in kNoteLeadChoices)
                _chip(leadChipText(v), _lead == v, () {
                  setState(() {
                    _lead = v;
                    _custom = null;
                  });
                }),
              _chip(
                _custom == null
                    ? 'กำหนดเอง'
                    : '${thaiNum(_custom!)} วัน',
                _custom != null,
                _pickCustom,
              ),
            ],
          ),

          const SizedBox(height: 16),
          const Divider(color: _C.boxLine, height: 1),
          const SizedBox(height: 12),
          const Text(
            'เวลาที่เตือนล่วงหน้าใช้เวลาเดียวกับที่ตั้งไว้ในปุ่มกระดิ่ง\n'
            'และวันจริงจะเตือนอีกครั้งที่ ๐๐:๐๑ เสมอ แม้เลือก "ไม่เตือน"',
            style: TextStyle(fontSize: 12.5, height: 1.85, color: _C.text2),
          ),

          const SizedBox(height: 22),
          Row(
            children: [
              if (widget.note != null) ...[
                Expanded(
                  child: _btn('ลบ', T.ember, _delete, fill: false),
                ),
                const SizedBox(width: 9),
              ],
              Expanded(
                child: _btn(
                  _saving ? 'กำลังบันทึก' : 'บันทึก',
                  T.goldLit,
                  _ctl.text.trim().isEmpty || _saving ? null : _save,
                  fill: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// กรอกจำนวนวันเอง
  ///
  /// ★ ใช้ตัวแปรธรรมดา ไม่ใช่ TextEditingController ★
  ///
  /// เคยค้างทั้งแอปมาแล้วตอนทำกล่องตั้งชื่อหมวดในคลังของฉัน
  /// เพราะ dispose() ตัวคุมทันทีหลัง await showDialog ขณะกล่องยังเล่นอนิเมชันปิด
  Future<void> _pickCustom() async {
    var typed = _custom?.toString() ?? '';

    final n = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _C.boxBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: _C.boxEdge),
        ),
        title: const Text('เตือนล่วงหน้ากี่วัน',
            style: TextStyle(fontSize: 18.5, color: _C.head)),
        content: TextField(
          autofocus: true,
          keyboardType: TextInputType.number,
          style: const TextStyle(fontSize: 18, color: _C.text),
          cursorColor: T.goldLit,
          decoration: const InputDecoration(
            hintText: 'เช่น 14',
            hintStyle: TextStyle(fontSize: 17, color: _C.hdrLabel),
            enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: _C.boxEdge)),
            focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: T.goldLit, width: 1.5)),
          ),
          onChanged: (v) => typed = v,
          onSubmitted: (v) =>
              Navigator.of(ctx).pop(int.tryParse(v.trim())),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('ยกเลิก',
                style: TextStyle(fontSize: 15.5, color: _C.text2)),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(ctx).pop(int.tryParse(typed.trim())),
            child: const Text('ตกลง',
                style: TextStyle(fontSize: 15.5, color: _C.head)),
          ),
        ],
      ),
    );

    if (!mounted || n == null) return;
    // ๐ หรือติดลบไม่มีความหมาย และเกินหนึ่งปีก็เลยขอบปฏิทินที่โหลดมา
    if (n < 1 || n > 365) return;
    setState(() {
      _custom = n;
      _lead = n;
    });
  }

  Widget _chip(String label, bool on, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: on ? const Color(0xFFDC8560) : _C.boxEdge,
                width: on ? 1.5 : 1),
            color: on
                ? T.ember.withValues(alpha: 0.22)
                : _C.boxBg,
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 14.5,
                  color: on ? const Color(0xFFF0B494) : _C.text2)),
        ),
      );

  Widget _btn(String label, Color c, VoidCallback? onTap,
          {required bool fill}) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: onTap == null
                    ? _C.boxEdge
                    : c.withValues(alpha: fill ? 0.9 : 0.6),
                width: 1.5),
            color: onTap == null
                ? _C.boxBg
                : (fill
                    ? T.gold.withValues(alpha: 0.22)
                    : T.ember.withValues(alpha: 0.12)),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w600,
                color: onTap == null ? _C.hdrLabel : c),
          ),
        ),
      );
}

// ══════════════════════════════════════════════════════════
//  แผงตั้งค่าแจ้งเตือน
//
//  ★ ย้ายมาจาก lib/screens/settings.dart แล้ว ★
//  เจ้าของสั่งว่าแผงนี้ต้องอยู่ในหมวดปฏิทิน ไม่ใช่หน้าตั้งค่า
//  อย่าเติมกลับเข้าไปในหน้าตั้งค่าอีก
//
//  ★ สวิตช์พวกนี้คุมเฉพาะวันที่เซิร์ฟส่งมา ★
//  โน้ตที่ผู้ใช้ปักเองเตือนเสมอ ไม่ขึ้นกับสวิตช์พวกนี้
// ══════════════════════════════════════════════════════════

void showNotifySheet(
  BuildContext context, {
  required Prefs prefs,
  required Notifier notifier,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => _NotifySheet(prefs: prefs, notifier: notifier),
  );
}

class _NotifySheet extends StatelessWidget {
  final Prefs prefs;
  final Notifier notifier;

  const _NotifySheet({required this.prefs, required this.notifier});

  /// เปิดสวิตช์ — ขอสิทธิ์ก่อนถ้ายังไม่เคยเปิดเลย
  ///
  /// ★ ปฏิเสธสิทธิ์แล้วสวิตช์ต้องไม่ติด ★
  /// การแสดงว่าเปิดอยู่ทั้งที่ระบบไม่ยอมส่ง ทำให้ผู้ใช้รอเตือนที่ไม่มีวันมา
  Future<void> _toggle(
    BuildContext context, {
    bool? uposatha,
    bool? buddhist,
    bool? state,
    bool? chinese,
    bool? christian,
  }) async {
    final turningOn = (uposatha ?? false) ||
        (buddhist ?? false) ||
        (state ?? false) ||
        (chinese ?? false) ||
        (christian ?? false);

    if (turningOn && !prefs.anyNotifyOn) {
      final ok = await notifier.requestPermission();
      if (!ok) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('ต้องอนุญาตแจ้งเตือนในหน้าตั้งค่าของเครื่องก่อน',
                  style: TextStyle(fontSize: 14.5, color: _C.text)),
              backgroundColor: _C.boxBg,
            ),
          );
        }
        return;
      }
    }

    prefs.setNotify(
      uposatha: uposatha,
      buddhist: buddhist,
      state: state,
      chinese: chinese,
      christian: christian,
    );
  }

  Future<void> _pickTime(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: prefs.notifyMinute ~/ 60,
        minute: prefs.notifyMinute % 60,
      ),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: T.goldLit,
            surface: _C.boxBg,
            onPrimary: Color(0xFF241A08),
          ),
        ),
        child: child!,
      ),
    );

    if (picked != null) {
      prefs.setNotify(minute: picked.hour * 60 + picked.minute);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: prefs,
      builder: (context, _) => Container(
        margin: const EdgeInsets.all(10),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.82,
        ),
        decoration: BoxDecoration(
          color: _C.boxBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _C.boxEdge),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 18),
          children: [
            Center(
              child: Container(
                width: 30,
                height: 3,
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  color: T.goldDeep,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SectionLabel('แจ้งเตือน'),
            _row('วันพระ', prefs.notifyUposatha,
                () => _toggle(context, uposatha: !prefs.notifyUposatha)),
            _row('วันสำคัญทางพุทธ', prefs.notifyBuddhist,
                () => _toggle(context, buddhist: !prefs.notifyBuddhist)),
            _row('วันหยุดราชการ', prefs.notifyState,
                () => _toggle(context, state: !prefs.notifyState)),
            _row('วันไหว้จีน', prefs.notifyChinese,
                () => _toggle(context, chinese: !prefs.notifyChinese)),
            _row('วันคริสต์มาส', prefs.notifyChristian,
                () => _toggle(context, christian: !prefs.notifyChristian)),
            if (prefs.anyNotifyOn)
              InkWell(
                onTap: () => _pickTime(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: _C.boxLine)),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('เวลาเตือน',
                            style: TextStyle(fontSize: 16.5, color: _C.text)),
                      ),
                      Text(timeText(prefs.notifyMinute),
                          style: const TextStyle(
                              fontSize: 15, color: _C.text2)),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right,
                          size: 16, color: T.goldDeep),
                    ],
                  ),
                ),
              ),
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'เตือนจากปฏิทินที่เก็บไว้ในเครื่อง ไม่ต้องใช้เน็ต\n'
                'เทศกาลที่ยาวหลายวัน เช่นกินเจ จะเตือนเฉพาะวันแรก\n'
                'สวิตช์พวกนี้ไม่เกี่ยวกับโน้ตที่คุณปักเอง โน้ตเตือนเสมอ',
                style:
                    TextStyle(fontSize: 12.5, color: _C.text2, height: 1.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, bool on, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: _C.boxLine)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(label,
                    style: const TextStyle(fontSize: 16.5, color: _C.text)),
              ),
              GoldSwitch(on: on),
            ],
          ),
        ),
      );
}

// ══════════════════════════════════════════════════════════
//  ตัวช่วยที่ใช้ร่วมกันทั้งไฟล์
// ══════════════════════════════════════════════════════════

/// แถวที่ต้องโผล่ในกรอบเดือนของหน้ารายปี
///
/// ★ uposatha || major || มีโน้ต ★
///
/// กรองด้วย uposatha อย่างเดียวจะทำวันเข้าพรรษาหายทั้งวัน
/// และวันธรรมดาที่ผู้ใช้ปักโน้ตไว้ก็ต้องโผล่ด้วย เจ้าของสั่งไว้
List<CalendarDay> yearRowsOf(
    CalendarDoc cal, NoteStore notes, int year, int month) {
  final prefix = '$year-${month.toString().padLeft(2, '0')}-';
  final out = cal.days
      .where((d) =>
          d.date.startsWith(prefix) &&
          (d.uposatha || d.major || notes.hasNote(d.date)))
      .toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  return out;
}

/// สีประจำวันหนึ่งวัน — ★ ดูจาก major กับ uposatha ห้ามเทียบชื่อ ★
///
/// ★ สว่างกว่าโทนเดิมของแอปหนึ่งขั้น ★
/// T.gold กับ T.jade เข้มเกินไปบนพื้นกรอบที่สว่างขึ้นแล้ว
Color dayColor(CalendarDay day) {
  if (day.major && !day.uposatha) return const Color(0xFF8FBBA0);
  if (day.major) return const Color(0xFFFFF0C4);
  if (day.uposatha) return const Color(0xFFEFC878);
  return const Color(0xFFDC8560);
}

/// ข้างขึ้นข้างแรมแบบสั้น — ★ ไม่มีคำว่า "ค่ำ" ★
///
/// ใช้เฉพาะกรอบเดือนในหน้ารายปี ซึ่งกว้างแค่ครึ่งจอ
/// "ขึ้น ๑๕ ค่ำ เดือน ๘ หลัง" ที่ขนาด ๑๓ px ตกไปสองบรรทัด กรอบสูงขึ้นทั้งตาราง
/// ตัดคำเดียวแล้วอยู่บรรทัดเดียวได้ โดยความหมายไม่เสีย
///
/// ★ หน้าเดือนกับแผ่นลอยยังใช้ lunar.text เต็ม ★ ที่นั่นกว้างพอ
String lunarShortText(Lunar l) {
  final mo = thaiNum(l.displayMonth) + (l.isLeapMonth ? ' หลัง' : '');
  return '${l.waxing ? 'ขึ้น' : 'แรม'} ${thaiNum(l.day)} เดือน $mo';
}

/// ชื่อวันสำคัญทางพุทธของวันนั้น — คืน null ถ้าเป็นวันพระธรรมดา
///
/// ★ ตัดสินด้วย major ไม่ใช่ด้วยชื่อ ★
///
/// วันพระธรรมดาก็มี buddha event ชื่อ "วันพระ ขึ้น ๘ ค่ำ เดือน ๒"
/// ถ้าเอามาแสดงจะซ้ำกับบรรทัดข้างขึ้นข้างแรมที่อยู่เหนือมันพอดี
String? buddhaName(CalendarDay day) {
  if (!day.major) return null;
  for (final e in day.events) {
    if (e.group == 'buddha') return e.title;
  }
  return null;
}

/// สีตามกลุ่ม — ★ ดูจาก group ไม่ใช่จากชื่อ ★
Color groupColor(String group) => switch (group) {
      'buddha' => T.gold,
      'state' => T.jade,
      'chinese' => T.ember,
      'christian' => const Color(0xFF7E9BC2),
      _ => _C.text2,
    };

String groupName(String group) => switch (group) {
      'buddha' => 'พุทธ',
      'state' => 'ราชการ',
      'chinese' => 'จีน',
      'christian' => 'คริสต์',
      _ => '',
    };

String kindName(String kind) => switch (kind) {
      'chant' => 'บทสวดมนต์',
      'mantra' => 'คลังบทสวดและคาถา',
      'meditation' => 'วิปัสสนา',
      'routine' => 'กิจกรรมทางศาสนา',
      _ => '',
    };

String monthName(int m) => const [
      '',
      'มกราคม',
      'กุมภาพันธ์',
      'มีนาคม',
      'เมษายน',
      'พฤษภาคม',
      'มิถุนายน',
      'กรกฎาคม',
      'สิงหาคม',
      'กันยายน',
      'ตุลาคม',
      'พฤศจิกายน',
      'ธันวาคม',
    ][m.clamp(0, 12)];

/// ชื่อวันในสัปดาห์ — weekday ของ Dart คือ 1=จันทร์ 7=อาทิตย์
String weekdayName(DateTime? d) {
  if (d == null) return '';
  return const [
    '',
    'วันจันทร์',
    'วันอังคาร',
    'วันพุธ',
    'วันพฤหัสบดี',
    'วันศุกร์',
    'วันเสาร์',
    'วันอาทิตย์',
  ][d.weekday];
}

String leadChipText(int v) =>
    v == kNoteNoLead ? 'ไม่เตือน' : '${thaiNum(v)} วัน';

String leadText(int v) =>
    v == kNoteNoLead ? 'เตือนวันจริง ๐๐:๐๑' : 'เตือนล่วงหน้า ${thaiNum(v)} วัน';

String timeText(int minute) =>
    '${thaiNum(minute ~/ 60)}:${thaiNum(minute % 60).padLeft(2, '๐')}';

String thaiNum(int n) {
  const d = ['๐', '๑', '๒', '๓', '๔', '๕', '๖', '๗', '๘', '๙'];
  return n.toString().split('').map((c) => d[int.parse(c)]).join();
}
