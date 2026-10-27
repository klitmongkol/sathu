// ═══════════════════════════════════════════════════════════════
//  PATH: lib/scripture_roll.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  ม้วนแผ่นคัมภีร์ออกไปทางซ้ายเพื่อเผยแผ่นถัดไป
//
//  ═══ ทำไมถึงเป็นแบบนี้ ═══
//
//  ลองมาแล้วห้าแบบก่อนจะมาลงตัวที่แบบนี้ บันทึกไว้กันทำซ้ำ
//
//   · หมุนทั้งแผ่นรอบแกน (rotateY)     แผ่นแข็ง ไม่โค้งเลย
//   · หั่นเป็นแถบแล้วหมุนคนละมุม        เห็นรอยต่อ เป็นแผ่นแข็งหลายชิ้น
//   · จำลองผ้าด้วยจุดมวลกับสปริง        ได้ผ้า ไม่ใช่กระดาษ กระดาษไม่ยืด
//   · พับกลับทับตัวเอง                  ได้หนังสือสองหน้า ไม่ใช่คัมภีร์
//   · หน่วงตำแหน่งรายจุด                ปลายกระพือแบบธง กระดาษไม่ทำแบบนั้น
//
//  ที่ถูกคือ กระดาษเป็นผิวคลี่ได้ — โค้งได้แกนเดียวเท่านั้น
//  เพราะมันไม่ยืดและไม่หด จึงม้วนเป็นทรงกระบอกได้ แต่โค้งสองทางไม่ได้
//
//  ทุกจุดจึงม้วนรอบแกนตั้งเส้นเดียว แล้วแกนนั้นเลื่อนตามนิ้ว
//  เนื้อกระดาษถูกกลืนเข้าไปในม้วนทีละน้อยเหมือนม้วนใบลานเก็บ
//
//  ═══ ห้ามใส่กลับเข้ามา ═══
//
//  · สปริงที่มีโมเมนตัม — ทำให้กระเด้งตอนสุดทาง กระดาษไม่เด้ง
//  · การหน่วงรายจุด — ทำให้ปลายกระพือ
//  · การบีบพิกัดแนวนอนไม่เท่ากัน — ทำให้ตาข่ายแตกเป็นซี่
// ═══════════════════════════════════════════════════════════════

import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
// RenderRepaintBoundary ไม่ได้ถูกส่งต่อผ่าน material ต้องเรียกจากที่นี่
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/scheduler.dart' show Ticker;

class ScriptureRoll extends StatefulWidget {
  /// แผ่นที่กำลังอ่าน
  final Widget current;

  /// แผ่นถัดไป รออยู่ข้างใต้
  final Widget next;

  /// เรียกเมื่อม้วนออกจนสุด
  final VoidCallback onOpened;

  /// รัศมีของม้วน — เล็กคือกระดาษบางม้วนแน่น
  final double radius;

  /// ปิดเอฟเฟกต์ทั้งหมด ใช้เมื่อระบบตั้งค่าลดการเคลื่อนไหว
  final bool reduceMotion;

  const ScriptureRoll({
    super.key,
    required this.current,
    required this.next,
    required this.onOpened,
    this.radius = 42,
    this.reduceMotion = false,
  });

  @override
  State<ScriptureRoll> createState() => ScriptureRollState();
}

