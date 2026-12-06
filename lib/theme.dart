// ═══════════════════════════════════════════════════════════════
//  PATH: lib/theme.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  แนวทาง: ทองปิดพระพุทธรูป
//    · พื้นหลังคือวิหารมืด มีแสงอุ่นตกจากมุมบน
//    · ทองเป็นไล่เฉดโลหะ ไม่ใช่สีแบน
//    · ตัวอักษรเนื้อหาเป็นสีงาช้าง ทองสงวนไว้ให้สิ่งที่ต้องมอง
//
//  ═══ ยกความสว่างทั้งชุด · ๖ ธ.ค. ๒๕๖๙ ═══
//
//  ★ เหตุผลคือคนอ่าน ไม่ใช่รสนิยม ★
//
//  ผู้ใช้หลักของแอปนี้อายุมาก ชุดสีเดิมมืดเกินกว่าจะอ่านออกบนจอมือถือ
//  โดยเฉพาะ ash ซึ่งเป็นคำอธิบายใต้หัวข้อทั่วทั้งแอป ๗๒ ที่
//  สีเดิม #7D6B50 บนพื้น #0D0906 ต่างกันน้อยเกินไป
//
//  ★ ไม่แตะสามอย่าง ★
//
//  chantSung กับเงาเรืองของมัน — เจ้าของเลือกเองจากการลองเทียบบนพื้นหลังสามแบบ
//  giltGradient — ปลายเข้มของมันย้ายไปอยู่ giltShadow แล้ว เฉดโลหะจึงเหมือนเดิม
//  ขนาดตัวอักษร — ไฟล์นี้ไม่ได้คุม แต่ละหน้าเขียนฝังไว้เอง
//
//  หมวดปฏิทินมีชุดสีของตัวเองอยู่ใน lib/screens/calendar.dart (คลาส _C)
//  ซึ่งทำไว้ก่อนหน้านี้ ค่าของมันใกล้เคียงกับชุดนี้แล้ว แต่ยังแยกกันอยู่
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

class T {
  // วิหาร
  static const voidBg = Color(0xFF18120C);   // เดิม 0xFF0D0906
  static const shrine = Color(0xFF241A10);   // เดิม 0xFF14100B
  static const panel = Color(0xFF2A2219);    // เดิม 0xFF1C1710

  // ทอง
  static const goldDeep = Color(0xFFB9995E); // เดิม 0xFF6B4F1C
  static const goldMid = Color(0xFFB8862F);
  static const goldLit = Color(0xFFF3DC94);
  static const gold = Color(0xFFDCAE4E);
  static const goldDim = Color(0xFFD2B37A);  // เดิม 0xFF8A6F3E

  /// ปลายเข้มของเฉดทองโลหะ
  ///
  /// ★ แยกออกมาจาก goldDeep โดยเจตนา ★
  ///
  /// giltGradient เคยใช้ goldDeep เป็นปลายเข้มทั้งสองข้าง
  /// พอยก goldDeep ให้สว่างขึ้นเพื่อให้ข้อความตัวอย่างอ่านออก
  /// เฉดโลหะจะแบนทันทีเพราะไม่มีเงาเหลือ จึงเก็บค่าเดิมไว้ที่นี่
  static const giltShadow = Color(0xFF6B4F1C);

  static const ivory = Color(0xFFF7EFDE);    // เดิม 0xFFECE2CF
  static const ash = Color(0xFFE7D2A8);      // เดิม 0xFF7D6B50
  static const jade = Color(0xFF8FBBA0);     // เดิม 0xFF6D9C7E

  /// ── สีคาราโอเกะ ──
  ///
  /// ★ ต้องไม่ใช่สีทอง ★
  ///
  /// พื้นหลังหน้าสวดมนต์เป็นภาพวัดโทนทองแทบทั้งหมด
  /// ตัวอักษรสีทองที่สวดผ่านไปแล้วจึงกลืนไปกับพื้น อ่านไม่ออกว่าถึงไหน
  ///
  /// เจ้าของโปรเจกต์เลือกเองจากการลองเทียบบนพื้นหลังสามแบบ
  /// เฉด 215 · ความสด 100% · ความสว่าง 54%
  ///
  /// สดกว่าที่เคยเสนอไว้มาก ซึ่งเป็นสิ่งที่ต้องการ — ตัวอักษรต้องแยกออกจากพื้น
  /// ตั้งแต่แวบแรก ไม่ใช่ต้องเพ่งดู
  static const chantSung = Color(0xFF1476FF);

