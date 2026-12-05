// ═══════════════════════════════════════════════════════════════
//  PATH: lib/mine.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  ของที่ผู้ใช้สร้างเอง — เก็บในเครื่องล้วน ไม่เกี่ยวกับเซิร์ฟเวอร์
//
//  สองอย่าง
//    บทสวดของฉัน     ข้อความล้วน รูปแบบไฟล์เดียวกับ TextDoc เป๊ะ
//    กิจกรรมของฉัน    ลำดับขั้นตอน รูปแบบเดียวกับ RoutineDoc เป๊ะ
//
//  ★ เหตุผลที่ยึดรูปแบบเดิมทั้งสองอย่าง ★
//  ตัวอ่านที่มีอยู่แล้วเปิดไฟล์พวกนี้ได้ทันทีโดยไม่ต้องแก้
//  ไม่ต้องเขียนตัวอ่านคู่ขนานที่จะเพี้ยนจากกันในวันข้างหน้า
//
//  ★ ที่เก็บแยกคนละโฟลเดอร์กับของเซิร์ฟ ★
//    <เอกสารแอป>/sathu/content/   ของที่โหลดจากเซิร์ฟ  ลบทิ้งได้ตลอด
//    <เอกสารแอป>/sathu/mine/      ของผู้ใช้             ห้ามแตะ
//  Storage.wipe() กับ repairEntries() ทำงานใน content เท่านั้น
//  จึงไม่มีทางลบของผู้ใช้โดยบังเอิญ
//
//  ★ ข้อมูลอยู่ในเครื่องนี้เท่านั้น ★
//  เจ้าของโปรเจกต์ตัดสินใจแล้วว่ายอมให้หายเมื่อลบแอป
//  ไม่มีการสำรองขึ้นเซิร์ฟ และไม่มีบัญชีผู้ใช้
// ═══════════════════════════════════════════════════════════════

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

// ══════════════ บทสวดของผู้ใช้ ══════════════

/// บทหนึ่งบทที่ผู้ใช้เขียนเอง
///
/// เนื้อหาจริงไม่ได้อยู่ในนี้ อยู่ในไฟล์ของตัวเองแยกต่างหาก
/// คลาสนี้เก็บแค่ป้ายชื่อกับวันเวลา เพื่อให้หน้ารายการโหลดเร็ว
/// โดยไม่ต้องเปิดอ่านทุกไฟล์
class MineChant {
  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// จำนวนวรรค — เก็บไว้โชว์ใต้ชื่อในหน้ารายการ
  /// นับตอนบันทึก จะได้ไม่ต้องเปิดไฟล์ตอนวาดรายการ
  final int verses;

  /// บทนี้คัดมาจากบทไหนในแคตตาล็อก — พิมพ์เองก็เป็น null
  /// เก็บไว้เพื่อบอกที่มาให้ผู้ใช้เห็น ไม่ได้ใช้ผูกอะไร
  final String? fromRef;

  /// หมวดที่ผู้ใช้ตั้งเอง — ว่างแปลว่ายังไม่ได้จัดหมวด
  ///
  /// ★ ไม่เกี่ยวกับหมวดย่อยของเซิร์ฟเลย ★
  /// ไม่มี id ไม่มีการลงทะเบียน เป็นแค่ชื่อที่ผู้ใช้พิมพ์
  /// หมวดจึงเกิดเองเมื่อมีบทแรกที่ใช้ชื่อนั้น
  /// และหายเองเมื่อบทสุดท้ายย้ายออก
  final String category;

  const MineChant({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.verses,
    this.category = '',
    this.fromRef,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'verses': verses,
        if (category.isNotEmpty) 'category': category,
        if (fromRef != null) 'from_ref': fromRef,
      };

  factory MineChant.fromJson(Map<String, dynamic> m) => MineChant(
        id: m['id'] as String,
        title: (m['title'] as String? ?? '').trim(),
        createdAt: _date(m['created_at']),
        updatedAt: _date(m['updated_at']),
        verses: (m['verses'] as num?)?.toInt() ?? 0,
        category: (m['category'] as String? ?? '').trim(),
        fromRef: m['from_ref'] as String?,
      );

  MineChant copyWith({
    String? title,
    DateTime? updatedAt,
    int? verses,
    String? category,
  }) =>
      MineChant(
        id: id,
        title: title ?? this.title,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        verses: verses ?? this.verses,
        category: category ?? this.category,
        fromRef: fromRef,
      );
}

// ══════════════ กิจกรรมของผู้ใช้ ══════════════

/// ขั้นตอนหนึ่งในกิจกรรมที่ผู้ใช้ประกอบเอง
///
/// สองชนิดเท่านั้น ตรงกับที่ RoutineDoc รองรับ
///   chant  อ้างถึงบท — ของเซิร์ฟใช้ id ตรง ๆ ของผู้ใช้ขึ้นต้นด้วย mine:
///   cue    จังหวะพิธี — กราบ ประนมมือ กรวดน้ำ ฯลฯ
class MineStep {
  final String type;

