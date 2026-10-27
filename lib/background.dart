// ═══════════════════════════════════════════════════════════════
//  PATH: lib/background.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  ฉากหลังสองชั้น
//    ชั้นภาพ     — ไล่เฉดสีตามฉากที่เลือก (ของจริงจะเปลี่ยนเป็นไฟล์ภาพ
//                  โดยเก็บ URL ใน ui_versions.assets)
//    ชั้นเอฟเฟกต์ — วาดด้วยโค้ด ไม่กินแบนด์วิดท์
//
//  แยกกันเพราะภาพเดียวใช้ได้หลายเอฟเฟกต์
//  วิหารทอง + ควันธูป กับ วิหารทอง + ผงทอง ให้อารมณ์คนละแบบ
//  โดยไม่ต้องทำภาพใหม่
//
//  ประหยัดแบต
//    · หยุดวาดเมื่อแอปอยู่เบื้องหลัง
//    · เคารพ reduced motion ของระบบ
//    · จำนวนอนุภาคไม่เกิน 60 ตัว
// ═══════════════════════════════════════════════════════════════

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'prefs.dart';
import 'theme.dart';

// ── ไล่เฉดของแต่ละฉาก ──
const _scenes = <SceneKind, List<Color>>{
  SceneKind.temple: [Color(0xFF181109), Color(0xFF0D0906), Color(0xFF070402)],
  SceneKind.dawn: [Color(0xFF0A0806), Color(0xFF150E08), Color(0xFF241407)],
  SceneKind.forest: [Color(0xFF0A100C), Color(0xFF0B0D09), Color(0xFF060805)],
  SceneKind.night: [Color(0xFF080A12), Color(0xFF070609), Color(0xFF050405)],
};

// ── แสงเรืองกลางฉาก ──
const _glows = <SceneKind, Color>{
  SceneKind.temple: Color(0x38F3DC94),
  SceneKind.dawn: Color(0x4DE08A3C),
  SceneKind.forest: Color(0x2B6D9C7E),
  SceneKind.night: Color(0x248C96C8),
};

const _glowY = <SceneKind, double>{
  SceneKind.temple: 0.27,
  SceneKind.dawn: 0.70,
  SceneKind.forest: 0.25,
  SceneKind.night: 0.23,
};

/// ฉากหลังเต็มจอ พร้อมเอฟเฟกต์
class AmbientBackground extends StatefulWidget {
  final Prefs prefs;

  /// หน้านี้มีเนื้อหาให้อ่านไหม — ถ้าใช่ เอฟเฟกต์จะเบาลงอัตโนมัติ
  final bool contentScreen;

  /// บังคับใช้เอฟเฟกต์นี้แทนของผู้ใช้ (หน้าวิปัสสนาใช้ breath เสมอ)
  final FxKind? forceFx;

  final Widget child;

  const AmbientBackground({
    super.key,
    required this.prefs,
    required this.child,
    this.contentScreen = false,
    this.forceFx,
  });

  @override
  State<AmbientBackground> createState() => _AmbientBackgroundState();
}