  /// เงาเรืองของตัวที่สวดผ่านแล้ว
  ///
  /// แรงกว่าปกติเพราะเจ้าของตั้งไว้ที่ระดับสูงสุด
  /// ช่วยให้ตัวอักษรลอยออกจากพื้นหลังที่มีลวดลายเยอะ
  static const chantGlow = Color(0x781476FF);
  static const chantGlowSoft = Color(0x541476FF);
  static const ember = Color(0xFFC2643F);

  static const hair = Color(0x4DDCAE4E);      // เส้นขอบบาง — เดิม 0x29
  static const hairLit = Color(0x99DCAE4E);   // เดิม 0x6B

  static const serif = 'serif';

  /// ไล่เฉดทองแบบโลหะ — เข้มในเงา สว่างตรงที่แสงกระทบ
  static const giltGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [giltShadow, goldMid, goldLit, gold, giltShadow],
    stops: [0.0, 0.26, 0.47, 0.63, 1.0],
  );

  static ThemeData theme() {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: voidBg,
      fontFamily: 'IBMPlexSansThai',
      colorScheme: const ColorScheme.dark(
        primary: gold,
        surface: panel,
        onSurface: ivory,
      ),
      textTheme: const TextTheme().apply(bodyColor: ivory, displayColor: ivory),
      splashColor: const Color(0x14DCAE4E),
      highlightColor: const Color(0x0FDCAE4E),
    );
  }
}

/// พื้นผิวทอง — ใช้กับปุ่มหลัก ตราสัญลักษณ์ ป้ายสำคัญ
class Gilt extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsets padding;
  final List<BoxShadow>? shadow;

  const Gilt({
    super.key,
    required this.child,
    this.radius = 3,
    this.padding = EdgeInsets.zero,
    this.shadow,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: T.giltGradient,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadow,
      ),
      child: child,
    );
  }
}

/// ตัวอักษรทองไล่เฉด
class GiltText extends StatelessWidget {
  final String text;
  final double size;
  final double spacing;
  final FontWeight weight;

  const GiltText(this.text,
      {super.key,
      this.size = 16,
      this.spacing = 0,
      this.weight = FontWeight.w400});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (r) => T.giltGradient.createShader(r),
      child: Text(
        text,
        style: TextStyle(
          fontSize: size,
          letterSpacing: spacing,
          fontWeight: weight,
          color: Colors.white,
          fontFamily: T.serif,
        ),
      ),
    );
  }
}

/// ตราสัญลักษณ์วงกลมทองพร้อมแสงเรือง
class Sigil extends StatelessWidget {
  final double size;
  final double glow;

  const Sigil({super.key, this.size = 26, this.glow = 16});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: T.giltGradient,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: T.gold.withValues(alpha: 0.30), blurRadius: glow),
          BoxShadow(
              color: T.goldLit.withValues(alpha: 0.55),
              blurRadius: 0,
              offset: const Offset(0, 1),
              spreadRadius: -size * 0.42),
        ],
      ),
      child: Text('๛',
          style: TextStyle(
              fontSize: size * 0.56,
              color: const Color(0xFF2A1F0C),
              fontFamily: T.serif,
              height: 1)),
    );
  }
}

/// หัวข้อกลุ่ม พร้อมเส้นทองลากไปทางขวา
class SectionLabel extends StatelessWidget {
  final String text;
  const SectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
      child: Row(children: [
        Text(text,
            style: const TextStyle(
                fontSize: 9.5, letterSpacing: 1.6, color: T.goldDim)),
        const SizedBox(width: 8),
        const Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [T.hair, Colors.transparent]),
            ),
            child: SizedBox(height: 1),
          ),
        ),
      ]),
    );
  }
}

/// กล่องเนื้อหาแบบมีพื้นทึบ — ใช้ทับฉากหลังที่มีเอฟเฟกต์
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  const Panel(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(12),
      this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: T.hair),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xDB1C1710), Color(0xC714100B)],
          ),
        ),
        child: child,
      ),
    );
  }
}