  /// สำหรับ type = chant
  final String? ref;

  /// ชื่อที่แสดงในหน้าประกอบลำดับ — ไม่ได้เขียนลงไฟล์กิจกรรม
  /// เพราะชื่อบทที่แท้จริงมาจากแคตตาล็อกหรือจากบทของผู้ใช้
  /// เก็บไว้เพื่อให้รายการอ่านง่ายตอนบทยังไม่ได้โหลด
  final String? refLabel;

  /// สำหรับ type = cue
  final String? cue;
  final String? title;
  final String? note;
  final int? seconds;

  const MineStep({
    required this.type,
    this.ref,
    this.refLabel,
    this.cue,
    this.title,
    this.note,
    this.seconds,
  });

  const MineStep.chant(String id, {String? label})
      : type = 'chant',
        ref = id,
        refLabel = label,
        cue = null,
        title = null,
        note = null,
        seconds = null;

  const MineStep.cue(
    String kind, {
    required String label,
    String? detail,
    int? dwell,
  })  : type = 'cue',
        ref = null,
        refLabel = null,
        cue = kind,
        title = label,
        note = detail,
        seconds = dwell;

  bool get isChant => type == 'chant';

  Map<String, dynamic> toJson() => {
        'type': type,
        if (ref != null) 'ref': ref,
        if (refLabel != null) 'ref_label': refLabel,
        if (cue != null) 'cue': cue,
        if (title != null) 'title': title,
        if (note != null) 'note': note,
        if (seconds != null) 'seconds': seconds,
      };

  factory MineStep.fromJson(Map<String, dynamic> m) => MineStep(
        type: m['type'] as String? ?? 'cue',
        ref: m['ref'] as String?,
        refLabel: m['ref_label'] as String?,
        cue: m['cue'] as String?,
        title: m['title'] as String?,
        note: m['note'] as String?,
        seconds: (m['seconds'] as num?)?.toInt(),
      );

  MineStep copyWith({String? title, String? note, int? seconds}) => MineStep(
        type: type,
        ref: ref,
        refLabel: refLabel,
        cue: cue,
        title: title ?? this.title,
        note: note ?? this.note,
        seconds: seconds ?? this.seconds,
      );
}

/// กิจกรรมหนึ่งชุดที่ผู้ใช้ประกอบเอง
class MineRoutine {
  final String id;
  final String title;
  final List<MineStep> steps;
  final DateTime createdAt;
  final DateTime updatedAt;

