// ═══════════════════════════════════════════════════════════════
//  PATH: lib/features.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  สวิตช์ฟีเจอร์ที่เซิร์ฟเวอร์เป็นคนกำหนด (สเปกเซิร์ฟ v1.15.1 ข้อ 1)
//
//  แอปไม่ตัดสินใจเองว่าฟีเจอร์ไหนเปิด — ถามเซิร์ฟทุกครั้งที่เปิดแอป
//  ถ้าฟีเจอร์ไหนมีปัญหา เซิร์ฟปิดได้ทันที ไม่ต้องรอ Play อนุมัติ
//
//  กติกาสามข้อที่ห้ามพลาด
//    1. เช็คทั้ง on และ min_app — เช็คแค่ on แอปเก่าจะพังเพราะไม่มีโค้ด
//    2. ต่อเซิร์ฟไม่ได้ = ใช้ค่าที่เก็บไว้ครั้งล่าสุด
//       ห้ามเดาว่าเปิดหมดหรือปิดหมด คนออฟไลน์ต้องใช้แอปได้เหมือนเดิม
//    3. แคช 5 นาที ไม่ยิงถี่กว่านั้น
// ═══════════════════════════════════════════════════════════════

import 'dart:convert';
import 'dart:io';

/// ชื่อฟีเจอร์ที่แอปรุ่นนี้รู้จัก
///
/// เขียนไว้เป็นค่าคงที่เพื่อไม่ให้พิมพ์ผิดกระจายอยู่ทั่วโค้ด
/// เซิร์ฟอาจส่งชื่ออื่นมาด้วย ซึ่งแอปรุ่นนี้จะไม่สนใจ
class Feat {
  static const stream = 'stream';
  static const chapters = 'chapters';
  static const meditationVariants = 'meditation_variants';
  static const chat = 'chat';
  static const playerUi = 'player_ui';
}

/// ค่าปรับแต่งหน้าสวดมนต์ที่เซิร์ฟคุมได้
///
/// ทุกค่ามีค่าตั้งต้นในตัว ถ้าเซิร์ฟไม่ส่งมาก็ทำงานได้ปกติ
/// ผู้ใช้ปิดการซ่อนอัตโนมัติเองได้จากหน้าตั้งค่า ซึ่งชนะค่าจากเซิร์ฟ
class PlayerUi {
  /// ทุกกี่วินาทีสลับภาพพื้นหลัง
  final int backdropRotateSec;

  /// ความจางของภาพ 0–1
  final double backdropOpacity;

  /// แถบควบคุมซ่อนเองหลังกี่วินาที · 0 = ไม่ซ่อน
  final int controlsAutohideSec;

  const PlayerUi({
    this.backdropRotateSec = 60,
    this.backdropOpacity = 0.16,
    this.controlsAutohideSec = 4,
  });

  /// อ่านตัวเลขจาก config แบบไม่มีทางโยน
  ///
  /// ★ `as num?` ไม่ได้คืน null ถ้าไม่ใช่ตัวเลข มันโยน TypeError ★
  /// แอดมินพิมพ์ "60" แทน 60 ในหลังบ้าน = ผู้ใช้ทุกคนเข้าหน้าสวดไม่ได้
  /// ทั้งที่บทและเสียงอยู่ในเครื่องครบ
  static num? _num(Object? v) =>
      v is num ? v : (v is String ? num.tryParse(v) : null);

  factory PlayerUi.from(Features f) {
    final c = f.configOf(Feat.playerUi);
    return PlayerUi(
      backdropRotateSec:
          _num(c['backdrop_rotate_sec'])?.toInt().clamp(5, 3600) ?? 60,
      backdropOpacity:
          (_num(c['backdrop_opacity'])?.toDouble() ?? 0.16).clamp(0.0, 0.6),
      controlsAutohideSec:
          _num(c['controls_autohide_sec'])?.toInt().clamp(0, 60) ?? 4,
    );
  }

  bool get autohide => controlsAutohideSec > 0;

  Duration get rotateEvery => Duration(seconds: backdropRotateSec);
  Duration get autohideAfter => Duration(seconds: controlsAutohideSec);
}

class Feature {
  final bool on;
  final String minApp;

  /// ค่าปรับแต่งของฟีเจอร์นั้น เช่น daily_quota, max_chars
  ///
  /// เซิร์ฟตัดคีย์ที่เป็นความลับออกก่อนส่งเสมอ
  /// (model, api_key, endpoint, system_prompt)
  /// แอปจะไม่มีวันได้รับค่าพวกนี้ และไม่ควรพยายามหา
  final Map<String, dynamic> config;

  const Feature({
    required this.on,
    required this.minApp,
    required this.config,
  });

