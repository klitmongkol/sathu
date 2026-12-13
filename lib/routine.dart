// ═══════════════════════════════════════════════════════════════
//  PATH: lib/routine.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  กิจกรรมทางศาสนา — อ่านเป็นหนังสือสวดมนต์
//
//    { "schema":1, "pages":[
//        { "type":"cue",   "cue":"light", "title":"จุดธูปเทียน", "note":"…" },
//        { "type":"chant", "ref":"bthbuchaphraratntray" }
//    ]}
//
//  กิจกรรมไม่มีเนื้อหาของตัวเอง มีแต่รายการอ้างอิง
//  บทเดียวถูกอ้างถึงกี่กิจกรรมก็ได้ แก้ที่เดียวได้ผลทุกที่
//
//  ★ กฎที่ห้ามลืม ★
//  cue เป็นสตริง ไม่ใช่ enum — เซิร์ฟเพิ่มชนิดใหม่ได้ตลอดเวลา
//  โดยไม่ต้องรอแอปอัปเดต เจอชนิดที่ไม่รู้จักต้องแสดงตามปกติ
//  ด้วยไอคอนกลาง ๆ ห้ามข้ามหน้าและห้ามขึ้น error
// ═══════════════════════════════════════════════════════════════

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

/// หน้าหนึ่งในกิจกรรม
sealed class RoutinePage {
  const RoutinePage();

  static RoutinePage? fromJson(Map<String, dynamic> m) {
    switch (m['type'] as String?) {
      case 'chant':
        final ref = m['ref'] as String?;
        if (ref == null || ref.isEmpty) return null;
        // `repeat` ถูกยกเลิกตั้งแต่ v1.43.0 — จำนวนจบเป็นของตัวบท ไม่ใช่ของกิจกรรม
        // เวอร์ชันเก่ายังมีค้าง จึงไม่อ่านแต่ก็ไม่พัง
        return ChantPage(
          ref: ref,
          minutes: (m['minutes'] as num?)?.toInt(),
        );

      case 'cue':
        // `count` ถูกยกเลิกตั้งแต่ v1.38.0 จำนวนครั้งพิมพ์ต่อท้ายชื่อแทน
        // แต่เวอร์ชันเก่ายังมีค้าง จึงไม่อ่านแต่ก็ไม่พัง
        final img = m['image'];
        return CuePage(
          cue: m['cue'] as String? ?? '',
          title: m['title'] as String? ?? '',
          note: m['note'] as String?,
          // `seconds` มาก่อน ถ้าไม่มีค่อยดู `auto` ของเก่า
          seconds:
              ((m['seconds'] ?? m['auto']) as num?)?.toInt().clamp(0, 600),
          // รับได้ทั้งรหัสสตริงกับก้อน object เผื่อรูปแบบเก่า
          image: img is String
              ? img
              : (img is Map ? img['id'] as String? : null),
        );

      // ชนิดหน้าที่ยังไม่รู้จัก — ข้ามได้ ต่างจาก cue ที่ไม่รู้จัก
      // เพราะไม่รู้ว่าต้องวาดอะไร ไม่มีแม้แต่ title ที่รับประกันว่ามี
      default:
        return null;
    }
  }
}

/// หน้าที่ชี้ไปบทสวดที่มีอยู่แล้ว
/// หน้าที่ชี้ไปเนื้อหาอื่น
///
/// `type` บอกแค่ว่า "หน้านี้ชี้ไปเนื้อหาอื่น" ไม่ได้บอกชนิดของเนื้อหา
/// ต้องดู kind ของ ref เอง ซึ่งตรงกับหลักที่แอปยึดอยู่แล้ว
/// ว่าเปิดไฟล์แล้วดูข้างในดีกว่าเชื่อป้ายชนิด
class ChantPage extends RoutinePage {
  final String ref;

  /// ความยาวที่เลือกจาก variants ของบทวิปัสสนา — ไม่ใช่จำนวนรอบ
  /// มีเฉพาะหน้าที่ชี้ไปวิปัสสนา
  final int? minutes;

  const ChantPage({required this.ref, this.minutes});
}