class _AmbientBackgroundState extends State<AmbientBackground>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ctl;
  final List<_Particle> _parts = [];
  final _rng = math.Random();

  Size _size = Size.zero;
  FxKind _kind = FxKind.none;
  double _level = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // ★ ต้องฟัง Prefs ★
    //
    // วิดเจ็ตนี้อ่าน widget.prefs.scene และ fx ตอนวาด แต่เดิมไม่มีใครฟัง
    // ผู้ใช้เปลี่ยนฉากในหน้าตั้งค่าแล้วกดย้อนกลับ ฉากหลังทั้งแอปยังเป็นของเดิม
    // จนกว่าจะไปแตะแท็บล่างให้เกิดการวาดใหม่ ดูเหมือนการตั้งค่าเสีย
    widget.prefs.addListener(_onPrefs);

    _ctl = AnimationController(
      vsync: this,
      duration: const Duration(days: 1),
    )..repeat();
  }

  void _onPrefs() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(AmbientBackground old) {
    super.didUpdateWidget(old);
    if (!identical(old.prefs, widget.prefs)) {
      old.prefs.removeListener(_onPrefs);
      widget.prefs.addListener(_onPrefs);
    }
  }

  @override
  void dispose() {
    widget.prefs.removeListener(_onPrefs);
    WidgetsBinding.instance.removeObserver(this);
    _ctl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // หยุดวาดเมื่อแอปอยู่เบื้องหลัง — ไม่งั้นกินแบตเปล่า
    if (state == AppLifecycleState.resumed) {
      if (!_ctl.isAnimating) _ctl.repeat();
    } else {
      _ctl.stop();
    }
  }

  void _reseed(Size size, FxKind kind, double level) {
    _size = size;
    _kind = kind;
    _level = level;
    _parts.clear();

    const base = {
      FxKind.dust: 34,
      FxKind.smoke: 10,
      FxKind.petals: 10,
      FxKind.stars: 30,
      FxKind.ripple: 4,
      FxKind.ember: 22,
    };
    final n = ((base[kind] ?? 0) * level).round().clamp(0, 60);
    for (var i = 0; i < n; i++) {
      _parts.add(_spawn(kind, size, _rng, initial: true, index: i, total: n));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.prefs;
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    var kind = widget.forceFx ?? p.fx;
    var level = p.effectiveLevel(contentScreen: widget.contentScreen);

    // เคารพการตั้ง "ลดการเคลื่อนไหว" ของระบบ โดยไม่ต้องรอผู้ใช้มาปิดเอง
    if (reduce) {
      kind = FxKind.none;
      level = 0;
    }
    if (level <= 0) kind = FxKind.none;

    return LayoutBuilder(builder: (context, box) {
      final size = Size(box.maxWidth, box.maxHeight);
      if (size != _size || kind != _kind || level != _level) {
        _reseed(size, kind, level);
      }

      return Stack(children: [
        // ชั้นภาพ
        Positioned.fill(child: _SceneLayer(scene: p.scene)),

        // ชั้นเอฟเฟกต์
        if (kind != FxKind.none)
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _ctl,
                  builder: (_, __) => CustomPaint(
                    painter: _FxPainter(_parts, kind, size, _rng),
                    size: size,
                  ),
                ),
              ),
            ),
          ),

        // เนื้อหา
        Positioned.fill(child: widget.child),
      ]);
    });
  }
}

// ══════════════ ชั้นภาพ ══════════════

class _SceneLayer extends StatelessWidget {
  final SceneKind scene;
  const _SceneLayer({required this.scene});

  @override
  Widget build(BuildContext context) {
    final colors = _scenes[scene]!;
    final glow = _glows[scene]!;
    final gy = _glowY[scene]!;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
          stops: const [0.0, 0.56, 1.0],
        ),
      ),
      child: Stack(children: [
        // แสงเรืองกลางฉาก
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, gy * 2 - 1),
                radius: 0.9,
                colors: [glow, Colors.transparent],
                stops: const [0.0, 0.66],
              ),
            ),
          ),
        ),
        // ประภามณฑล — วงแสงซ้อนกัน
        Positioned.fill(
          child: CustomPaint(painter: _HaloPainter(gy)),
        ),
        // หมอกล่างสุด ทำให้ตัวอักษรด้านล่างอ่านง่าย
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 220,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, colors.last.withValues(alpha: 0.92)],
                stops: const [0.0, 0.76],
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _HaloPainter extends CustomPainter {
  final double gy;
  _HaloPainter(this.gy);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * gy);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    const radii = [93.0, 123.0, 158.0];
    const alphas = [0.13, 0.085, 0.05];
    for (var i = 0; i < radii.length; i++) {
      paint.color = T.gold.withValues(alpha: alphas[i]);
      canvas.drawCircle(c, radii[i], paint);
    }
  }

  @override
  bool shouldRepaint(_HaloPainter old) => old.gy != gy;
}

// ══════════════ อนุภาค ══════════════

class _Particle {
  double x = 0, y = 0, r = 1, vx = 0, vy = 0, a = 0.4;
  double tw = 0, ts = 0.02, rot = 0, vr = 0, sway = 0, grow = 0;
  int life = 0;
}

