// ═══════════════════════════════════════════════════════════════
//  PATH: lib/notes.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  โน้ตที่ผู้ใช้ปักไว้กับวันในปฏิทิน
//
//  ═══ อยู่ในเครื่องล้วน ไม่ขึ้นเซิร์ฟ ═══
//
//  กฎเดียวกับคลัง "ของฉัน" — ไม่มี import http ไม่มี import sync.dart
//  ถ้าวันหนึ่งมีใครเติมเข้ามา แปลว่าผิดคำสั่งเจ้าของ
//
//  ★ เก็บนอกโฟลเดอร์ content ★
//
//  โฟลเดอร์ <docs>/sathu/content เป็นของเซิร์ฟ
//  wipe() กับ repairEntries() กวาดทิ้งได้ทุกเมื่อตอนซิงก์
//  โน้ตของผู้ใช้อยู่ <docs>/sathu/notes จึงไม่โดนกวาด
//
//  ★ ผูกกับวันที่ ไม่ผูกกับชื่อเหตุการณ์ ★
//
//  โน้ตวันที่ 2026-07-29 ต้องอยู่ที่ 2026-07-29 ตลอดไป
//  แม้ฝั่งเซิร์ฟจะแก้ป้าย "วันอาสาฬหบูชา" เป็นอย่างอื่นในภายหลัง
//  ชื่อเหตุการณ์เป็นข้อความที่แก้ได้ วันที่ไม่ใช่
//
//  ★ หนึ่งไฟล์ต่อหนึ่งโน้ต ★
//
//  ไม่รวมเป็นไฟล์เดียว เพราะไฟล์เดียวพังตอนเขียน = โน้ตหายทั้งหมด
//  แยกไฟล์แล้วพังก็เสียแค่อันเดียว และอันที่พังจะถูกข้ามตอนอ่าน
// ═══════════════════════════════════════════════════════════════

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// ไม่เตือนล่วงหน้า
///
/// ★ ไม่ได้แปลว่าไม่เตือนเลย ★
/// การเตือนตอน ๐๐:๐๑ ของวันจริงยังทำงานอยู่เสมอ
const int kNoteNoLead = -1;

/// ตัวเลือกสำเร็จรูปของการเตือนล่วงหน้า
const List<int> kNoteLeadChoices = [kNoteNoLead, 1, 3, 7];

/// โน้ตหนึ่งอัน
class DayNote {
  final String id;

  /// YYYY-MM-DD ตามเวลาไทย แบบเดียวกับที่เซิร์ฟส่งมา
  final String date;

  final String text;

  /// เตือนล่วงหน้ากี่วัน — -1 คือไม่เตือนล่วงหน้า
  final int leadDays;

  final DateTime createdAt;
  final DateTime updatedAt;