class ScriptureRollState extends State<ScriptureRoll>
    with SingleTickerProviderStateMixin {
  final _boundary = GlobalKey();

  ui.Image? _shot;
  Ticker? _ticker;

  /// ระยะที่แกนม้วนเลื่อนไปทางซ้าย ค่าติดลบ
  double _x = 0;
  double _target = 0;
  double _prevX = 0;

  /// รัศมีที่ใช้จริง วิ่งตามค่าตั้งอย่างนุ่มนวล
  late double _r = widget.radius;

  bool _active = false;
  bool _fromTab = false;
  double _tilt = 0, _tiltTarget = 0;

  /// ความคืบหน้าของการม้วนอัตโนมัติ 0 = ไม่ได้ม้วน
  double _auto = 0;
  double _autoFrom = 0;

  double _dragStartX = 0, _dragStartY = 0, _lastStep = 0;

  Size _size = Size.zero;

  bool get _idle => !_active && _auto == 0 && _x > -0.5;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _shot?.dispose();
    super.dispose();
  }

  /// จับภาพแผ่นปัจจุบันไว้ใช้ตอนม้วน
  ///
  /// ทำครั้งเดียวตอนเริ่มลาก ไม่ใช่ทุกเฟรม
  /// เนื้อหาจึงไม่ต้องวาดใหม่เลยระหว่างม้วน ต้นทุนต่อเฟรมคงที่
  /// ไม่ว่าพื้นผิวกระดาษจะซับซ้อนแค่ไหน
  Future<void> _capture() async {
    if (_shot != null) return;
    try {
      final obj = _boundary.currentContext?.findRenderObject();
      if (obj is! RenderRepaintBoundary) return;
      final img = await obj.toImage(pixelRatio: 2);
      if (!mounted) {
        img.dispose();
        return;
      }
      setState(() => _shot = img);
    } catch (_) {
      // จับภาพไม่ได้ = ม้วนไม่ได้ ปล่อยให้เลื่อนธรรมดาแทน
    }
  }

  void _release() {
    _shot?.dispose();
    _shot = null;
  }

  void _tick(Duration _) {
    if (!mounted) return;

    if (_auto > 0) {
      _auto = min(1, _auto + 0.020);
      // ชะลอตัวล้วน ไม่มีการเลยเป้าแล้วแกว่งกลับ
      final e = 1 - pow(1 - _auto, 3).toDouble();
      final end = -_size.width * 1.16;
      _x = _autoFrom + (end - _autoFrom) * e;
      _tiltTarget = 0;

      if (_auto >= 1) {
        _auto = 0;
        _x = 0;
        _target = 0;
        _tilt = _tiltTarget = 0;
        _r = widget.radius;
        _release();
        widget.onOpened();
      }
    } else if (_active) {
      _x += (_target - _x) * 0.30;
    } else {
      _x += (_target - _x) * 0.16;
      if ((_target - _x).abs() < 0.4) _x = _target;
    }

    // ม้วนหลวมขึ้นเล็กน้อยตอนลากเร็ว แล้วค่อยแน่นกลับ
    // กระดาษต้านการม้วนกะทันหัน
    final speed = (_x - _prevX).abs();
    _prevX = _x;
    _tilt += (_tiltTarget - _tilt) * 0.10;
    _r += ((widget.radius + min(15, speed * 0.55)) - _r) * 0.09;

    setState(() {});
  }

  // ══════════════ การสัมผัส ══════════════

  void _begin(Offset local, {required bool tab}) {
    if (_auto > 0) return;
    _capture();
    _active = true;
    _fromTab = tab;
    _dragStartX = local.dx;
    _dragStartY = local.dy;
    _lastStep = 0;
  }

  void _move(Offset local) {
    if (!_active) return;
    final d = min(0.0, local.dx - _dragStartX);
    _lastStep = d - _target;
    _target = d;
    _tiltTarget = (local.dy - _dragStartY) * 0.5;
  }

  void _end() {
    if (!_active) return;
    _active = false;

    final dragged = _target.abs() > 14;
    final farEnough = _x < -_size.width * 0.32 || _lastStep < -14;

    if ((_fromTab && !dragged) || farEnough) {
      _autoFrom = _x;
      _auto = 0.001;
    } else {
      _target = 0;
      _tiltTarget = 0;
      // กลับที่เดิมแล้วไม่ต้องถือภาพไว้
      Future.delayed(const Duration(milliseconds: 400), () {
        if (mounted && _idle) setState(_release);
      });
    }
    _fromTab = false;
  }

  /// สั่งม้วนจากภายนอก เช่นปุ่มในแถบล่าง
  Future<void> open() async {
    if (_auto > 0) return;
    await _capture();
    if (!mounted) return;
    _autoFrom = _x;
    _auto = 0.001;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.reduceMotion) {
      return widget.current;
    }

    return LayoutBuilder(
      builder: (context, box) {
        _size = Size(box.maxWidth, box.maxHeight);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (d) => _begin(d.localPosition, tab: false),
          onHorizontalDragUpdate: (d) => _move(d.localPosition),
          onHorizontalDragEnd: (_) => _end(),
          onHorizontalDragCancel: _end,
          child: Stack(
            fit: StackFit.expand,
            children: [
              widget.next,

              // แผ่นปัจจุบัน — ซ่อนตัวจริงตอนม้วน แล้วให้ตาข่ายวาดแทน
              Opacity(
                opacity: _shot == null ? 1 : 0,
                child: RepaintBoundary(key: _boundary, child: widget.current),
              ),

              if (_shot != null)
                CustomPaint(
                  painter: _RollPainter(
                    image: _shot!,
                    shift: _x,
                    radius: _r,
                    tilt: _tilt,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// ให้หน้าจอด้านนอกรู้ว่าควรแสดงหูจับหรือยัง
  bool get showTab => _idle;

  void tabDown(Offset local) => _begin(local, tab: true);
}

// ═══════════════════════════════════════════════════════════════

class _RollPainter extends CustomPainter {
  final ui.Image image;
  final double shift;
  final double radius;
  final double tilt;

  /// ตาข่าย — ถี่ตามแนวนอนเพราะม้วนโค้งไปทางนั้น
  /// แนวตั้งไม่ต้องถี่เพราะไม่มีการโค้ง
  static const cx = 34;
  static const cy = 14;

  const _RollPainter({
    required this.image,
    required this.shift,
    required this.radius,
    required this.tilt,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final axis = w + shift;
    final r = max(8.0, radius);

    final verts = <double>[];
    final uvs = <double>[];
    final colors = <int>[];

    // เก็บสี่เหลี่ยมพร้อมความสูง แล้วเรียงก่อนวาด
    // จำเป็นเพราะม้วนซ้อนตัวเอง ส่วนนอกต้องวาดทีหลัง
    final quads = <_Quad>[];

    for (var j = 0; j < cy; j++) {
      for (var i = 0; i < cx; i++) {
        final u0 = i / cx, u1 = (i + 1) / cx;
        final v0 = j / cy, v1 = (j + 1) / cy;

        final a = _point(u0, v0, w, h, axis, r);
        final b = _point(u1, v0, w, h, axis, r);
        final c = _point(u1, v1, w, h, axis, r);
        final d = _point(u0, v1, w, h, axis, r);

        final mid = (a.angle + b.angle) / 2;
        if (mid > 7.5) continue;

        quads.add(_Quad(a, b, c, d, u0, u1, v0, v1, mid));
      }
    }

    quads.sort((p, q) => p.a.z.compareTo(q.a.z));

    for (final q in quads) {
      // ยิ่งผิวหันหนีจากผู้ใช้ยิ่งมืด และมืดขึ้นตามความลึกในม้วน
      final facing = cos(q.mid);
      var lit = facing > 0 ? 1 - (1 - facing) * 0.44 : 0.34 - min(0.28, -facing * 0.3);
      lit -= min(0.22, q.mid * 0.033);
      final shade = (lit.clamp(0.16, 1.0) * 255).round();
      final col = (0xFF << 24) | (shade << 16) | (shade << 8) | shade;

      void put(_P p, double u, double v) {
        verts..add(p.x)..add(p.y);
        uvs..add(u * image.width)..add(v * image.height);
        colors.add(col);
      }

      put(q.a, q.u0, q.v0);
      put(q.b, q.u1, q.v0);
      put(q.c, q.u1, q.v1);

      put(q.a, q.u0, q.v0);
      put(q.c, q.u1, q.v1);
      put(q.d, q.u0, q.v1);
    }

    if (verts.isEmpty) return;

    // เงาที่แผ่นทอดลงบนแผ่นถัดไป
    final flat = Path()
      ..addRect(Rect.fromLTWH(-20, 16, max(0.0, axis) - 20, h));
    canvas.drawPath(flat, Paint()..color = const Color(0x66000000));

    final paint = Paint()
      ..shader = ui.ImageShader(
        image,
        TileMode.clamp,
        TileMode.clamp,
        Matrix4.identity().storage,
      );

    canvas.drawVertices(
      ui.Vertices.raw(
        ui.VertexMode.triangles,
        Float32List.fromList(verts),
        textureCoordinates: Float32List.fromList(uvs),
        colors: Int32List.fromList(colors),
      ),
      BlendMode.modulate,
      paint,
    );
  }

  /// ม้วนรอบแกนตั้งเส้นเดียว
  ///
  /// ซ้ายของแกน = ยังแบนราบ · ขวาของแกน = ม้วนขึ้นเป็นทรงกระบอก
  /// มุมม้วนโตต่อเนื่องไม่จำกัด จึงม้วนได้เกินหนึ่งรอบเหมือนม้วนใบลาน
  _P _point(double u, double v, double w, double h, double axis, double r) {
    final px = u * w, py = v * h;
    final d = px - axis;

    if (d <= 0) return _P(px, py, 0, 0);

    final a = d / r;
    final lean = tilt * (v - 0.5);
    final z = r * (1 - cos(a));

    // ยิ่งสูงยิ่งใกล้ตา จึงใหญ่ขึ้น
    final s = 1500 / (1500 - min(560.0, z) * 1.15);
    final x = axis + r * sin(a) + lean * sin(a) * 0.7;
    final y = py + lean * (1 - cos(a)) * 0.55;

    return _P(
      (x - w * 0.42) * s + w * 0.42,
      (y - h / 2) * s + h / 2,
      z,
      a,
    );
  }

  @override
  bool shouldRepaint(_RollPainter old) =>
      old.shift != shift ||
      old.radius != radius ||
      old.tilt != tilt ||
      old.image != image;
}

class _P {
  final double x, y, z, angle;
  const _P(this.x, this.y, this.z, this.angle);
}

class _Quad {
  final _P a, b, c, d;
  final double u0, u1, v0, v1, mid;
  const _Quad(this.a, this.b, this.c, this.d, this.u0, this.u1, this.v0,
      this.v1, this.mid);
}