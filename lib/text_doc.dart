// ═══════════════════════════════════════════════════════════════
//  PATH: lib/text_doc.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  บทที่เป็นข้อความล้วน — ทุกอย่างในหมวดคลังบทสวดและคาถา
//
//    { "schema":1,
//      "text":"นะโมตัสสะ …\n(3 จบ)",
//      "translation":"ขอนอบน้อมแด่ …",
//      "romanization":null }
//
//  ต่างจากไฟล์ของบทสวดมนต์ที่มี lines กับ tokens สำหรับคาราโอเกะ
//  ไฟล์แบบนี้ไม่มีเสียงประกอบ จึงไม่มีจังหวะให้ไล่สี
//
//  ตัวอ่านต้องรับได้ทั้งสองแบบ เพราะ /v1/list ไม่ได้บอกล่วงหน้า
//  ว่าไฟล์ข้างในเป็นแบบไหน บอกแค่ kind ซึ่งเชื่อไม่ได้เสมอไป
//  (กิจกรรมอ้างถึงบทได้ทุกชนิด และเนื้อหาชนิดเดียวกันอาจมีทั้งสองแบบ)
// ═══════════════════════════════════════════════════════════════

import 'dart:convert';
import 'dart:io';

class TextDoc {
  final int schema;
  final String text;
  final String? translation;
  final String? romanization;

  const TextDoc({
    required this.schema,
    required this.text,
    this.translation,
    this.romanization,
  });

  factory TextDoc.fromJson(Map<String, dynamic> m) => TextDoc(
        schema: (m['schema'] as num?)?.toInt() ?? 1,
        text: (m['text'] as String? ?? '').trim(),
        translation: _clean(m['translation'] as String?),
        romanization: _clean(m['romanization'] as String?),
      );

  static String? _clean(String? s) {
    final t = s?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  static Future<TextDoc> fromFile(File f) async {
    final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    return TextDoc.fromJson(m);
  }

  bool get isEmpty => text.isEmpty;

  bool get hasTranslation => translation != null;

  /// แยกเป็นวรรค — บรรทัดว่างคือตัวคั่น
  /// ใช้เว้นระยะระหว่างวรรคให้อ่านง่ายบนจอ
  List<String> get paragraphs => text
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
}

/// ตัวช่วยดูว่าไฟล์เนื้อหาเป็นแบบไหน โดยไม่ต้องเดาจาก kind
///
/// เปิดไฟล์ครั้งเดียวแล้วบอกได้เลยว่าอ่านด้วยตัวไหน
class ContentProbe {
  final Map<String, dynamic> json;

  const ContentProbe(this.json);

  static Future<ContentProbe> fromFile(File f) async {
    return ContentProbe(
        jsonDecode(await f.readAsString()) as Map<String, dynamic>);
  }

  /// มีจังหวะคาราโอเกะไหม
  bool get hasKaraoke {
    final lines = json['lines'];
    return lines is List && lines.isNotEmpty;
  }

  /// เป็นข้อความล้วนไหม
  bool get hasPlainText {
    final t = json['text'];
    return t is String && t.trim().isNotEmpty;
  }

  /// เป็นกิจกรรมไหม
  bool get isRoutine =>
      json['pages'] is List || json['steps'] is List;
}