/// หน้าจังหวะพิธี — ไม่มีเสียง ไม่มีเนื้อหา มีแต่ข้อความบอก
class CuePage extends RoutinePage {
  final String cue;
  final String title;
  final String? note;

  /// เวลาที่จะม้วนหน้าเอง หน่วยวินาที — ชื่อในสัญญาคือ `seconds` (v1.47.0)
  ///
  /// ชื่อเดิมคือ `auto` ซึ่งอ่านเป็นคำถามใช่/ไม่ใช่ได้ ทำให้เคยตีความผิดกันมาแล้ว
  /// เวอร์ชันที่เผยแพร่ไปแล้วยังเป็น `auto` เพราะแก้ย้อนหลังไม่ได้
  /// ตัวอ่านจึงรับทั้งสองคีย์ไปก่อน
  ///
  /// ไม่มีค่า = ใช้ค่าตั้งต้นตามชนิดของจังหวะ แล้วม้วนเองเหมือนกัน
  ///
  /// เจ้าของโปรเจกต์ตัดสินใจแบบนี้ เพราะพิธีต้องเดินหน้าได้เองตลอด
  /// ผู้ใช้ที่กำลังกราบหรือจุดธูปไม่ได้ว่างมาแตะจอ
  /// ถ้าหน้าไหนไม่ขยับเลยจนกว่าจะมีคนปัด พิธีจะค้างอยู่ตรงนั้น
  ///
  /// ผู้ใช้ยังข้ามได้เองตลอดด้วยการแตะวงกลมหรือหูจับ
  /// ค่าที่เซิร์ฟส่งมาจึงเป็นตัวกำหนดจังหวะ ไม่ใช่ตัวบังคับ
  final int? seconds;

  /// รหัสภาพในวงกลม ชี้ไปรายการใน backdrops[] ของ /v1/list
  ///
  /// เก็บเป็นรหัสไม่ใช่ URL เพราะไฟล์เนื้อหาเป็นเวอร์ชันถาวรแก้ย้อนหลังไม่ได้
  /// ถ้าฝัง URL ลงไป วันที่ย้าย CDN ทุกเวอร์ชันเก่าจะชี้ที่อยู่ผิดตลอดกาล
  final String? image;

  const CuePage({
    required this.cue,
    required this.title,
    this.note,
    this.seconds,
    this.image,
  });

  /// ข้อความที่จะแสดง — เซิร์ฟรับประกันว่า title ไม่ว่าง
  /// แต่ยังกันไว้อีกชั้น เพราะไฟล์ในเครื่องอาจเป็นรุ่นเก่ากว่ากฎนั้น
  String get label => title.trim().isNotEmpty
      ? title
      : (_meta[cue] ?? 'จังหวะพิธี');

  /// ไฟล์ภาพของจังหวะนี้ — null คือชนิดที่แอปรุ่นนี้ไม่รู้จัก
  ///
  /// ชื่อไฟล์ใช้รหัสจังหวะตรง ๆ จึงไม่ต้องเก็บชื่อไฟล์ซ้ำในตาราง
  /// เช็คจากตารางก่อนเสมอ ไม่ประกอบพาธจากค่าที่เซิร์ฟส่งมาลอย ๆ
  /// เพราะชนิดใหม่ที่ยังไม่มีไฟล์จะกลายเป็นพาธที่หาไม่เจอ
  String? get asset => _meta.containsKey(cue) ? 'assets/cue/$cue.svg' : null;

  /// ไอคอนสำรองเมื่อเจอชนิดที่ไม่รู้จัก
  ///
  /// ★ ห้ามปล่อยว่างและห้ามขึ้น error ★ ตามกฎหัวไฟล์
  static const IconData fallbackIcon = Icons.spa_outlined;