  /// ค่าผิดชนิดหนึ่งตัวต้องไม่ทำให้ซิงก์ล่มทั้งรอบ
  /// ล่มเมื่อไหร่ = ปฏิทินวันพระไม่มา สวิตช์ฟีเจอร์ค้างของเก่า
  factory Feature.fromJson(Map<String, dynamic> m) {
    final on = m['on'];
    return Feature(
      on: on is bool ? on : on == 1 || on == 'true',
      minApp: m['min_app'] is String ? m['min_app'] as String : '1.0.0',
      config: (m['config'] as Map?)?.cast<String, dynamic>() ?? const {},
    );
  }

  Map<String, dynamic> toJson() => {
        'on': on,
        'min_app': minApp,
        if (config.isNotEmpty) 'config': config,
      };
}

class Features {
  final Map<String, Feature> _map;

  /// รุ่นของแอปที่ใช้เทียบกับ min_app
  final String appVersion;

  const Features(this._map, this.appVersion);

  const Features.empty(this.appVersion) : _map = const {};

  factory Features.fromJson(Map<String, dynamic>? m, String appVersion) {
    if (m == null) return Features.empty(appVersion);

    final out = <String, Feature>{};
    m.forEach((k, v) {
      if (v is Map) {
        out[k] = Feature.fromJson(v.cast<String, dynamic>());
      }
    });
    return Features(out, appVersion);
  }

  Map<String, dynamic> toJson() =>
      _map.map((k, v) => MapEntry(k, v.toJson()));

  bool get isEmpty => _map.isEmpty;

  /// ฟีเจอร์นี้ใช้ได้ไหม
  ///
  /// ต้องผ่านทั้งสองด่าน — เซิร์ฟเปิด และแอปรุ่นนี้ใหม่พอ
  bool isOn(String key) {
    final f = _map[key];
    if (f == null || !f.on) return false;
    return versionGte(appVersion, f.minApp);
  }

  Map<String, dynamic> configOf(String key) => _map[key]?.config ?? const {};

  /// อ่านค่าจาก config แบบปลอดภัย
  T? config<T>(String key, String field) {
    final v = _map[key]?.config[field];
    return v is T ? v : null;
  }

  /// เทียบรุ่นแบบ semver อย่างง่าย — a >= b หรือไม่
  ///
  /// รองรับ 1.2.3 และ 1.2.3+4 (ตัดส่วนหลัง + ทิ้ง)
  /// ส่วนที่ขาดถือเป็น 0 เช่น "1.2" = 1.2.0
  static bool versionGte(String a, String b) {
    final pa = _parse(a);
    final pb = _parse(b);
    for (var i = 0; i < 3; i++) {
      if (pa[i] != pb[i]) return pa[i] > pb[i];
    }
    return true;
  }

  static List<int> _parse(String v) {
    final core = v.split('+').first.split('-').first.trim();
    final parts = core.split('.');
    return List<int>.generate(
      3,
      (i) => i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0,
    );
  }
}

/// เก็บสวิตช์ล่าสุดลงเครื่อง พร้อมเวลาที่ดึงมา
///
/// ต้องเก็บแยกจาก catalog.json เพราะ features มาจาก /v1/head
/// ซึ่งเรียกได้แม้ revision ไม่เปลี่ยนและไม่ได้ดึง /v1/list เลย
class FeatureStore {
  final File file;
  final String appVersion;

  /// แคชได้ 5 นาทีตามสเปก
  static const ttl = Duration(minutes: 5);

  Features features;
  DateTime? fetchedAt;

  FeatureStore(this.file, this.appVersion)
      : features = Features.empty(appVersion);

  bool get isStale {
    final t = fetchedAt;
    if (t == null) return true;
    return DateTime.now().difference(t) > ttl;
  }

  Future<void> load() async {
    if (!await file.exists()) return;
    try {
      final m = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      features = Features.fromJson(
        (m['features'] as Map?)?.cast<String, dynamic>(),
        appVersion,
      );
      final at = m['fetched_at'] as String?;
      fetchedAt = at == null ? null : DateTime.tryParse(at);
    } catch (_) {
      // ไฟล์เพี้ยน — ปล่อยเป็นค่าว่าง เดี๋ยวดึงใหม่รอบหน้า
    }
  }

  Future<void> save(Features f) async {
    features = f;
    fetchedAt = DateTime.now();
    try {
      await file.writeAsString(jsonEncode({
        'features': f.toJson(),
        'fetched_at': fetchedAt!.toIso8601String(),
      }));
    } catch (_) {
      // เขียนไม่ได้ก็ยังใช้ค่าในหน่วยความจำต่อได้
    }
  }
}
