// ═══════════════════════════════════════════════════════════════
//  PATH: lib/scripture_paper.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  พื้นผิวใบลานเก่า สำหรับหน้ากิจกรรมทางศาสนา
//
//  ทุกอย่างวาดด้วยโค้ด ไม่ใช้ไฟล์ภาพ
//  ข้อดีคือคมทุกความละเอียดหน้าจอ ไม่กินพื้นที่ APK
//  และแต่ละหน้าได้คราบไม่ซ้ำกันเพราะสุ่มจากหมายเลขหน้า
//
//  ★ ห้ามวาดใหม่ทุกเฟรม ★
//  พื้นผิวนี้แพงมาก ต้องอยู่ใน RepaintBoundary เสมอ
//  และตอนม้วนกระดาษให้ใช้ภาพที่จับไว้แล้ว ไม่ใช่วาดสด
// ═══════════════════════════════════════════════════════════════

import 'dart:math';

import 'package:flutter/material.dart';

class ScripturePaper extends CustomPainter {
  /// เลขหน้า — ใช้เป็นเมล็ดสุ่ม หน้าเดียวกันได้คราบเดิมเสมอ
  final int seed;

  /// ความเก่า 0–1 · คราบ รูหนอน และความหม่นของทองขึ้นกับค่านี้
  final double age;

  /// ด้านหลังกระดาษ — ไม่มีลวดลาย ไม่มีตัวหนังสือ
  final bool back;

  const ScripturePaper({
    required this.seed,
    this.age = 1.0,
    this.back = false,
  });

  double _rnd(double s) {
    final x = sin(s * 9301 + 49297) * 233280;
    return x - x.floorToDouble();
  }

  /// ระบบพิกัดที่ลายทั้งหมดถูกออกแบบไว้
  ///
  /// ค่าคงที่ทุกตัวในไฟล์นี้ — ความหนากรอบ ขนาดกนก ระยะขอบ —
  /// คิดจากผืนกว้างเท่านี้ ถ้าวาดลงพื้นที่จริงตรง ๆ โดยไม่ปรับสเกล
  /// ลายจะใหญ่เกินตัวตามอัตราส่วนความกว้างที่ต่างกัน
  static const _designWidth = 640.0;

