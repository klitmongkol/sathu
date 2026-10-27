// ═══════════════════════════════════════════════════════════════
//  PATH: lib/karaoke.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  อ่านไฟล์ data/{id}.v{n}.json ชนิด chant
//
//    { "schema":1, "offset":0, "lines":[
//        { "tokens":[ {"t":"นะ","s":1.02,"e":1.48,"c":0.91} ],
//          "translation":"คำแปล", "romanization":"namo" }
//    ]}
//
//  s / e เป็นวินาที แปลงเป็น Duration ตั้งแต่ตอน parse
//  offset บวกเข้ากับทุก s/e
//
//  พยางค์ที่ข้อความเป็นช่องว่าง = ตัวคั่นกลุ่มคำ
//  ต้องเก็บไว้และกินเวลาจริง แต่ไม่ไล่สี
//  ถ้าตัดทิ้งจะได้บาลีที่เขียนติดกันหมดทั้งวรรค อ่านไม่ออก
// ═══════════════════════════════════════════════════════════════

import 'dart:convert';
import 'dart:io';

/// หนึ่งพยางค์
class KToken {
  final String text;
  final Duration start;
  final Duration end;

  /// ความมั่นใจของการจัดตำแหน่ง 0–1 (ไม่บังคับ)
  /// ต่ำ ๆ แปลว่าจังหวะอาจเพี้ยน ใช้เตือนคนทำเนื้อหาได้
  final double? confidence;

  const KToken({
    required this.text,
    required this.start,
    required this.end,
    this.confidence,
  });

  /// ตัวคั่นกลุ่มคำ — แสดงเป็นช่องว่าง กินเวลา แต่ไม่ไล่สี
  bool get isSpacer => text.trim().isEmpty;

  Duration get length => end - start;

  /// ไล่ไปถึงไหนแล้วในพยางค์นี้ 0..1
  ///
  /// นี่คือหัวใจของการไล่สีแบบไหล — ไม่ใช่สลับสีทั้งพยางค์ทันที
  double progressAt(Duration p) {
    if (p <= start) return 0;
    if (p >= end) return 1;
    final span = end.inMicroseconds - start.inMicroseconds;
    if (span <= 0) return 1;
    return (p.inMicroseconds - start.inMicroseconds) / span;
  }
}

/// หนึ่งวรรค = หนึ่งจอ
class KLine {
  final List<KToken> tokens;
  final String? translation;
  final String? romanization;

  const KLine({
    required this.tokens,
    this.translation,
    this.romanization,
  });

  Duration get start => tokens.isEmpty ? Duration.zero : tokens.first.start;
  Duration get end => tokens.isEmpty ? Duration.zero : tokens.last.end;

  String get text => tokens.map((t) => t.text).join();

  bool covers(Duration p) => p >= start && p < end;
}

class KaraokeDoc {
  final int schema;

  /// เลื่อนเวลาทั้งไฟล์ — แก้ตรงนี้ที่เดียวเวลาเสียงคลาดทั้งบท
  final Duration offset;

  final List<KLine> lines;

  const KaraokeDoc({
    required this.schema,
    required this.offset,
    required this.lines,
  });

  static Duration _sec(dynamic v) {
    final d = (v as num?)?.toDouble() ?? 0;
    return Duration(microseconds: (d * 1000000).round());
  }

  factory KaraokeDoc.fromJson(Map<String, dynamic> m) {
    final off = _sec(m['offset']);

    final lines = <KLine>[];
    for (final raw in (m['lines'] as List? ?? const [])) {
      final l = raw as Map<String, dynamic>;

      final tokens = <KToken>[];
      for (final rt in (l['tokens'] as List? ?? const [])) {
        final t = rt as Map<String, dynamic>;
        tokens.add(KToken(
          text: t['t'] as String? ?? '',
          start: _sec(t['s']) + off,
          end: _sec(t['e']) + off,
          confidence: (t['c'] as num?)?.toDouble(),
        ));
      }

      if (tokens.isEmpty) continue;

      lines.add(KLine(
        tokens: tokens,
        translation: l['translation'] as String?,
        romanization: l['romanization'] as String?,
      ));
    }

    return KaraokeDoc(
      schema: (m['schema'] as num?)?.toInt() ?? 1,
      offset: off,
      lines: lines,
    );
  }

  static Future<KaraokeDoc> fromFile(File f) async {
    final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    return KaraokeDoc.fromJson(m);
  }

  bool get isEmpty => lines.isEmpty;

  bool get hasTranslation => lines.any((l) => l.translation != null);
  bool get hasRomanization => lines.any((l) => l.romanization != null);

  Duration get end => lines.isEmpty ? Duration.zero : lines.last.end;

  /// วรรคที่ควรแสดงตอนนี้
  ///
  /// คืน -1 เมื่ออยู่ก่อนวรรคแรกหรือหลังวรรคสุดท้าย
  /// ถ้าตกร่องระหว่างวรรค คืนวรรคถัดไปที่กำลังจะมาถึง
  /// เพื่อให้ผู้สวดเห็นล่วงหน้าว่าท่อนต่อไปคืออะไร
  int lineAt(Duration p) {
    if (lines.isEmpty) return -1;
    if (p < lines.first.start) return -1;
    if (p >= lines.last.end) return -1;

    var lo = 0, hi = lines.length - 1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (p < lines[mid].start) {
        hi = mid - 1;
      } else if (p >= lines[mid].end) {
        lo = mid + 1;
      } else {
        return mid;
      }
    }
    return lo < lines.length ? lo : -1;
  }
}
