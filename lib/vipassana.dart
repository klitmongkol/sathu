// ═══════════════════════════════════════════════════════════════
//  PATH: lib/vipassana.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  ตัวอ่านไฟล์วิปัสสนา
//
//  ═══ หมวดนี้คืออะไร ═══
//
//  "ทำสิ่งนี้ นานเท่านี้ แล้ววนกลับ" — แค่นั้น
//
//  เดินจงกรม นั่งสมาธิ กำหนดลมหายใจ หรืออะไรที่เจ้าของเนื้อหาคิดขึ้นเอง
//  คือเรื่องเดียวกันหมด ต่างกันแค่ตัวเลขกับรูป
//
//  ★ เซิร์ฟไม่บอกว่าบทนั้นเป็นการปฏิบัติแบบไหน และแอปห้ามเดา ★
//
//  ไม่มี mode ไม่มี pattern ไม่มีชื่อชนิดของท่าทาง
//  โครงเก่าที่มีสองอย่างนั้นถูกรื้อทิ้งเพราะทำได้แค่ที่เขียนไว้ในโค้ด
//  อะไรที่ไม่ใช่สองแบบนั้นต้องแก้โค้ดทั้งสองฝั่งก่อนเสมอ
//
//  ★ ห้ามใส่เพดานฝั่งแอป ★
//  ไม่มีเพดานจำนวนช่วง ความยาวช่วง ความยาวคำ หรือคำจบท้าย
//  เคยมีเพดาน 9 ช่วงฝั่งเซิร์ฟ ซึ่งถอดทิ้งไปแล้วเพราะไม่มีใครสั่งให้ใส่
// ═══════════════════════════════════════════════════════════════

/// หนึ่งช่วงในลูป
class VipStep {
  /// รหัสเสียงใน items[].sounds — null = ช่วงนี้เงียบ
  final String? sound;

  /// คำที่ขึ้นบนจอช่วงนี้ — null = ไม่มีคำ
  final String? label;

  /// ช่วงนี้ยาวกี่วินาที
  ///
  /// ★ ต้องอ่านด้วย `as num?` แล้ว `.toDouble()` ★
  /// PHP ตัด `.0` ทิ้ง ค่า 1.0 จึงมาเป็น int 1
  /// ถ้าเขียน `as double` จะพังทันทีที่เจอค่าที่ลงตัว
  final double sec;

  /// รหัสภาพใน backdrops ระดับบนสุด — null = ไม่มีรูป
  final String? image;

  const VipStep({
    this.sound,
    this.label,
    required this.sec,
    this.image,
  });

  factory VipStep.fromJson(Map<String, dynamic> m) => VipStep(
        sound: m['sound'] as String?,
        label: m['label'] as String?,
        sec: (m['sec'] as num?)?.toDouble() ?? 1.0,
        image: m['image'] as String?,
      );

  Duration get duration =>
      Duration(microseconds: (sec * 1000000).round().clamp(1, 3600000000));
}

/// เสียงเปิดหรือเสียงจบ
class VipBell {
  final String? sound;

  /// ตีกี่ครั้ง — 0 ได้ แปลว่าไม่มีเสียงนั้น
  final int times;

  /// เว้นเงียบหลังเสียงเปิด ก่อนลูปเริ่ม (เฉพาะ start)
  final double waitSec;

  /// เสียงจบแต่ละครั้งห่างกันกี่วินาที (เฉพาะ end)
  final double gapSec;

  final String? image;

  /// คำบนจอตอนกำลังตีเสียงนี้ (v1.53.10)
  ///
  /// ★ คำจากเซิร์ฟมาก่อนคำตั้งต้นของแอปเสมอ ★
  ///
  /// เจ้าของเนื้อหาพิมพ์อะไรก็ได้ ไม่มีชุดค่าสำเร็จรูป
  /// ถ้าเขาพิมพ์ไว้แล้วแอปไม่แสดง เขาจะไม่รู้ว่าทำไม
  ///
  /// null = ใช้คำตั้งต้นของแอป ไม่ใช่ปล่อยว่าง
  /// เพราะช่วงนี้ต้องมีอะไรบอกว่าเกิดอะไรขึ้น ไม่งั้นดูเหมือนแอปค้าง
  final String? label;

  const VipBell({
    this.sound,
    this.times = 0,
    this.waitSec = 0,
    this.gapSec = 0,
    this.image,
    this.label,
  });

  factory VipBell.fromJson(Map<String, dynamic>? m) {
    if (m == null) return const VipBell();
    return VipBell(
      sound: m['sound'] as String?,
      times: (m['times'] as num?)?.toInt() ?? 0,
      waitSec: (m['wait_sec'] as num?)?.toDouble() ?? 0,
      gapSec: (m['gap_sec'] as num?)?.toDouble() ?? 0,
      image: m['image'] as String?,
      label: m['label'] as String?,
    );
  }

