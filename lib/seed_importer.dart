// ═══════════════════════════════════════════════════════════════
//  PATH: lib/seed_importer.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  นำชุดเริ่มต้นที่ฝังมากับ APK เข้าเครื่อง
//
//    assets/seed/seed.json
//    assets/seed/data/{id}.v{n}.json
//    assets/seed/audio/{sha256}.m4a
//
//  ลำดับตามสเปกฝั่งเซิร์ฟ ข้อ 2
//    1. ถ้า index.json มีแล้ว = เคยตั้งค่าแล้ว ข้ามทั้งหมด
//    2. อ่าน seed.json
//    3. ก๊อปทุกไฟล์เข้าโฟลเดอร์เอกสาร
//    4. เขียน index.json ให้ครบทุกรายการ
//    5. ตั้ง lastRevision = seed.catalog_revision
//
//  ต้องทำก่อนเรียก API ครั้งแรก
//  ไม่งั้นแอปจะโหลดของที่มีอยู่แล้วซ้ำอีกรอบ
//
//  ไม่ตรวจ sha256 เพราะไฟล์มาจาก APK ที่เซ็นแล้ว
//  ถ้าไฟล์ใน APK เพี้ยนได้ แปลว่าปัญหาอยู่ที่อื่นซึ่งใหญ่กว่านี้มาก
// ═══════════════════════════════════════════════════════════════

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'models.dart';
import 'storage.dart';

class SeedImporter {
  static const _root = 'assets/seed';

  /// นำเข้าถ้าจำเป็น — คืน true ถ้ามีการนำเข้าจริง
  static Future<bool> importIfNeeded(Storage store) async {
    if (!await store.isFresh) return false;

    final Map<String, dynamic> seed;
    try {
      seed = jsonDecode(await rootBundle.loadString('$_root/seed.json'))
          as Map<String, dynamic>;
    } catch (_) {
      // ไม่มีชุดเริ่มต้นก็ไม่เป็นไร แอปจะโหลดจากเซิร์ฟเองทั้งหมด
      return false;
    }

    final items = (seed['items'] as List?) ?? const [];
    if (items.isEmpty) return false;

    final entries = <String, LocalEntry>{};

    for (final raw in items) {
      final it = raw as Map<String, dynamic>;
      final id = it['id'] as String?;
      final data = it['data'] as Map<String, dynamic>?;
      if (id == null || data == null) continue;

      try {
        // ── เนื้อหา ──
        final dataName = _basename(data['file'] as String);
        await _copy('$_root/${data['file']}', store.dataFile(dataName).path);

        // ── เสียง (บางชนิดไม่มี) ──
        String? audioName;
        String? audioSha;
        final audio = it['audio'] as Map<String, dynamic>?;
        if (audio != null && audio['file'] != null) {
          audioName = _basename(audio['file'] as String);
          audioSha = audio['sha256'] as String?;
          await _copy('$_root/${audio['file']}', store.audioFile(audioName).path);
        }

        entries[id] = LocalEntry(
          id: id,
          version: (it['version'] as num?)?.toInt() ?? 1,
          dataFile: dataName,
          audioFile: audioName,
          audioSha: audioSha,
        );
      } catch (e) {
        // บทเดียวพังไม่ควรทำให้ทั้งชุดล้ม ข้ามไปทำบทถัดไป
        debugPrint('นำเข้า ${it['id']} ไม่สำเร็จ: $e');
      }
    }

    // ── ภาพพื้นหลังที่ฝังมากับ APK ──
    // ต้องมีตั้งแต่ติดตั้ง ไม่งั้นเปิดบทที่ฝังมาด้วยกันแล้วเจอจอเปล่า
    await _importBackdrops(store, seed);

    if (entries.isEmpty) return false;

    store.entries = entries;
    store.lastRevision = (seed['catalog_revision'] as num?)?.toInt() ?? 0;
    await store.save();

    // เก็บเป็นแคตตาล็อกตั้งต้นด้วย ไม่งั้นเปิดแอปครั้งแรกแบบออฟไลน์
    // จะเห็นจอว่างทั้งที่ไฟล์อยู่ในเครื่องครบแล้ว
    await store.saveCatalog(_asCatalog(seed));

    return true;
  }

