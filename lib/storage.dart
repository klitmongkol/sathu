// ═══════════════════════════════════════════════════════════════
//  PATH: lib/storage.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  เก็บของลงเครื่อง
//
//    <app dir>/content/index.json          บันทึกว่ามีอะไรอยู่บ้าง
//    <app dir>/content/catalog.json        สำเนา /v1/list ล่าสุด
//    <app dir>/content/data/{id}.v{n}.json เนื้อหา
//    <app dir>/content/audio/{sha256}.m4a  ไฟล์เสียง
//
//  ตั้งชื่อไฟล์เสียงด้วย sha256 เหมือนฝั่งเซิร์ฟ
//  ผลคือถ้าแก้แค่ timestamp ของคาราโอเกะ เสียงไม่เปลี่ยน
//  hash เท่าเดิม → ไม่ต้องโหลดเสียงใหม่ โหลดแค่ JSON ไม่กี่สิบ KB
// ═══════════════════════════════════════════════════════════════

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

import 'models.dart';

class Storage {
  late final Directory root;
  late final Directory dataDir;
  late final Directory audioDir;
  late final File indexFile;

  /// สำเนาแคตตาล็อกล่าสุด
  ///
  /// จำเป็นเพราะ /v1/head บอกแค่ว่า revision เปลี่ยนไหม
  /// ถ้าเท่าเดิมเราจะไม่ดึง /v1/list เลย แต่ยังต้องรู้ว่ามีบทอะไรบ้าง
  /// ไม่มีไฟล์นี้ = เปิดแอปแบบออฟไลน์แล้วจอว่าง ทั้งที่ไฟล์อยู่ในเครื่องครบ
  late final File catalogFile;

  /// สวิตช์ฟีเจอร์ล่าสุดจาก /v1/head
  ///
  /// ต้องแยกจาก catalog.json เพราะ head เรียกได้แม้ revision ไม่เปลี่ยน
  /// และตอนนั้นเราจะไม่ได้ดึง /v1/list เลย
  late final File featuresFile;

  /// ภาพพื้นหลัง — ชุดกลางที่ทุกบทใช้ร่วมกัน
  /// ตั้งชื่อไฟล์ด้วย sha256 แบบเดียวกับไฟล์เสียง
  /// ภาพที่ถูกใช้ซ้ำในรอบถัดไปจึงไม่ต้องโหลดใหม่
  late final Directory backdropDir;

  /// id → สิ่งที่มีในเครื่อง
  Map<String, LocalEntry> entries = {};

  /// revision ล่าสุดที่ซิงก์สำเร็จ
  int lastRevision = 0;

  Future<void> init() async {
    final base = await getApplicationDocumentsDirectory();
    root = Directory('${base.path}/sathu/content');
    dataDir = Directory('${root.path}/data');
    audioDir = Directory('${root.path}/audio');
    indexFile = File('${root.path}/index.json');
    catalogFile = File('${root.path}/catalog.json');
    featuresFile = File('${root.path}/features.json');
    backdropDir = Directory('${root.path}/backdrop');
    await backdropDir.create(recursive: true);

    await dataDir.create(recursive: true);
    await audioDir.create(recursive: true);

    await load();
  }

  Future<void> load() async {
    if (!await indexFile.exists()) return;

    try {
      final m = jsonDecode(await indexFile.readAsString()) as Map<String, dynamic>;
      lastRevision = (m['revision'] as num?)?.toInt() ?? 0;
      entries = {
        for (final e in (m['entries'] as List? ?? []))
          (e['id'] as String): LocalEntry.fromJson(e as Map<String, dynamic>)
      };
    } catch (_) {
      // ไฟล์เสีย = เริ่มใหม่ ดีกว่าค้างแล้วใช้ไม่ได้เลย
      entries = {};
      lastRevision = 0;
    }
  }

  Future<void> save() async {
    await indexFile.writeAsString(jsonEncode({
      'revision': lastRevision,
      'entries': entries.values.map((e) => e.toJson()).toList(),
    }));
  }

  /// เก็บสำเนาแคตตาล็อกไว้ใช้ตอนออฟไลน์
  Future<void> saveCatalog(Map<String, dynamic> json) async {
    await catalogFile.writeAsString(jsonEncode(json));
  }

