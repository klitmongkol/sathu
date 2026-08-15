// ═══════════════════════════════════════════════════════════════
//  PATH: lib/karaoke.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  อ่านไฟล์เนื้อหาที่ /v1/list ชี้ไปที่ data.url
//
//  รูปแบบจริงที่เซิร์ฟส่งมา (schema 1)
//    { "schema":1, "offset":0, "lines":[
//        { "start":0.425, "end":9.451, "tokens":[
//            {"t":"สะ","s":1.35,"e":1.74}, ...
//        ]}
//    ]}
//
//  หน่วยเวลาเป็น "วินาที" ทศนิยม 3 ตำแหน่ง
//  ในแอปแปลงเป็น Duration ทันทีตั้งแต่ตอน parse
//  จะได้ไม่ต้องคูณ 1000 กระจายอยู่ทั่วโค้ด
//
//  token ที่ t เป็นค่าว่าง = ช่วงหายใจ/ดนตรีคั่น
//  เก็บไว้เพื่อให้ไทม์ไลน์ต่อเนื่อง แต่ไม่ต้องวาด
// ═══════════════════════════════════════════════════════════════

import 'dart:convert';
import 'dart:io';

/// หนึ่งพยางค์ที่ไฮไลต์ได้
class KToken {
  final String text;
  final Duration start;
  final Duration end;

  const KToken({required this.text, required this.start, required this.end});

  /// ช่วงเงียบ — ไม่ต้องแสดงผล
  bool get isGap => text.trim().isEmpty;

  bool covers(Duration p) => p >= start && p < end;
}

/// หนึ่งบรรทัดที่แสดงบนจอ
class KLine {
  final Duration start;
  final Duration end;
  final List<KToken> tokens;

  /// พยางค์ที่มองเห็นจริง (ตัดช่วงเงียบออกแล้ว)
  final List<KToken> visible;

  /// ข้อความเต็มของบรรทัด — ประกอบจาก token
  final String text;

  KLine({required this.start, required this.end, required this.tokens})
      : visible = tokens.where((t) => !t.isGap).toList(),
        text = tokens.where((t) => !t.isGap).map((t) => t.text).join('');

  bool covers(Duration p) => p >= start && p < end;
}

class KaraokeDoc {
  final int schema;

  /// เลื่อนเวลาทั้งไฟล์ — ใช้เวลาเสียงถูกตัดหัวใหม่
  /// แต่ยังไม่อยากไล่แก้ทุก timestamp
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
        ));
      }

      lines.add(KLine(
        start: _sec(l['start']) + off,
        end: _sec(l['end']) + off,
        tokens: tokens,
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

  /// เวลาสิ้นสุดของบทสวด — อาจสั้นกว่าไฟล์เสียงถ้ามีหางเงียบ
  Duration get end => lines.isEmpty ? Duration.zero : lines.last.end;

  /// บรรทัดที่ควรแสดงตอนนี้
  ///
  /// คืน -1 เมื่ออยู่ก่อนบรรทัดแรกหรือหลังบรรทัดสุดท้าย
  /// ถ้าตกร่องระหว่างบรรทัด จะคืนบรรทัดถัดไปที่กำลังจะมาถึง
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
    // อยู่ในช่องว่างระหว่างบรรทัด — lo คือบรรทัดถัดไป
    return lo < lines.length ? lo : -1;
  }

  /// พยางค์ที่ควรไฮไลต์ในบรรทัดนั้น
  /// คืน -1 ถ้ายังไม่ถึงพยางค์แรก
  int tokenAt(int lineIndex, Duration p) {
    if (lineIndex < 0 || lineIndex >= lines.length) return -1;
    final vis = lines[lineIndex].visible;
    for (var i = vis.length - 1; i >= 0; i--) {
      if (p >= vis[i].start) return i;
    }
    return -1;
  }
}
