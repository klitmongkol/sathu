// ═══════════════════════════════════════════════════════════════
//  PATH: lib/bundled.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  บทสวดที่ฝังมากับตัวแอป
//
//    assets/seed/seed.json                 แคตตาล็อก
//    assets/seed/data/{id}.v{n}.json       เนื้อหา + คาราโอเกะ
//    assets/seed/audio/{sha256}.m4a        ไฟล์เสียง
//
//  โครงเดียวกับที่เซิร์ฟส่งมาเป๊ะ ต่างแค่อยู่ใน assets
//  เปิดได้ทันทีตั้งแต่ติดตั้งเสร็จ ไม่ต้องรอเน็ต ไม่ต้องโหลด
//
//  ไม่ยุ่งกับ sync.dart หรือ storage.dart เลย
//  เป็นคนละเส้นทางกัน วิ่งขนานกันได้
// ═══════════════════════════════════════════════════════════════

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'models.dart';

/// หนึ่งบทที่ฝังมากับแอป
class BundledItem {
  final String id;
  final String kind;
  final String title;
  final String? subtitle;
  final String? category;
  final int order;
  final List<String> capabilities;
  final int version;

  /// path ใน assets — ส่งเข้า rootBundle หรือ AudioPlayer.setAsset ได้เลย
  final String dataAsset;
  final String? audioAsset;
  final int audioDurationMs;
  final int totalBytes;

  const BundledItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.order,
    required this.capabilities,
    required this.version,
    required this.dataAsset,
    required this.audioAsset,
    required this.audioDurationMs,
    required this.totalBytes,
  });

  bool get hasAudio => audioAsset != null;
  bool get hasKaraoke => capabilities.contains('karaoke');

  String get kindLabel => switch (kind) {
        'chant' => 'บทสวดมนต์',
        'mantra' => 'คาถา',
        'talk' => 'ธรรมเทศนา',
        'meditation' => 'นั่งสมาธิ',
        'recitation' => 'คำภาวนา',
        'routine' => 'กิจกรรมประจำ',
        _ => kind,
      };

  /// อ่านไฟล์เนื้อหาออกมาเป็น JSON
  Future<Map<String, dynamic>> loadData() async {
    final raw = await rootBundle.loadString(dataAsset);
    return jsonDecode(raw) as Map<String, dynamic>;
  }
}

class BundledCatalog {
  static const _root = 'assets/seed';

  static List<BundledItem>? _cache;

  /// อ่านครั้งเดียวแล้วจำไว้ — assets ไม่เปลี่ยนระหว่างแอปทำงาน
  static Future<List<BundledItem>> load() async {
    if (_cache != null) return _cache!;

    try {
      final raw = await rootBundle.loadString('$_root/seed.json');
      final m = jsonDecode(raw) as Map<String, dynamic>;

      final out = <BundledItem>[];
      for (final e in (m['items'] as List? ?? const [])) {
        final it = e as Map<String, dynamic>;
        final data = it['data'] as Map<String, dynamic>;
        final audio = it['audio'] as Map<String, dynamic>?;

        out.add(BundledItem(
          id: it['id'] as String,
          kind: it['kind'] as String? ?? 'chant',
          title: it['title'] as String? ?? '',
          subtitle: it['subtitle'] as String?,
          category: it['category'] as String?,
          order: (it['order'] as num?)?.toInt() ?? 0,
          capabilities:
              (it['capabilities'] as List?)?.map((e) => e.toString()).toList() ??
                  const [],
          version: (it['version'] as num?)?.toInt() ?? 1,
          dataAsset: '$_root/${data['file']}',
          audioAsset: audio == null ? null : '$_root/${audio['file']}',
          audioDurationMs: (audio?['duration_ms'] as num?)?.toInt() ?? 0,
          totalBytes: ((data['bytes'] as num?)?.toInt() ?? 0) +
              ((audio?['bytes'] as num?)?.toInt() ?? 0),
        ));
      }

      out.sort((a, b) => a.order.compareTo(b.order));
      _cache = out;
      return out;
    } catch (_) {
      // ไม่มี seed หรือไฟล์เสีย — ไม่ใช่เรื่องคอขาดบาดตาย
      // แอปยังทำงานได้ตามปกติด้วยเนื้อหาจากเซิร์ฟ
      _cache = const [];
      return _cache!;
    }
  }

  /// เฉพาะหมวดที่ต้องการ
  static Future<List<BundledItem>> ofKind(String kind) async {
    final all = await load();
    return all.where((i) => i.kind == kind).toList();
  }

  /// กันชนกับรายการจากเซิร์ฟที่ id ซ้ำกัน
  static Future<bool> has(String id) async {
    final all = await load();
    return all.any((i) => i.id == id);
  }
}

/// แปลงเป็น CatalogItem เผื่อวันหลังอยากให้ไหลรวมกับของจากเซิร์ฟ
/// ตอนนี้ยังไม่ได้ใช้ที่ไหน เก็บไว้ให้ต่อยอดได้โดยไม่ต้องรื้อ
extension BundledAsCatalog on BundledItem {
  CatalogItem toCatalogItem() => CatalogItem(
        id: id,
        kind: kind,
        title: title,
        subtitle: subtitle,
        category: category,
        order: order,
        capabilities: capabilities,
        tier: 'bundled',
        bundled: true,
        priority: 0,
        version: version,
        minApp: '1.0.0',
        severity: 'content',
        data: RemoteFile(url: dataAsset, sha256: '', bytes: 0),
        audio: audioAsset == null
            ? null
            : RemoteFile(
                url: audioAsset!,
                sha256: '',
                bytes: 0,
                durationMs: audioDurationMs,
              ),
      );
}
