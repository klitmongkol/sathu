// ═══════════════════════════════════════════════════════════════
//  PATH: lib/models.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  โครงข้อมูลที่ตรงกับที่ /v1/list ส่งมา
// ═══════════════════════════════════════════════════════════════

/// ไฟล์หนึ่งไฟล์ที่ต้องโหลด (JSON เนื้อหา หรือไฟล์เสียง)
class RemoteFile {
  final String url;
  final String sha256;
  final int bytes;

  /// มีเฉพาะไฟล์เสียง
  final int durationMs;

  const RemoteFile({
    required this.url,
    required this.sha256,
    required this.bytes,
    this.durationMs = 0,
  });

  static RemoteFile? from(Map<String, dynamic>? m) {
    if (m == null) return null;
    return RemoteFile(
      url: m['url'] as String? ?? '',
      sha256: m['sha256'] as String? ?? '',
      bytes: (m['bytes'] as num?)?.toInt() ?? 0,
      durationMs: (m['duration_ms'] as num?)?.toInt() ?? 0,
    );
  }
}

/// หนึ่งรายการในแคตตาล็อก
class CatalogItem {
  final String id;
  final String kind;
  final String title;
  final String? subtitle;
  final String? category;
  final int order;
  final List<String> capabilities;

  final String tier;       // bundled / core / extra
  final bool bundled;      // ฝังมากับแอปแล้วหรือยัง
  final int priority;      // เลขน้อยโหลดก่อน

  final int version;
  final String minApp;
  final String severity;   // patch = ขยับเวลา · content = แก้คำผิด

  final RemoteFile data;
  final RemoteFile? audio; // คาถา / คำภาวนา / กิจกรรม ไม่มีเสียง

  const CatalogItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.order,
    required this.capabilities,
    required this.tier,
    required this.bundled,
    required this.priority,
    required this.version,
    required this.minApp,
    required this.severity,
    required this.data,
    required this.audio,
  });

  factory CatalogItem.fromJson(Map<String, dynamic> m) {
    return CatalogItem(
      id: m['id'] as String,
      kind: m['kind'] as String? ?? 'chant',
      title: m['title'] as String? ?? '',
      subtitle: m['subtitle'] as String?,
      category: m['category'] as String?,
      order: (m['order'] as num?)?.toInt() ?? 0,
      capabilities:
          (m['capabilities'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      tier: m['tier'] as String? ?? 'extra',
      bundled: m['bundled'] as bool? ?? false,
      priority: (m['priority'] as num?)?.toInt() ?? 100,
      version: (m['version'] as num?)?.toInt() ?? 1,
      minApp: m['min_app'] as String? ?? '1.0.0',
      severity: m['severity'] as String? ?? 'patch',
      data: RemoteFile.from(m['data'] as Map<String, dynamic>?)!,
      audio: RemoteFile.from(m['audio'] as Map<String, dynamic>?),
    );
  }

  /// ขนาดรวมที่ต้องโหลดสำหรับรายการนี้
  int get totalBytes => data.bytes + (audio?.bytes ?? 0);

  String get kindLabel => switch (kind) {
        'chant' => 'บทสวดมนต์',
        'mantra' => 'คาถา',
        'talk' => 'ธรรมเทศนา',
        'meditation' => 'นั่งสมาธิ',
        'recitation' => 'คำภาวนา',
        'routine' => 'กิจกรรมประจำ',
        _ => kind,
      };
}

/// แคตตาล็อกทั้งก้อน
class Catalog {
  final int listVersion;
  final int catalogRevision;
  final String minAppVersion;
  final String generatedAt;
  final List<CatalogItem> items;

  const Catalog({
    required this.listVersion,
    required this.catalogRevision,
    required this.minAppVersion,
    required this.generatedAt,
    required this.items,
  });

  factory Catalog.fromJson(Map<String, dynamic> m) {
    return Catalog(
      listVersion: (m['list_version'] as num?)?.toInt() ?? 0,
      catalogRevision: (m['catalog_revision'] as num?)?.toInt() ?? 0,
      minAppVersion: m['min_app_version'] as String? ?? '1.0.0',
      generatedAt: m['generated_at'] as String? ?? '',
      items: ((m['items'] as List?) ?? [])
          .map((e) => CatalogItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// สถานะของรายการหนึ่งในเครื่อง
enum LocalStatus {
  missing,    // ยังไม่มีในเครื่อง
  stale,      // มีแล้วแต่เป็นเวอร์ชันเก่า — ยังเปิดใช้ได้
  ready,      // ตรงกับเซิร์ฟเวอร์
  downloading,
  failed,
}

/// บันทึกว่าในเครื่องมีอะไรอยู่
class LocalEntry {
  final String id;
  final int version;
  final String dataFile;
  final String? audioFile;
  final String? audioSha;

  const LocalEntry({
    required this.id,
    required this.version,
    required this.dataFile,
    required this.audioFile,
    required this.audioSha,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'version': version,
        'data_file': dataFile,
        if (audioFile != null) 'audio_file': audioFile,
        if (audioSha != null) 'audio_sha': audioSha,
      };

  factory LocalEntry.fromJson(Map<String, dynamic> m) => LocalEntry(
        id: m['id'] as String,
        version: (m['version'] as num).toInt(),
        dataFile: m['data_file'] as String,
        audioFile: m['audio_file'] as String?,
        audioSha: m['audio_sha'] as String?,
      );
}
