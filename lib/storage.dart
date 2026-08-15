// ═══════════════════════════════════════════════════════════════
//  PATH: lib/storage.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  เก็บของลงเครื่อง
//
//    <app dir>/content/index.json          บันทึกว่ามีอะไรอยู่บ้าง
//    <app dir>/content/data/{id}.v{n}.json เนื้อหา
//    <app dir>/content/audio/{sha256}.m4a  ไฟล์เสียง
//
//  ตั้งชื่อไฟล์เสียงด้วย sha256 เหมือนฝั่งเซิร์ฟ
//  ผลคือถ้าแก้แค่ timestamp ของคาราโอเกะ เสียงไม่เปลี่ยน
//  hash เท่าเดิม → ไม่ต้องโหลดเสียงใหม่ โหลดแค่ JSON ไม่กี่สิบ KB
// ═══════════════════════════════════════════════════════════════

import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'models.dart';

class Storage {
  late final Directory root;
  late final Directory dataDir;
  late final Directory audioDir;
  late final File indexFile;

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

  File dataFile(String name) => File('${dataDir.path}/$name');
  File audioFile(String name) => File('${audioDir.path}/$name');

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
  Future<void> removeOld(LocalEntry old, {String? keepAudioSha}) async {
    final d = dataFile(old.dataFile);
    if (await d.exists()) await d.delete();

    // เสียงตัวเดิมอาจถูกใช้ต่อในเวอร์ชันใหม่ — เช็คก่อนลบ
    if (old.audioFile != null && old.audioSha != keepAudioSha) {
      final a = audioFile(old.audioFile!);
      if (await a.exists()) await a.delete();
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

  /// ล้างทั้งหมด — ไว้ปุ่มรีเซ็ตตอนทดสอบ
  Future<void> wipe() async {
    if (await root.exists()) await root.delete(recursive: true);
    entries = {};
    lastRevision = 0;
    await dataDir.create(recursive: true);
    await audioDir.create(recursive: true);
  }
}