_Particle _spawn(FxKind kind, Size s, math.Random rng,
    {bool initial = false, int index = 0, int total = 1}) {
  double rnd(double a, double b) => a + rng.nextDouble() * (b - a);
  final p = _Particle();

  switch (kind) {
    case FxKind.dust:
      p
        ..x = rnd(0, s.width)
        ..y = initial ? rnd(0, s.height) : s.height + 6
        ..r = rnd(0.5, 1.9)
        ..vy = rnd(-0.14, -0.04)
        ..vx = rnd(-0.09, 0.09)
        ..a = rnd(0.18, 0.62)
        ..tw = rnd(0, 6.28)
        ..ts = rnd(0.008, 0.03);
      break;

    case FxKind.smoke:
      p
        ..x = s.width / 2 + rnd(-26, 26)
        ..y = initial ? rnd(s.height * 0.7, s.height) : s.height + 10
        ..r = rnd(11, 28)
        ..vy = rnd(-0.32, -0.14)
        ..vx = rnd(-0.13, 0.13)
        ..a = rnd(0.05, 0.13)
        ..grow = rnd(0.06, 0.16);
      break;

    case FxKind.petals:
      p
        ..x = rnd(0, s.width)
        ..y = initial ? rnd(-s.height * 0.3, s.height) : -14
        ..r = rnd(6, 12)
        ..vy = rnd(0.18, 0.5)
        ..vx = rnd(-0.2, 0.2)
        ..a = rnd(0.16, 0.44)
        ..rot = rnd(0, 6.28)
        ..vr = rnd(-0.014, 0.014)
        ..sway = rnd(0, 6.28);
      break;

    case FxKind.stars:
      p
        ..x = rnd(0, s.width)
        ..y = rnd(0, s.height * 0.78)
        ..r = rnd(0.5, 1.5)
        ..a = rnd(0.1, 0.5)
        ..tw = rnd(0, 6.28)
        ..ts = rnd(0.012, 0.05);
      break;

    case FxKind.ripple:
      p.r = (index / math.max(1, total)) * 190;
      break;

    case FxKind.ember:
      p
        ..x = rnd(0, s.width)
        ..y = initial ? rnd(s.height * 0.5, s.height) : s.height + 8
        ..r = rnd(0.7, 2.1)
        ..vy = rnd(-0.6, -0.22)
        ..vx = rnd(-0.22, 0.22)
        ..a = rnd(0.25, 0.75)
        ..tw = rnd(0, 6.28)
        ..ts = rnd(0.03, 0.09);
      break;

    default:
      break;
  }
  return p;
}

class _FxPainter extends CustomPainter {
  final List<_Particle> parts;
  final FxKind kind;
  final Size size;
  final math.Random rng;

  _FxPainter(this.parts, this.kind, this.size, this.rng);