  Future<Map<String, dynamic>?> loadCatalog() async {
    if (!await catalogFile.exists()) return null;
    try {
      return jsonDecode(await catalogFile.readAsString())
          as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// ── รหัสเครื่อง ──
  ///
  /// ★ สุ่มครั้งเดียวแล้วเก็บถาวร ★
  ///
  /// เซิร์ฟใช้แบ่งโควตาให้ผู้ใช้ปกติใช้ได้ทั่วถึง
  /// ไม่ผูกกับตัวตนจริงของผู้ใช้ ไม่มีชื่อ ไม่มีเบอร์ ไม่มีอะไรที่ตามตัวได้
  ///
  /// ★ เซิร์ฟรู้ว่าปลอมได้และยอมรับข้อนั้น ★
  /// คนที่ตั้งใจโกงถูกกันด้วยเพดานงบรวม ไม่ใช่ด้วยรหัสนี้
  ///
  /// รูปแบบที่เซิร์ฟรับ — A-Z a-z 0-9 _ - ยาว 8 ถึง 64 ตัว
  String? _deviceId;

  Future<String> deviceId() async {
    if (_deviceId != null) return _deviceId!;

    try {
      final f = File('${root.path}/device_id.txt');

      if (await f.exists()) {
        final saved = (await f.readAsString()).trim();
        // ตรวจซ้ำเผื่อไฟล์เสีย — สั้นเกินแล้วเซิร์ฟจะตอบ 422
        if (saved.length >= 8 && saved.length <= 64) {
          _deviceId = saved;
          return saved;
        }
      }

      // สุ่มใหม่ — 32 ตัวจากชุดที่เซิร์ฟรับ
      const chars =
          'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
      final rnd = Random.secure();
      final id = List.generate(32, (_) => chars[rnd.nextInt(chars.length)])
          .join();

      await f.writeAsString(id);
      _deviceId = id;
      return id;
    } catch (_) {
      // เขียนไฟล์ไม่ได้ก็ยังต้องมีรหัสใช้ในรอบนี้
      // เสียแค่ว่าเปิดแอปใหม่จะได้รหัสใหม่ ซึ่งดีกว่าถามไม่ได้เลย
      const chars =
          'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
      final rnd = Random.secure();
      _deviceId =
          List.generate(32, (_) => chars[rnd.nextInt(chars.length)]).join();
      return _deviceId!;
    }
  }

  /// ไฟล์ปฏิทิน
  ///
  /// เก็บแยกจากเนื้อหาเพราะไม่ผูกกับบทไหน และมีก้อนเดียวทั้งแอป
  File get calendarFile => File('${root.path}/calendar.json');

  /// เก็บปฏิทินลงเครื่อง
  ///
  /// เก็บเป็น JSON ดิบตามที่ได้มา ไม่แปลงโครง
  /// ถ้าวันหลังเซิร์ฟเพิ่มช่องใหม่ ของที่เก็บไว้จะมีช่องนั้นด้วย
  /// แล้วแอปรุ่นใหม่อ่านได้เลยโดยไม่ต้องรอซิงก์
  Future<void> saveCalendar(Map<String, dynamic> json) async {
    try {
      await calendarFile.writeAsString(jsonEncode({
        ...json,
        // เก็บปีที่ดึงไว้ด้วย เพราะช่วงปีเลื่อนเองทุกวันที่ 1 มกราคม
        'fetched_year': DateTime.now().year,
      }));
    } catch (_) {
      // เก็บไม่ได้ก็ยังใช้ในรอบนี้ได้ แค่ต้องโหลดใหม่รอบหน้า
    }
  }

  /// อ่านปฏิทินที่เก็บไว้ — ไม่มีก็คืน null
  Future<Map<String, dynamic>?> loadCalendar() async {
    try {
      if (!await calendarFile.exists()) return null;
      final raw = await calendarFile.readAsString();
      return (jsonDecode(raw) as Map).cast<String, dynamic>();
    } catch (_) {
      return null;
    }
  }

  File backdropFile(String name) => File('${backdropDir.path}/$name');

  File dataFile(String name) => File('${dataDir.path}/$name');
  File audioFile(String name) => File('${audioDir.path}/$name');

  /// ล้างทะเบียนที่ชี้ไปหาไฟล์ที่ไม่มีอยู่จริง
  ///
  /// เรียกครั้งเดียวตอนเปิดแอป ไม่ใช่ทุกครั้งที่วาดหน้าจอ
  /// เพราะ statusOf ถูกเรียกทุกแถวทุกเฟรม ถ้าไปแตะดิสก์ตรงนั้นจะกระตุก
  ///
  /// entry ที่ไฟล์หายถูกถอดออก บทนั้นกลับเป็น missing แล้วโหลดใหม่เอง
  /// ผู้ใช้ที่เคยเจออาการเปิดบทไม่ได้ จะหายเองตอนเปิดแอปรอบถัดไป
  Future<int> repairEntries() async {
    final broken = <String>[];
    for (final e in entries.values) {
      if (!await dataFile(e.dataFile).exists()) broken.add(e.id);
    }
    if (broken.isEmpty) return 0;
    for (final id in broken) {
      entries.remove(id);
    }
    await save();
    return broken.length;
  }

  /// รายการนี้อยู่ในสถานะไหน
  LocalStatus statusOf(CatalogItem item) {
    final local = entries[item.id];
    if (local == null) return LocalStatus.missing;
    return local.version == item.version ? LocalStatus.ready : LocalStatus.stale;
  }

  /// ลบไฟล์ของเวอร์ชันเก่าหลังจากเวอร์ชันใหม่พร้อมแล้ว
  ///
  /// ห้ามเรียกก่อนที่ของใหม่จะพร้อม — ถ้าเน็ตหลุดตอนโหลด
  /// ผู้ใช้จะเหลือบทที่เปิดไม่ได้ ทั้งที่เมื่อกี้ยังสวดได้อยู่
  Future<void> removeOld(LocalEntry old,
      {String? keepAudioSha, String? keepDataFile}) async {
    // ★ ห้ามลบไฟล์ที่เวอร์ชันใหม่ใช้ชื่อเดียวกัน ★
    //
    // ชื่อไฟล์คือ <id>.v<version>.json — โหลดบทเดิมเวอร์ชันเดิมซ้ำ
    // จะได้ชื่อเดิมเป๊ะ ลบไปคือลบของที่เพิ่งเขียนเสร็จ
    // แล้ว entries จะบอกว่าพร้อมใช้ทั้งที่ไฟล์หายไปแล้ว
    //
    // ฝั่งไฟล์เสียงกันไว้ด้วย keepAudioSha ตั้งแต่ต้น ฝั่งนี้ลืมกัน
    if (old.dataFile != keepDataFile) {
      final d = dataFile(old.dataFile);
      if (await d.exists()) await d.delete();
    }

    // เสียงตัวเดิมอาจถูกใช้ต่อในเวอร์ชันใหม่ — เช็คก่อนลบ
    if (old.audioFile != null && old.audioSha != keepAudioSha) {
      // ★ และบทอื่นอาจใช้ไฟล์เดียวกันอยู่ ★
      //
      // ไฟล์เสียงตั้งชื่อด้วย sha256 โดยตั้งใจให้บทที่เสียงเหมือนกัน
      // ใช้ไฟล์ร่วมกันชุดเดียว ลบตามเจ้าของคนแรกที่ถูกถอด
      // บทที่เหลือจะเปิดได้แต่กดเล่นแล้วเงียบ
      final shared = entries.values
          .any((x) => x.id != old.id && x.audioFile == old.audioFile);

      if (!shared) {
        final a = audioFile(old.audioFile!);
        if (await a.exists()) await a.delete();
      }
    }
  }

  /// ลบรายการที่หายไปจากเซิร์ฟเวอร์แล้ว
  Future<void> removeItem(String id) async {
    final e = entries.remove(id);
    if (e == null) return;
    await removeOld(e);
  }

  /// ขนาดรวมที่กินพื้นที่อยู่จริง
  Future<int> usedBytes() async {
    var total = 0;
    for (final dir in [dataDir, audioDir]) {
      if (!await dir.exists()) continue;
      await for (final f in dir.list()) {
        if (f is File) total += await f.length();
      }
    }
    return total;
  }

  /// เคยตั้งค่าเครื่องนี้แล้วหรือยัง — ใช้ตัดสินว่าต้องนำ seed เข้าไหม
  Future<bool> get isFresh async => !await indexFile.exists();

  /// ล้างทั้งหมด — ไว้ปุ่มรีเซ็ตตอนทดสอบ
  Future<void> wipe() async {
    if (await root.exists()) await root.delete(recursive: true);
    entries = {};
    lastRevision = 0;
    await dataDir.create(recursive: true);
    await audioDir.create(recursive: true);
  }
}