  const MineRoutine({
    required this.id,
    required this.title,
    required this.steps,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'steps': steps.map((s) => s.toJson()).toList(),
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory MineRoutine.fromJson(Map<String, dynamic> m) => MineRoutine(
        id: m['id'] as String,
        title: (m['title'] as String? ?? '').trim(),
        steps: ((m['steps'] as List?) ?? const [])
            .map((x) => MineStep.fromJson((x as Map).cast<String, dynamic>()))
            .toList(),
        createdAt: _date(m['created_at']),
        updatedAt: _date(m['updated_at']),
      );

  MineRoutine copyWith({
    String? title,
    List<MineStep>? steps,
    DateTime? updatedAt,
  }) =>
      MineRoutine(
        id: id,
        title: title ?? this.title,
        steps: steps ?? this.steps,
        createdAt: createdAt,
        updatedAt: updatedAt ?? DateTime.now(),
      );

  /// แปลงเป็นไฟล์รูปแบบ RoutineDoc ที่ตัวอ่านเดิมเปิดได้
  ///
  /// ★ ห้ามใส่ฟิลด์แปลกปลอม ★
  /// ตัวอ่านข้ามฟิลด์ที่ไม่รู้จักอยู่แล้ว แต่ไฟล์ที่หน้าตาเหมือนของเซิร์ฟ
  /// ทุกประการคือสิ่งที่ทำให้มั่นใจได้ว่าอ่านได้เหมือนกันจริง
  Map<String, dynamic> toRoutineDoc() => {
        'schema': 1,
        'pages': [
          for (final s in steps)
            if (s.isChant)
              {'type': 'chant', 'ref': s.ref}
            else
              {
                'type': 'cue',
                'cue': s.cue,
                'title': s.title ?? '',
                if (s.note != null && s.note!.isNotEmpty) 'note': s.note,
                if (s.seconds != null) 'seconds': s.seconds,
              }
        ],
      };

  /// เวลาโดยประมาณทั้งกิจกรรม — ใช้โชว์ใต้ชื่อในหน้ารายการ
  ///
  /// จังหวะพิธีรู้เวลาแน่นอน ส่วนบทเดาไม่ได้เพราะขึ้นกับคนอ่าน
  /// จึงตีเป็นบทละสองนาที ซึ่งเป็นค่าที่พอบอกสเกลได้ว่าสั้นหรือยาว
  Duration get roughLength {
    var sec = 0;
    for (final s in steps) {
      sec += s.isChant ? 120 : (s.seconds ?? 15);
    }
    return Duration(seconds: sec);
  }
}

// ══════════════ จังหวะพิธีที่เลือกได้ ══════════════

/// รายการจังหวะที่ให้ผู้ใช้เลือก พร้อมเวลาตั้งต้น
///
/// ★ ต้องตรงกับตารางใน lib/routine.dart ★
/// ที่นั่นเป็นฝั่งแสดงผลและรับชนิดใหม่จากเซิร์ฟได้ตลอด
/// ที่นี่เป็นฝั่งให้เลือก จึงเป็นรายการปิดโดยตั้งใจ
/// ผู้ใช้เลือกได้เฉพาะชนิดที่แอปรุ่นนี้วาดไอคอนให้ได้แน่ ๆ
const mineCueKinds = <({String cue, String label, int seconds})>[
  (cue: 'light', label: 'จุดธูปเทียน', seconds: 30),
  (cue: 'anjali', label: 'ประนมมือ', seconds: 8),
  (cue: 'bow', label: 'กราบ', seconds: 20),
  (cue: 'stand', label: 'ยืนขึ้น', seconds: 8),
  (cue: 'sit', label: 'นั่งลง', seconds: 8),
  (cue: 'walk', label: 'เดินเวียนเทียน', seconds: 90),
  (cue: 'pour_water', label: 'กรวดน้ำ', seconds: 40),
  (cue: 'silence', label: 'นิ่งภาวนา', seconds: 60),
  (cue: 'pause', label: 'เว้นจังหวะ', seconds: 10),
];

// ══════════════ คลังเก็บ ══════════════

/// คำนำหน้าของบทที่ผู้ใช้สร้างเอง
///
/// ★ เซิร์ฟไม่มีทางใช้รูปแบบนี้ ★
/// id ของเซิร์ฟเป็น slug ภาษาอังกฤษล้วน ไม่มีเครื่องหมาย :
/// การมีคำนำหน้าทำให้แยกออกได้ทันทีโดยไม่ต้องเปิดดูว่ามีไฟล์อยู่ไหม
const kMinePrefix = 'mine:';

bool isMineRef(String ref) => ref.startsWith(kMinePrefix);

String mineIdOf(String ref) =>
    isMineRef(ref) ? ref.substring(kMinePrefix.length) : ref;

/// อ่านเขียนของที่ผู้ใช้สร้างเอง
///
/// เป็น ChangeNotifier เพราะหน้ารายการต้องอัปเดตทันทีที่บันทึก
/// โดยไม่ต้องถอยออกมาแล้วเข้าใหม่
class MineStore extends ChangeNotifier {
  late final Directory dir;
  late final File indexFile;

  final List<MineChant> chants = [];
  final List<MineRoutine> routines = [];

  bool _ready = false;
  bool get isReady => _ready;

  Future<void> init() async {
    final base = await getApplicationDocumentsDirectory();
    dir = Directory('${base.path}/sathu/mine');
    indexFile = File('${dir.path}/index.json');
    if (!await dir.exists()) await dir.create(recursive: true);
    await load();
    _ready = true;
    notifyListeners();
  }

  File chantFile(String id) => File('${dir.path}/chant-$id.json');

  Future<void> load() async {
    chants.clear();
    routines.clear();
    if (!await indexFile.exists()) return;
    try {
      final m = jsonDecode(await indexFile.readAsString());
      if (m is! Map) return;
      final j = m.cast<String, dynamic>();

      for (final raw in (j['chants'] as List?) ?? const []) {
        try {
          chants.add(MineChant.fromJson((raw as Map).cast<String, dynamic>()));
        } catch (_) {
          // แถวเดียวพังไม่ควรทำให้ทั้งคลังหาย ข้ามไปอ่านแถวถัดไป
        }
      }
      for (final raw in (j['routines'] as List?) ?? const []) {
        try {
          routines
              .add(MineRoutine.fromJson((raw as Map).cast<String, dynamic>()));
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('อ่านคลังของฉันไม่สำเร็จ ใช้คลังว่างแทน: $e');
    }
  }

  /// เขียนสารบัญลงดิสก์
  ///
  /// เขียนไฟล์ชั่วคราวก่อนแล้วค่อยเปลี่ยนชื่อทับ
  /// ถ้าแอปถูกฆ่ากลางคัน สารบัญเดิมยังอยู่ครบ ไม่กลายเป็นไฟล์พัง
  Future<void> save() async {
    final tmp = File('${indexFile.path}.tmp');
    final body = const JsonEncoder.withIndent('  ').convert({
      'schema': 1,
      'chants': chants.map((c) => c.toJson()).toList(),
      'routines': routines.map((r) => r.toJson()).toList(),
    });
    await tmp.writeAsString(body, flush: true);
    await tmp.rename(indexFile.path);
    notifyListeners();
  }

  // ── บทสวด ──

  /// รายชื่อหมวดที่มีบทอยู่จริง เรียงตามชื่อ
  ///
  /// ★ ไม่เก็บรายการหมวดแยกเป็นของตัวเอง ★
  /// คำนวณจากบททั้งหมดทุกครั้ง หมวดที่ไม่มีบทจึงไม่มีทางค้างอยู่
  /// ผู้ใช้ย้ายบทสุดท้ายออกเมื่อไหร่ หมวดนั้นหายทันทีโดยไม่ต้องตามลบ
  List<String> get chantCategories {
    final set = <String>{};
    for (final c in chants) {
      if (c.category.isNotEmpty) set.add(c.category);
    }
    final list = set.toList()..sort((a, b) => a.compareTo(b));
    return list;
  }

  /// บททั้งหมดในหมวดหนึ่ง — ส่งค่าว่างมาคือกลุ่มที่ยังไม่ได้จัดหมวด
  List<MineChant> chantsIn(String category) =>
      chants.where((c) => c.category == category).toList();

  /// มีบทที่ยังไม่ได้จัดหมวดอยู่ไหม
  bool get hasUnfiled => chants.any((c) => c.category.isEmpty);

  MineChant? chantById(String id) {
    final hit = chants.where((c) => c.id == id);
    return hit.isEmpty ? null : hit.first;
  }

  /// อ่านเนื้อหาบท — คืนรูปแบบเดียวกับ TextDoc
  ///
  /// ★ ไม่ trim ตัว text กับ translation ★
  /// บรรทัดว่างคือตัวแบ่งแผ่น และจำนวนบรรทัดสองฝั่งต้องเท่ากัน
  /// การตัดช่องว่างหัวท้ายทำให้แผ่นแรกหรือแผ่นสุดท้ายหายได้
  Future<({String text, String? translation, String? romanization})>
      readChant(String id) async {
    final f = chantFile(id);
    const empty = (text: '', translation: null, romanization: null);
    if (!await f.exists()) return empty;
    try {
      final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      final tr = m['translation'] as String?;
      final ro = m['romanization'] as String?;
      return (
        text: m['text'] as String? ?? '',
        translation: (tr == null || tr.trim().isEmpty) ? null : tr,
        romanization: (ro == null || ro.trim().isEmpty) ? null : ro,
      );
    } catch (_) {
      return empty;
    }
  }

  /// สร้างหรือแก้บท — ส่ง id เดิมมาคือแก้ ไม่ส่งคือสร้างใหม่
  Future<String> saveChant({
    String? id,
    required String title,
    required String text,
    String? translation,
    String? romanization,
    String? category,
    String? fromRef,
  }) async {
    final now = DateTime.now();
    final key = id ?? _newId();

    // ── ไฟล์เนื้อหา ──
    // รูปแบบตรงกับ TextDoc เป๊ะ ตัวอ่านเดิมจึงเปิดได้โดยไม่ต้องแก้
    // ★ ห้าม trim ตัว text กับ translation ★
    // บรรทัดว่างคือตัวแบ่งแผ่น และสองฝั่งต้องมีจำนวนบรรทัดเท่ากันเสมอ
    final tr = translation;
    final ro = romanization?.trim();
    final f = chantFile(key);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(
      jsonEncode({
        'schema': 1,
        'text': text,
        'translation': (tr == null || tr.trim().isEmpty) ? '' : tr,
        'romanization': (ro == null || ro.isEmpty) ? '' : ro,
      }),
      flush: true,
    );
    await tmp.rename(f.path);

    final verses = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .length;

    final old = id == null ? null : chantById(id);
    final entry = MineChant(
      id: key,
      title: title.trim().isEmpty ? 'บทไม่มีชื่อ' : title.trim(),
      createdAt: old?.createdAt ?? now,
      updatedAt: now,
      verses: verses,
      category: (category ?? old?.category ?? '').trim(),
      fromRef: fromRef ?? old?.fromRef,
    );

    chants.removeWhere((c) => c.id == key);
    chants.insert(0, entry);
    await save();
    return key;
  }

  Future<void> deleteChant(String id) async {
    chants.removeWhere((c) => c.id == id);

    // ลบไฟล์เนื้อหาด้วย ไม่ปล่อยค้างกินที่
    final f = chantFile(id);
    if (await f.exists()) {
      try {
        await f.delete();
      } catch (_) {}
    }

    // ── กิจกรรมที่อ้างถึงบทนี้ ──
    //
    // ตัดขั้นตอนนั้นออกจากทุกกิจกรรม ไม่ปล่อยให้เหลือหน้าที่เปิดไม่ได้
    // เจตนาของผู้ใช้คือไม่อยากได้บทนี้แล้ว การเก็บหน้าว่างไว้ไม่ช่วยอะไร
    final ref = '$kMinePrefix$id';
    for (var i = 0; i < routines.length; i++) {
      final r = routines[i];
      if (!r.steps.any((s) => s.ref == ref)) continue;
      routines[i] = r.copyWith(
        steps: r.steps.where((s) => s.ref != ref).toList(),
      );
    }

    await save();
  }

  /// ทำสำเนาบท — ใช้ทั้งปุ่มทำซ้ำ และปุ่มคัดลอกบทของเซิร์ฟมาแก้
  Future<String> duplicateChant(String id) async {
    final src = chantById(id);
    if (src == null) return id;
    final body = await readChant(id);
    return saveChant(
      title: '${src.title} (สำเนา)',
      text: body.text,
      translation: body.translation,
      romanization: body.romanization,
      category: src.category,
      fromRef: src.fromRef,
    );
  }

  // ── กิจกรรม ──

  MineRoutine? routineById(String id) {
    final hit = routines.where((r) => r.id == id);
    return hit.isEmpty ? null : hit.first;
  }

  Future<String> saveRoutine({
    String? id,
    required String title,
    required List<MineStep> steps,
  }) async {
    final now = DateTime.now();
    final key = id ?? _newId();
    final old = id == null ? null : routineById(id);

    final entry = MineRoutine(
      id: key,
      title: title.trim().isEmpty ? 'กิจกรรมไม่มีชื่อ' : title.trim(),
      steps: List.of(steps),
      createdAt: old?.createdAt ?? now,
      updatedAt: now,
    );

    routines.removeWhere((r) => r.id == key);
    routines.insert(0, entry);
    await save();
    return key;
  }

  Future<void> deleteRoutine(String id) async {
    routines.removeWhere((r) => r.id == id);
    await save();
  }

  /// รหัสสั้นที่ไม่ซ้ำ
  ///
  /// เวลาเป็นฐาน 36 บวกสุ่มสี่ตัว — อ่านง่ายพอที่จะดีบักได้
  /// และไม่ชนกันแม้สร้างรัว ๆ ในวินาทีเดียวกัน
  String _newId() {
    final t = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    final r = Random();
    const abc = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final tail =
        List.generate(4, (_) => abc[r.nextInt(abc.length)]).join();
    return '$t$tail';
  }
}

DateTime _date(Object? v) {
  if (v is String) return DateTime.tryParse(v) ?? DateTime.now();
  return DateTime.now();
}