  bool get plays => sound != null && sound!.isNotEmpty && times > 0;
}

/// หน้าจบ
class VipClosing {
  /// ข้อความบนหน้าจบ — null = ไม่มี
  final String? text;

  /// คำบนปุ่ม — close · sathu · again
  final String button;

  const VipClosing({this.text, this.button = 'close'});

  factory VipClosing.fromJson(Map<String, dynamic>? m) {
    if (m == null) return const VipClosing();
    return VipClosing(
      text: m['text'] as String?,
      button: m['button'] as String? ?? 'close',
    );
  }

  /// คำบนปุ่มที่จะแสดงจริง
  ///
  /// ชนิดที่ไม่รู้จักให้ใช้คำกลาง ๆ แทนการขึ้นรหัสดิบให้ผู้ใช้เห็น
  /// หลักเดียวกับ cue ในหน้ากิจกรรม
  String get buttonLabel => switch (button) {
        'sathu' => 'สาธุ',
        'again' => 'ทำอีกครั้ง',
        _ => 'ปิด',
      };
}

/// ช่วงที่ผู้ใช้ปรับความเร็วได้
class VipTempo {
  final double min;
  final double max;
  final double initial;
  final double step;

  const VipTempo({
    this.min = 0.5,
    this.max = 2.0,
    this.initial = 1.0,
    this.step = 0.1,
  });

  factory VipTempo.fromJson(Map<String, dynamic>? m) {
    if (m == null) return const VipTempo();
    return VipTempo(
      min: (m['min'] as num?)?.toDouble() ?? 0.5,
      max: (m['max'] as num?)?.toDouble() ?? 2.0,
      initial: (m['default'] as num?)?.toDouble() ?? 1.0,
      step: (m['step'] as num?)?.toDouble() ?? 0.1,
    );
  }

  /// ปรับได้จริงไหม — ช่วงแคบเกินไปก็ไม่ต้องแสดงตัวปรับ
  bool get adjustable => max - min >= step;
}

/// ไฟล์วิปัสสนาทั้งไฟล์
class VipassanaDoc {
  /// ความยาวลูปหนึ่งรอบ — ไม่ได้ใช้คำนวณ แต่เก็บไว้ตรวจสอบ
  ///
  /// เซิร์ฟคำนวณ steps[].sec ให้ครบทุกช่วงแล้ว
  /// แอปอ่าน sec ของแต่ละช่วงตรง ๆ ไม่ต้องหารเอง ไม่ต้องดู style
  final double loopSeconds;

  /// ช่วงในลูป — ★ ว่างได้ และเป็นเนื้อหาที่สมบูรณ์ ★
  ///
  /// ลูปว่าง = นั่งเงียบ มีแต่เสียงเปิดกับเสียงจบ
  /// ห้ามมองว่าเป็นบทที่ยังทำไม่เสร็จ นี่คือกรณีที่ใช้บ่อยที่สุด
  final List<VipStep> steps;

  final VipBell start;
  final VipBell end;
  final VipClosing closing;
  final VipTempo tempo;

  const VipassanaDoc({
    required this.loopSeconds,
    required this.steps,
    required this.start,
    required this.end,
    required this.closing,
    required this.tempo,
  });

  factory VipassanaDoc.fromJson(Map<String, dynamic> m) {
    final loop = (m['loop'] as Map?)?.cast<String, dynamic>();

    return VipassanaDoc(
      loopSeconds: (loop?['seconds'] as num?)?.toDouble() ?? 0,
      steps: ((loop?['steps'] as List?) ?? const [])
          .map((e) => VipStep.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      start: VipBell.fromJson((m['start'] as Map?)?.cast<String, dynamic>()),
      end: VipBell.fromJson((m['end'] as Map?)?.cast<String, dynamic>()),
      closing:
          VipClosing.fromJson((m['closing'] as Map?)?.cast<String, dynamic>()),
      tempo: VipTempo.fromJson((m['tempo'] as Map?)?.cast<String, dynamic>()),
    );
  }

  /// ไฟล์นี้เป็นวิปัสสนาไหม — ดูจากเนื้อในไม่ใช่จากป้ายชนิด
  static bool looksLikeVipassana(Map<String, dynamic> m) =>
      m['loop'] is Map || m['tempo'] is Map;

  /// ลูปว่าง = นั่งเงียบ
  bool get isSilent => steps.isEmpty;

  /// ความยาวลูปจริงจากผลรวมของช่วง
  ///
  /// ใช้ค่านี้ ไม่ใช่ loopSeconds เพราะถ้าสองค่าไม่ตรงกัน
  /// ผลรวมของช่วงคือสิ่งที่จะเกิดขึ้นจริงตอนเล่น
  Duration get actualLoop {
    var us = 0;
    for (final s in steps) {
      us += s.duration.inMicroseconds;
    }
    return Duration(microseconds: us);
  }
}