  const DayNote({
    required this.id,
    required this.date,
    required this.text,
    required this.leadDays,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get hasLead => leadDays > 0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'text': text,
        'lead_days': leadDays,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  static DayNote? fromJson(Map<String, dynamic> m) {
    final id = m['id'] as String? ?? '';
    final date = m['date'] as String? ?? '';
    // ไม่มี id หรือไม่มีวันที่ = ไฟล์เสีย ข้ามไป ไม่ใช่สร้างค่าปลอมขึ้นมาแทน
    if (id.isEmpty || date.length != 10) return null;

    DateTime at(String key) =>
        DateTime.tryParse(m[key] as String? ?? '') ?? DateTime(2000);

    return DayNote(
      id: id,
      date: date,
      text: m['text'] as String? ?? '',
      leadDays: (m['lead_days'] as num?)?.toInt() ?? kNoteNoLead,
      createdAt: at('created_at'),
      updatedAt: at('updated_at'),
    );
  }
}

class NoteStore extends ChangeNotifier {
  Directory? _dir;

  /// จัดกลุ่มตามวันที่ไว้เลย เพราะหน้าปฏิทินถามเป็นรายวันตลอด
  ///
  /// หน้ารายปีถามวันละครั้งคูณสามร้อยกว่าวันต่อการวาดหนึ่งรอบ
  /// ถ้าไล่ลิสต์ทั้งหมดทุกครั้งจะช้าจนเห็นได้
  final Map<String, List<DayNote>> _byDate = {};

  bool _loaded = false;
  bool get loaded => _loaded;

  /// จำนวนโน้ตทั้งหมด
  int get total {
    var n = 0;
    for (final v in _byDate.values) {
      n += v.length;
    }
    return n;
  }

  Future<void> init() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/sathu/notes');
    if (!await dir.exists()) await dir.create(recursive: true);
    _dir = dir;

    _byDate.clear();

    await for (final f in dir.list()) {
      if (f is! File || !f.path.endsWith('.json')) continue;
      try {
        final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        final note = DayNote.fromJson(m);
        // ไฟล์เสียก็ข้าม ไม่ลบทิ้ง เผื่อกู้เองได้ภายหลัง
        if (note == null) continue;
        _byDate.putIfAbsent(note.date, () => []).add(note);
      } catch (e) {
        debugPrint('อ่านโน้ต ${f.path} ไม่สำเร็จ: $e');
      }
    }

    for (final v in _byDate.values) {
      v.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }

    _loaded = true;
    notifyListeners();
  }

  /// โน้ตของวันนั้น เรียงตามเวลาที่สร้าง
  List<DayNote> notesOn(String date) => _byDate[date] ?? const [];

  int countOn(String date) => _byDate[date]?.length ?? 0;

  bool hasNote(String date) => (_byDate[date]?.isNotEmpty) ?? false;

  /// ทุกวันที่มีโน้ต — หน้ารายปีใช้หาว่าวันธรรมดาวันไหนต้องโผล่ขึ้นมา
  Set<String> get datesWithNotes => _byDate.keys.toSet();

  /// โน้ตทั้งหมด — ตัวตั้งเตือนใช้
  List<DayNote> get all {
    final out = <DayNote>[];
    for (final v in _byDate.values) {
      out.addAll(v);
    }
    out.sort((a, b) => a.date.compareTo(b.date));
    return out;
  }

  /// จำนวนโน้ตในปีนั้น — หัวหน้ารายปีใช้
  int countInYear(int year) {
    final prefix = '$year-';
    var n = 0;
    _byDate.forEach((k, v) {
      if (k.startsWith(prefix)) n += v.length;
    });
    return n;
  }

  /// บันทึกโน้ต — ไม่ส่ง id มาคือสร้างใหม่
  ///
  /// คืนรหัสโน้ต เผื่อหน้าจอต้องใช้ต่อ
  Future<String> save({
    String? id,
    required String date,
    required String text,
    required int leadDays,
  }) async {
    final dir = _dir;
    if (dir == null) throw StateError('ยังไม่ได้เปิดคลังโน้ต');

    final now = DateTime.now();
    final old = id == null ? null : _find(id);

    final note = DayNote(
      id: id ?? _newId(),
      date: date,
      // ★ ห้าม trim เกินกว่าหัวท้าย ★
      // ผู้ใช้อาจเว้นบรรทัดคั่นความคิดไว้เอง
      text: text.trim(),
      leadDays: leadDays,
      createdAt: old?.createdAt ?? now,
      updatedAt: now,
    );

    await File('${dir.path}/${note.id}.json')
        .writeAsString(jsonEncode(note.toJson()));

    // ย้ายวันได้ด้วย จึงต้องถอดออกจากวันเดิมก่อนเสมอ
    if (old != null) _detach(old);
    _byDate.putIfAbsent(note.date, () => []).add(note);
    _byDate[note.date]!.sort((a, b) => a.createdAt.compareTo(b.createdAt));

    notifyListeners();
    return note.id;
  }

  Future<void> remove(String id) async {
    final dir = _dir;
    final note = _find(id);
    if (note == null) return;

    _detach(note);

    if (dir != null) {
      try {
        final f = File('${dir.path}/$id.json');
        if (await f.exists()) await f.delete();
      } catch (e) {
        // ลบไฟล์ไม่ได้ก็ยังลบออกจากหน่วยความจำไปแล้ว
        // รอบหน้าที่เปิดแอปมันจะกลับมา ซึ่งดีกว่าค้างอยู่ทั้งที่ผู้ใช้สั่งลบ
        debugPrint('ลบไฟล์โน้ตไม่สำเร็จ: $e');
      }
    }

    notifyListeners();
  }

  DayNote? _find(String id) {
    for (final v in _byDate.values) {
      for (final n in v) {
        if (n.id == id) return n;
      }
    }
    return null;
  }

  void _detach(DayNote note) {
    final list = _byDate[note.date];
    if (list == null) return;
    list.removeWhere((n) => n.id == note.id);
    if (list.isEmpty) _byDate.remove(note.date);
  }

  static final _rnd = Random();

  /// รหัสโน้ต — เวลาบวกตัวสุ่ม
  ///
  /// เวลาอย่างเดียวไม่พอ ผู้ใช้กดสร้างสองอันในมิลลิวินาทีเดียวกันได้
  /// ถ้ารหัสซ้ำ ไฟล์จะทับกันแล้วโน้ตหายไปหนึ่งอันแบบเงียบ ๆ
  static String _newId() =>
      'n${DateTime.now().millisecondsSinceEpoch}'
      '${_rnd.nextInt(0x10000).toRadixString(16).padLeft(4, '0')}';
}