  /// แปลง seed.json ให้อยู่ในรูปเดียวกับ /v1/list
  ///
  /// ต่างกันตรง seed ใช้ `file` (path ใน assets) แต่ list ใช้ `url`
  /// ตรงนี้ใส่ url เป็นค่าว่าง เพราะไฟล์อยู่ในเครื่องแล้ว ไม่ต้องโหลดอีก
  /// พอซิงก์สำเร็จครั้งแรก ของจริงจากเซิร์ฟจะมาทับให้เอง
  static Map<String, dynamic> _asCatalog(Map<String, dynamic> seed) {
    final items = <Map<String, dynamic>>[];

    for (final raw in ((seed['items'] as List?) ?? const [])) {
      final it = Map<String, dynamic>.from(raw as Map);
      final data = it['data'] as Map<String, dynamic>?;
      final audio = it['audio'] as Map<String, dynamic>?;

      items.add({
        ...it,
        'tier': it['tier'] ?? 'bundled',
        'bundled': true,
        'priority': it['priority'] ?? 0,
        if (data != null)
          'data': {
            'url': '',
            'sha256': data['sha256'] ?? '',
            'bytes': data['bytes'] ?? 0,
          },
        if (audio != null)
          'audio': {
            'url': '',
            'sha256': audio['sha256'] ?? '',
            'bytes': audio['bytes'] ?? 0,
            'duration_ms': audio['duration_ms'] ?? 0,
          },
      });
    }

    return {
      'list_version': 0,
      'catalog_revision': seed['catalog_revision'] ?? 0,
      'min_app_version': '1.0.0',
      'schema': seed['schema'] ?? 1,
      'generated_at': seed['generated_at'] ?? '',
      'categories': seed['categories'] ?? const [],
      'items': items,
    };
  }

  /// ก๊อปภาพพื้นหลังจาก assets เข้าเครื่อง
  ///
  /// รับทั้งชุดกลางระดับบนสุด และภาพประจำบทใน items
  /// ตั้งชื่อด้วย sha256 เหมือนตอนโหลดจากเซิร์ฟ
  /// ภาพเดียวกันจึงไม่ถูกโหลดซ้ำอีกรอบหลังซิงก์
  static Future<void> _importBackdrops(
      Storage store, Map<String, dynamic> seed) async {
    final list = <Map<String, dynamic>>[
      ...((seed['backdrops'] as List?) ?? const [])
          .map((e) => (e as Map).cast<String, dynamic>()),
      ...((seed['items'] as List?) ?? const []).expand((it) =>
          (((it as Map)['backdrops'] as List?) ?? const [])
              .map((e) => (e as Map).cast<String, dynamic>())),
    ];

    for (final b in list) {
      final file = b['file'] as String?;
      final sha = b['sha256'] as String? ?? '';
      if (file == null) continue;

      final name = sha.isEmpty
          ? _basename(file)
          : '$sha${_extOf(file)}';

      try {
        final target = store.backdropFile(name);
        if (await target.exists()) continue;
        await _copy('$_root/$file', target.path);
      } catch (e) {
        // รูปเดียวพลาดไม่ควรทำให้ทั้งชุดล้ม
        debugPrint('นำเข้าภาพ $file ไม่สำเร็จ: $e');
      }
    }
  }

  static String _extOf(String path) {
    final i = path.lastIndexOf('.');
    return i < 0 ? '.webp' : path.substring(i);
  }

  static Future<void> _copy(String asset, String target) async {
    final bytes = await rootBundle.load(asset);
    await File(target).writeAsBytes(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      flush: true,
    );
  }

  static String _basename(String path) => path.split('/').last;
}