  @override
  void paint(Canvas canvas, Size size) {
    // ย่อทั้งผืนให้เข้ากับพื้นที่จริง แล้ววาดในระบบพิกัดที่ออกแบบไว้
    final scale = size.width / _designWidth;
    canvas.save();
    canvas.scale(scale);

    final w = _designWidth;
    final h = size.height / scale;
    final sd = seed * 137.0 + 7;
    final rect = Rect.fromLTWH(0, 0, w, h);

    // ── เนื้อกระดาษ ──
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: back
              ? const [Color(0xFF241A10), Color(0xFF1C140C), Color(0xFF221A11)]
              : const [Color(0xFF3A2A17), Color(0xFF4A3720), Color(0xFF332514)],
        ).createShader(rect),
    );

    // ── คราบด่าง ──
    // มีทั้งจุดเข้มและจุดซีด กระจายไม่สม่ำเสมอ
    // นี่คือสิ่งที่ทำให้กระดาษดูมีประวัติ ไม่ใช่แค่สีน้ำตาล
    for (var i = 0; i < 26; i++) {
      final cx = _rnd(sd + i) * w;
      final cy = _rnd(sd + i * 3) * h;
      final r = (60 + _rnd(sd + i * 7) * 200) * (w / 640);
      final dark = _rnd(sd + i * 11) > 0.5;
      canvas.drawCircle(
        Offset(cx, cy),
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              dark
                  ? Color.fromRGBO(52, 34, 14, 0.30 * age)
                  : Color.fromRGBO(150, 116, 66, 0.16 * age),
              const Color(0x00000000),
            ],
          ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r)),
      );
    }

    // ── เส้นใยตามขวาง ──
    final fibre = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Color.fromRGBO(72, 52, 28, 0.5 * age);
    for (var i = 0; i < 60; i++) {
      final y = _rnd(sd + i * 17) * h;
      canvas.drawPath(
        Path()
          ..moveTo(0, y)
          ..cubicTo(w * 0.3, y + _rnd(sd + i) * 8 - 4, w * 0.7,
              y + _rnd(sd + i * 2) * 8 - 4, w, y + _rnd(sd + i * 5) * 6 - 3),
        fibre,
      );
    }

    // ── รอยพับ ──
    // สันพับสึกจนสีจางกว่าพื้น ขนาบด้วยเงาสองข้าง
    for (var i = 0; i < 3; i++) {
      final cx = w * (0.22 + i * 0.28) + _rnd(sd + i * 23) * (40 * w / 640);
      final band = Rect.fromLTWH(cx - 18, 0, 36, h);
      canvas.drawRect(
        band,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              const Color(0x00000000),
              Color.fromRGBO(28, 18, 8, 0.34 * age),
              Color.fromRGBO(168, 138, 86, 0.16 * age),
              Color.fromRGBO(28, 18, 8, 0.30 * age),
              const Color(0x00000000),
            ],
            stops: const [0, 0.42, 0.5, 0.58, 1],
          ).createShader(band),
      );
    }

    if (!back) {
      // ── มืดที่ขอบ สว่างกลางหน้า ──
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -0.12),
            radius: 0.9,
            colors: [
              const Color(0x00000000),
              // เดิม 0.8 ที่ความเก่าสูงสุด ซึ่งกลืนเนื้อกระดาษจนเกือบดำ
              // ลดลงให้ยังเห็นสีน้ำตาลของใบลาน
              Color.fromRGBO(10, 6, 2, 0.34 + 0.16 * age),
            ],
          ).createShader(rect),
      );
      _frame(canvas, Size(w, h));
    }

    // ── รูหนอนกินกระดาษ ──
    // ขอบฟุ้งเพราะเนื้อรอบรูเปื่อยก่อนจะทะลุ
    final holes = (7 * age).round();
    for (var i = 0; i < holes; i++) {
      final hx = 40 + _rnd(sd + i * 31) * (w - 80);
      final hy = 60 + _rnd(sd + i * 53) * (h - 120);
      final hr = (2 + _rnd(sd + i * 13) * 5) * 2.4;
      canvas.drawCircle(
        Offset(hx, hy),
        hr,
        Paint()
          ..shader = RadialGradient(
            colors: const [
              Color(0xEB060402),
              Color(0x991E140A),
              Color(0x00000000),
            ],
            stops: const [0, 0.5, 1],
          ).createShader(Rect.fromCircle(center: Offset(hx, hy), radius: hr)),
      );
    }

    // ── ขอบซีด ──
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.fromRGBO(18, 10, 3, 0.44 * age),
            const Color(0x00000000),
            const Color(0x00000000),
            Color.fromRGBO(18, 10, 3, 0.44 * age),
          ],
          stops: const [0, 0.08, 0.92, 1],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Color.fromRGBO(18, 10, 3, 0.36 * age),
            const Color(0x00000000),
            const Color(0x00000000),
            Color.fromRGBO(18, 10, 3, 0.36 * age),
          ],
          stops: const [0, 0.06, 0.94, 1],
        ).createShader(rect),
    );

    canvas.restore();
  }

  /// กรอบทองสองชั้นกับลายกนกสี่มุม
  void _frame(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final gold = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = Color.fromRGBO(198, 158, 86, 0.85 - 0.25 * age);

    canvas.drawRect(Rect.fromLTWH(34, 34, w - 68, h - 68), gold);
    canvas.drawRect(
      Rect.fromLTWH(46, 46, w - 92, h - 92),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Color.fromRGBO(198, 158, 86, 0.6 - 0.2 * age),
    );

    final kc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = Color.fromRGBO(186, 148, 80, 0.7 - 0.2 * age);

    _kanok(canvas, const Offset(52, 52), 0, kc);
    _kanok(canvas, Offset(w - 52, 52), pi / 2, kc);
    _kanok(canvas, Offset(w - 52, h - 52), pi, kc);
    _kanok(canvas, Offset(52, h - 52), -pi / 2, kc);
  }

  /// ลายกนกมุม — เส้นโค้งคู่ที่ม้วนเข้าหากัน
  void _kanok(Canvas canvas, Offset at, double rot, Paint p) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(rot);

    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..cubicTo(34, 2, 52, 18, 54, 50)
        ..cubicTo(40, 26, 22, 14, 0, 12)
        ..close(),
      p,
    );
    canvas.drawPath(
      Path()
        ..moveTo(6, 16)
        ..cubicTo(26, 20, 36, 30, 38, 46),
      p,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..cubicTo(2, 34, 18, 52, 50, 54)
        ..cubicTo(26, 40, 14, 22, 12, 0)
        ..close(),
      p,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(ScripturePaper old) =>
      old.seed != seed || old.age != age || old.back != back;
}