  /// เวลาที่จะรอก่อนม้วนหน้าเอง
  ///
  /// ★ ทุกจังหวะพิธีม้วนเองเสมอ ไม่มีข้อยกเว้น ★
  ///
  /// ไม่มีหน้าไหนที่รอให้คนมากด เพราะคนที่กำลังกราบอยู่กับพื้น
  /// จุดธูปเทียน หรือวางมือถือไว้แล้วเดินไปทำอย่างอื่น ไม่ได้ว่างมาแตะจอ
  ///
  /// ถ้าเวลาสั้นไป เขาแค่กลับมาเจอหน้าถัดไปรออยู่ ซึ่งไม่เสียอะไร
  /// แต่ถ้าไม่ม้วนเลย พิธีจะค้างจนกว่าจะมีคนเดินกลับมากด
  ///
  /// เซิร์ฟส่งมาก็ใช้ของเซิร์ฟ ไม่ส่งหรือส่งศูนย์ก็เดาตามชนิดของจังหวะ
  Duration get dwell {
    final s =
        (seconds != null && seconds! > 0) ? seconds! : (_dwellDefault[cue] ?? 15);
    return Duration(seconds: s.clamp(3, 600));
  }

  /// ค่าตั้งต้นเมื่อเซิร์ฟไม่ได้กำหนด
  ///
  /// ใช้ค่าเดียวกันหมดไม่ได้ เพราะจุดธูปเทียนใช้เวลานานกว่าประนมมือหลายเท่า
  /// ค่าพวกนี้มาจากการประมาณเวลาที่ใช้จริงในพิธี
  static const Map<String, int> _dwellDefault = {
    'light': 30,
    'anjali': 8,
    'bow': 20,
    'stand': 8,
    'sit': 8,
    'walk': 90,
    'pour_water': 40,
    'silence': 60,
    'pause': 10,
  };

  /// ชนิดนี้เป็นชนิดที่แอปรุ่นนี้รู้จักไหม
  /// ใช้ตอนทดสอบเท่านั้น ไม่มีผลกับการแสดงผล
  bool get isKnown => _meta.containsKey(cue);

  /// ชนิดจังหวะที่แอปรุ่นนี้รู้จัก กับข้อความสำรองของแต่ละชนิด
  ///
  /// เรียงตามลำดับที่ใช้จริงในพิธี ไม่ใช่ตามตัวอักษร
  ///
  /// ★ คีย์ในตารางนี้ต้องมีไฟล์ assets/cue/<คีย์>.svg ครบทุกตัว ★
  /// เพิ่มคีย์โดยไม่ใส่ไฟล์ = หน้านั้นจะขึ้นช่องว่าง
  static const Map<String, String> _meta = {
    'light': 'จุดธูปเทียน',
    'anjali': 'ประนมมือ',
    'bow': 'กราบ',
    'stand': 'ยืนขึ้น',
    'sit': 'นั่งลง',
    'walk': 'เดินเวียนเทียน',
    'pour_water': 'กรวดน้ำ',
    'silence': 'นิ่งภาวนา',
    'pause': 'เว้นจังหวะ',
  };
}

class RoutineDoc {
  final int schema;
  final List<RoutinePage> pages;

  const RoutineDoc({required this.schema, required this.pages});

  factory RoutineDoc.fromJson(Map<String, dynamic> m) {
    final pages = <RoutinePage>[];

    for (final raw in (m['pages'] as List? ?? const [])) {
      final p = RoutinePage.fromJson((raw as Map).cast<String, dynamic>());
      if (p != null) pages.add(p);
    }

    // ไม่มี pages = ไฟล์รุ่นเก่าที่มีแต่ steps
    // แปลงให้ใช้ได้ ผู้ใช้จะเห็นแต่หน้าบท ไม่มีหน้าจังหวะพิธี
    // ซึ่งดีกว่าเปิดแล้วว่างเปล่า
    if (pages.isEmpty) {
      for (final raw in (m['steps'] as List? ?? const [])) {
        final s = (raw as Map).cast<String, dynamic>();
        final id = s['id'] as String?;
        if (id == null) continue;
        pages.add(ChantPage(ref: id));
      }
    }

    return RoutineDoc(
      schema: (m['schema'] as num?)?.toInt() ?? 1,
      pages: pages,
    );
  }

  static Future<RoutineDoc> fromFile(File f) async {
    final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    return RoutineDoc.fromJson(m);
  }

  bool get isEmpty => pages.isEmpty;

  int get length => pages.length;

  /// id ของบททั้งหมดที่กิจกรรมนี้ต้องใช้ — ใช้เช็คว่าโหลดครบหรือยัง
  Set<String> get refs => pages.whereType<ChantPage>().map((p) => p.ref).toSet();
}
