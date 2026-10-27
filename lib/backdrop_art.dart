// ═══════════════════════════════════════════════════════════════
//  PATH: lib/backdrop_art.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  ลายพื้นหลังที่วาดด้วยโค้ด ไม่ใช่ไฟล์ภาพ
//
//  มีไว้สองเหตุผล
//    · ยังไม่มีภาพจริงจากเซิร์ฟ ก็ทดสอบการสลับพื้นหลังได้แล้ว
//    · เป็นตาข่ายรองสุดท้าย — โหลดภาพไม่ได้หรือไฟล์เสีย
//      ก็ยังมีพื้นหลังให้ดู ไม่ใช่จอดำเปล่า
//
//  วาดเป็นเส้นบาง ๆ สีทองอ่อน ไม่ทึบ
//  เพราะต้องอยู่ใต้ตัวหนังสือสีทองบนพื้นดำ
//  ลายที่เข้มเกินไปจะแย่งความสนใจจากบทสวด
// ═══════════════════════════════════════════════════════════════

import 'dart:math';

import 'package:flutter/material.dart';

enum BackdropArt {
  lotus('ดอกบัว'),
  bodhi('ใบโพธิ์'),
  stupa('เจดีย์'),
  mandala('มณฑล');

  final String label;
  const BackdropArt(this.label);
}

class BackdropPainter extends CustomPainter {
  final BackdropArt art;
  final Color color;

  /// เลื่อนลายช้า ๆ ให้ดูมีชีวิต 0–1 วนรอบ
  final double drift;

  const BackdropPainter({
    required this.art,
    this.color = const Color(0xFFDCAE4E),
    this.drift = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = color
      ..isAntiAlias = true;

    // ขยับทั้งลายไปมาเบา ๆ ตามรอบ drift
    final dx = sin(drift * 2 * pi) * size.width * 0.03;
    final dy = cos(drift * 2 * pi) * size.height * 0.02;

    canvas.save();
    canvas.translate(dx, dy);

    switch (art) {
      case BackdropArt.lotus:
        _lotus(canvas, size, p);
      case BackdropArt.bodhi:
        _bodhi(canvas, size, p);
      case BackdropArt.stupa:
        _stupa(canvas, size, p);
      case BackdropArt.mandala:
        _mandala(canvas, size, p);
    }

    canvas.restore();
  }

  /// ดอกบัวบาน — กลีบซ้อนกันรอบจุดกลาง
  void _lotus(Canvas canvas, Size size, Paint p) {
    final c = Offset(size.width / 2, size.height * 0.42);
    final r = size.shortestSide * 0.34;

    canvas.drawCircle(c, r, p);
    canvas.drawCircle(c, r * 0.72, p);

    for (var i = 0; i < 8; i++) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(i * pi / 4);
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset.zero, width: r * 0.46, height: r * 1.94),
        p,
      );
      canvas.restore();
    }
  }

  /// ใบโพธิ์ — รูปหยดน้ำปลายแหลม พร้อมเส้นใบ
  void _bodhi(Canvas canvas, Size size, Paint p) {
    final cx = size.width / 2;
    final top = size.height * 0.18;
    final bot = size.height * 0.74;
    final w = size.width * 0.34;

    final path = Path()
      ..moveTo(cx, top)
      ..cubicTo(cx - w, size.height * 0.40, cx - w, size.height * 0.60, cx, bot)
      ..cubicTo(cx + w, size.height * 0.60, cx + w, size.height * 0.40, cx, top)
      ..close();
    canvas.drawPath(path, p);

    // ก้านกลาง
    canvas.drawLine(Offset(cx, top + 10), Offset(cx, bot + 26), p);

    // เส้นใบแยกออกสองข้าง
    for (var i = 1; i <= 5; i++) {
      final y = top + (bot - top) * (i / 6.5);
      final spread = w * (0.34 + i * 0.055);
      final drop = (bot - top) * 0.075;
      canvas.drawLine(Offset(cx, y), Offset(cx - spread, y + drop), p);
      canvas.drawLine(Offset(cx, y), Offset(cx + spread, y + drop), p);
    }
  }

  /// เจดีย์ — ชั้นสามเหลี่ยมซ้อนขึ้นไปหาฉัตร
  void _stupa(Canvas canvas, Size size, Paint p) {
    final cx = size.width / 2;
    final base = size.height * 0.72;
    final step = size.height * 0.082;
    final wide = size.width * 0.46;

    for (var i = 0; i < 6; i++) {
      final w = wide - i * (wide / 7.2);
      final y = base - i * step;
      final path = Path()
        ..moveTo(cx - w / 2, y)
        ..lineTo(cx, y - step * 0.72)
        ..lineTo(cx + w / 2, y)
        ..close();
      canvas.drawPath(path, p);
    }

    final tip = base - 6 * step;
    canvas.drawCircle(Offset(cx, tip - 12), size.width * 0.035, p);
    canvas.drawLine(Offset(cx, tip - 26), Offset(cx, tip - 46), p);
  }

  /// มณฑล — วงแหวนซ้อนจางลงเรื่อย ๆ
  void _mandala(Canvas canvas, Size size, Paint p) {
    final c = Offset(size.width / 2, size.height * 0.46);
    final step = size.shortestSide * 0.082;

    for (var i = 0; i < 8; i++) {
      canvas.drawCircle(
        c,
        step * (i + 1.2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..isAntiAlias = true
          ..color = color.withValues(alpha: 1 - i * 0.1),
      );
    }

    // เส้นรัศมีบาง ๆ
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6;
      canvas.drawLine(
        c + Offset(cos(a), sin(a)) * step * 1.2,
        c + Offset(cos(a), sin(a)) * step * 9.2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7
          ..isAntiAlias = true
          ..color = color.withValues(alpha: 0.34),
      );
    }
  }

  @override
  bool shouldRepaint(BackdropPainter old) =>
      old.art != art || old.drift != drift || old.color != color;
}