  @override
  void paint(Canvas canvas, Size s) {
    switch (kind) {
      case FxKind.breath:
        _paintBreath(canvas, s);
        return;
      case FxKind.shaft:
        _paintShaft(canvas, s);
        return;
      default:
        break;
    }

    for (final p in parts) {
      switch (kind) {
        case FxKind.dust:
          p.x += p.vx;
          p.y += p.vy;
          p.tw += p.ts;
          if (p.y < -6) {
            p.y = s.height + 6;
            p.x = rng.nextDouble() * s.width;
          }
          if (p.x < -6) p.x = s.width + 6;
          if (p.x > s.width + 6) p.x = -6;
          _glowDot(canvas, Offset(p.x, p.y), p.r * 4,
              T.goldLit.withValues(alpha: p.a * (0.55 + 0.45 * math.sin(p.tw))));
          break;

        case FxKind.smoke:
          p.x += p.vx + math.sin((p.y + p.life) / 48) * 0.22;
          p.y += p.vy;
          p.r += p.grow;
          p.life++;
          if (p.y < -p.r || p.r > 66) {
            final n = _spawn(kind, s, rng);
            p
              ..x = n.x
              ..y = n.y
              ..r = n.r
              ..vx = n.vx
              ..vy = n.vy
              ..a = n.a
              ..grow = n.grow
              ..life = 0;
          }
          final fade = math.max(0.0, 1 - p.life / 240);
          _glowDot(canvas, Offset(p.x, p.y), p.r,
              const Color(0xFFE6D7BE).withValues(alpha: p.a * fade));
          break;

        case FxKind.petals:
          p.sway += 0.014;
          p.x += p.vx + math.sin(p.sway) * 0.5;
          p.y += p.vy;
          p.rot += p.vr;
          if (p.y > s.height + 14) {
            p.y = -14;
            p.x = rng.nextDouble() * s.width;
          }
          canvas.save();
          canvas.translate(p.x, p.y);
          canvas.rotate(p.rot);
          canvas.drawOval(
            Rect.fromCenter(
                center: Offset.zero, width: p.r * 0.84, height: p.r * 2),
            Paint()..color = const Color(0xFFE9C896).withValues(alpha: p.a),
          );
          canvas.restore();
          break;

        case FxKind.stars:
          p.tw += p.ts;
          final a = p.a * math.max(0.0, math.sin(p.tw));
          final paint = Paint()
            ..color = const Color(0xFFF3E8CD).withValues(alpha: a);
          canvas.drawCircle(Offset(p.x, p.y), p.r, paint);
          if (a > 0.3) {
            paint
              ..color = const Color(0xFFF3E8CD).withValues(alpha: a * 0.42)
              ..strokeWidth = 0.6;
            canvas.drawLine(Offset(p.x - p.r * 3, p.y),
                Offset(p.x + p.r * 3, p.y), paint);
            canvas.drawLine(Offset(p.x, p.y - p.r * 3),
                Offset(p.x, p.y + p.r * 3), paint);
          }
          break;

        case FxKind.ripple:
          p.r += 0.42;
          if (p.r > 190) p.r = 0;
          final ra = math.max(0.0, 1 - p.r / 190) * 0.3;
          canvas.drawCircle(
            Offset(s.width / 2, s.height * 0.29),
            p.r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = T.gold.withValues(alpha: ra),
          );
          break;

        case FxKind.ember:
          p.x += p.vx + math.sin(p.y / 26) * 0.18;
          p.y += p.vy;
          p.tw += p.ts;
          if (p.y < -8) {
            p.y = s.height + 8;
            p.x = rng.nextDouble() * s.width;
          }
          final ea = p.a * (0.4 + 0.6 * math.sin(p.tw).abs());
          _glowDot(canvas, Offset(p.x, p.y), p.r * 5,
              const Color(0xFFFFC46E).withValues(alpha: ea));
          break;

        default:
          break;
      }
    }
  }

  void _glowDot(Canvas canvas, Offset c, double r, Color color) {
    if (r <= 0) return;
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [color, color.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, paint);
  }

  /// รัศมีหายใจ — วงแสงขยายเป็นจังหวะ
  /// ใช้กับหน้าวิปัสสนา เพราะนำจังหวะลมหายใจจริง ไม่ใช่แค่ตกแต่ง
  void _paintBreath(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height * 0.29);
    final t = DateTime.now().millisecondsSinceEpoch / 5600.0;
    for (var i = 0; i < 3; i++) {
      final phase = (t + i / 3.0) % 1.0;
      final r = 35 + phase * 265;
      final a = math.max(0.0, (1 - phase / 0.7)) * 0.55;
      if (a <= 0) continue;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = T.goldLit.withValues(alpha: a),
      );
    }
  }

  /// แสงลอด — ลำแสงกวาดช้า ๆ เหมือนแสงลอดหน้าต่างวิหาร
  void _paintShaft(Canvas canvas, Size s) {
    final t = DateTime.now().millisecondsSinceEpoch / 1000.0;
    final origin = Offset(s.width / 2, -s.height * 0.12);
    const widths = [78.0, 44.0, 110.0];
    const periods = [13.0, 17.0, 21.0];
    const alphas = [0.14, 0.10, 0.09];

    for (var i = 0; i < 3; i++) {
      final ang = math.sin(t / periods[i] * 2 * math.pi) * 0.23;
      canvas.save();
      canvas.translate(origin.dx, origin.dy);
      canvas.rotate(ang);
      final rect = Rect.fromLTWH(
          -widths[i] / 2, 0, widths[i], s.height * 1.5);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              T.goldLit.withValues(alpha: alphas[i]),
              Colors.transparent,
            ],
            stops: const [0.0, 0.74],
          ).createShader(rect)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FxPainter old) => true;
}
