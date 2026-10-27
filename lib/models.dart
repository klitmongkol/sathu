// ═══════════════════════════════════════════════════════════════
//  PATH: lib/models.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  โครงข้อมูลที่ตรงกับที่ /v1/list ส่งมา
// ═══════════════════════════════════════════════════════════════

/// ไฟล์หนึ่งไฟล์ที่ต้องโหลด (JSON เนื้อหา หรือไฟล์เสียง)
class RemoteFile {
  /// ความดังของไฟล์ หน่วย LUFS ตามมาตรฐาน EBU R128
  ///
  /// ★ ต้องอ่านด้วย `as num?` แล้ว `.toDouble()` ★
  ///
  /// PHP ตัด `.0` ทิ้งตอนแปลงเป็น JSON ค่าที่ลงตัวพอดีจึงมาเป็นจำนวนเต็ม
  /// `-13.2` มาเป็น double แต่ `-10` มาเป็น int
  /// ถ้าเขียน `as double?` จะพังทันทีที่เจอค่าที่ลงตัว
  /// และจะดูเหมือนพังแบบสุ่มเพราะกัณฑ์ส่วนใหญ่มีทศนิยม
  ///
  /// ★ null แปลว่ายังไม่ได้วัด ไม่ใช่เงียบ ★
  /// ห้ามคิดเป็น 0 เด็ดขาด เพราะ 0 LUFS คือดังสุดขีด
  /// ถ้าเอาไปคำนวณเกนจะได้เสียงระเบิดใส่หูผู้ใช้สูงอายุที่ฟังด้วยหูฟัง
  final double? loudnessLufs;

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
    this.loudnessLufs,
  });

  static RemoteFile? from(Map<String, dynamic>? m) {
    if (m == null) return null;
    return RemoteFile(
      url: m['url'] as String? ?? '',
      sha256: m['sha256'] as String? ?? '',
      bytes: (m['bytes'] as num?)?.toInt() ?? 0,
      durationMs: (m['duration_ms'] as num?)?.toInt() ?? 0,
      // as num แล้ว toDouble — ห้าม as double เด็ดขาด
      loudnessLufs: (m['loudness_lufs'] as num?)?.toDouble(),
    );
  }
}

/// หัวข้อย่อยในธรรมเทศนา เรียงตามเวลามาแล้วจากเซิร์ฟ
class Chapter {
  final String title;

  /// วินาทีที่หัวข้อนี้เริ่ม — หน่วยเดียวกับ token ในบทสวด
  final Duration at;

  const Chapter({required this.title, required this.at});

  factory Chapter.fromJson(Map<String, dynamic> m) => Chapter(
        title: m['t'] as String? ?? '',
        at: Duration(
          microseconds: (((m['s'] as num?)?.toDouble() ?? 0) * 1000000).round(),
        ),
      );
}

List<String> _stringList(dynamic v) => v is List
    ? v.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
    : const [];

/// เส้นเสียงที่คำนวณไว้ล่วงหน้า
///
/// แอปอ่านคลื่นเสียงเองไม่ได้ เพราะตัวเล่นส่งต่อให้ระบบปฏิบัติการเล่น
/// การจะเห็นตัวอย่างเสียงต้องขอสิทธิ์ไมโครโฟน ซึ่งแอปสวดมนต์ขอไม่ได้
class VizInfo {
  final String url;
  final int bytes;

  /// จำนวนย่านความถี่ต่อเฟรม
  final int bands;

  /// เฟรมต่อวินาที — แอปคั่นระหว่างเฟรมให้ลื่นเอง
  final int fps;

  final int frames;

  /// ความยาวเสียงจริง
  ///
  /// ★ ใช้ตัวนี้เทียบตำแหน่ง ห้ามใช้ frames ÷ fps ★
  /// เศษของเฟรมสุดท้ายทำให้คลาดได้ราวครึ่งวินาที
  /// ฟังยาว 40 นาทีแล้วเส้นคลาดครึ่งวินาที ตาเห็นชัดว่าไม่ตรง
  final int durationMs;

  const VizInfo({
    required this.url,
    required this.bytes,
    required this.bands,
    required this.fps,
    required this.frames,
    required this.durationMs,
  });

  static VizInfo? from(Map<String, dynamic>? m) {
    if (m == null) return null;
    final url = m['url'] as String?;
    if (url == null || url.isEmpty) return null;
    return VizInfo(
      url: url,
      bytes: (m['bytes'] as num?)?.toInt() ?? 0,
      bands: (m['bands'] as num?)?.toInt() ?? 12,
      fps: (m['fps'] as num?)?.toInt() ?? 12,
      frames: (m['frames'] as num?)?.toInt() ?? 0,
      durationMs: (m['duration_ms'] as num?)?.toInt() ?? 0,
    );
  }

  /// ขนาดหัวไฟล์ — ขอ range นี้ก่อนเพื่อรู้ว่าเนื้อไฟล์เริ่มตรงไหน
  static const headerBytes = 14;

  /// ตำแหน่งไบต์ของเฟรมที่ต้องการ
  int offsetOf(int frame) => headerBytes + frame * bands;

  /// เฟรมที่ตรงกับเวลานี้
  int frameAt(Duration t) {
    if (durationMs <= 0) return 0;
    final f = (t.inMilliseconds / durationMs * frames).floor();
    return f.clamp(0, frames > 0 ? frames - 1 : 0);
  }

  /// ชื่อไฟล์ในเครื่อง — ตั้งด้วย sha256 ของเสียงที่อยู่ใน url อยู่แล้ว
  String get fileName => url.split('/').last;
}

/// ภาพประกอบที่โผล่ ณ เวลาหนึ่ง
///
/// ภาพหนึ่งค้างจนถึงภาพถัดไป ภาพสุดท้ายค้างจนกัณฑ์จบ จึงไม่มีเวลาจบ
class TimedImage {
  /// วินาทีนับจากต้นกัณฑ์
  final Duration at;

  /// รหัสภาพ — หาใน backdrops ระดับบนสุดของลิสต์ ไม่ใช่ item.backdrops
  final String id;

  const TimedImage({required this.at, required this.id});

  factory TimedImage.fromJson(Map<String, dynamic> m) => TimedImage(
        at: Duration(
          milliseconds: (((m['at'] as num?)?.toDouble() ?? 0) * 1000).round(),
        ),
        id: m['id'] as String? ?? '',
      );
}

/// หมวดหลักในหน้าแรก (เซิร์ฟ v1.70.0)
///
/// ★ เดิมรายชื่อหมวดฝังอยู่ในแอป เปลี่ยนชื่อทีต้องออกแอปใหม่ ★
///
/// ตอนนี้เจ้าของแก้ชื่อ เปลี่ยนรูป สลับลำดับ และซ่อนได้จากหลังบ้าน
/// โดยแอปไม่ต้องอัปเดตเลย
class Section {
  /// ★ เทียบด้วยตัวนี้เท่านั้น ห้ามเทียบด้วย title ★
  ///
  /// ห้าตัวแรกตรงกับ items[].kind เป๊ะ — chant · routine · mantra ·
  /// talk · meditation
  ///
  /// ส่วน calendar กับ ai ไม่ใช่ kind เป็นหน้าจอของตัวเอง ไม่มีบทในนั้น
  final String key;

  /// ชื่อที่แสดง — เจ้าของแก้ได้ตลอด
  final String title;

  /// ลำดับที่เจ้าของตั้ง
  ///
  /// ★ ไม่ต่อเนื่องและไม่เริ่มที่ 1 ★
  /// ต้องเรียงตามค่านี้ ไม่ใช่ตามลำดับในอาร์เรย์
  final int order;

  /// ★ ไม่มีคีย์เลยเมื่อไม่ได้ตั้งรูป ไม่ใช่ null ★
  final CoverImage? image;

  const Section({
    required this.key,
    required this.title,
    this.order = 0,
    this.image,
  });

  factory Section.fromJson(Map<String, dynamic> m) => Section(
        key: m['key'] as String? ?? '',
        title: m['title'] as String? ?? '',
        order: (m['order'] as num?)?.toInt() ?? 0,
        image: CoverImage.from(m['image'] as Map<String, dynamic>?),
      );

  /// หมวดนี้มีบทให้แสดงไหม
  ///
  /// ปฏิทินกับสนทนาธรรมเป็นหน้าจอของตัวเอง ไม่มีรายการบท
  /// จึงไม่ต้องมีตัวนับและไม่ต้องซ่อนเมื่อไม่มีบท
  bool get hasItems => key != 'calendar' && key != 'ai';
}

/// รูปปกที่เห็นในรายการ ก่อนกดเข้าบท
///
/// ★ ส่งเป็นก้อนพร้อม URL ไม่ใช่แค่รหัส ต่างจาก image ในลูปโดยตั้งใจ ★
///
/// เพราะไฟล์ data อยู่แยกและแอปยังไม่ได้โหลดตอนวาดรายการ
/// ถ้าส่งแต่รหัส แอปต้องโหลด data ของทุกบทมาก่อนถึงจะวาดรายการได้
class CoverImage {
  final String id;
  final String url;
  final String sha256;
  final int bytes;
  final int width;
  final int height;

  const CoverImage({
    required this.id,
    required this.url,
    required this.sha256,
    this.bytes = 0,
    this.width = 0,
    this.height = 0,
  });

  static CoverImage? from(Map<String, dynamic>? m) {
    if (m == null) return null;
    final url = m['url'] as String?;
    if (url == null || url.isEmpty) return null;
    return CoverImage(
      id: m['id'] as String? ?? '',
      url: url,
      sha256: m['sha256'] as String? ?? '',
      bytes: (m['bytes'] as num?)?.toInt() ?? 0,
      width: (m['width'] as num?)?.toInt() ?? 0,
      height: (m['height'] as num?)?.toInt() ?? 0,
    );
  }

  /// ชื่อไฟล์ในเครื่อง — อ่านนามสกุลจาก url ไม่เดาเอง
  String get fileName {
    final last = url.split('/').last;
    final dot = last.lastIndexOf('.');
    final ext = dot > 0 ? last.substring(dot) : '.webp';
    return '$sha256$ext';
  }

  /// เป็นจัตุรัสไหม — รูปปกไม่ได้ตัดมาให้ ต้องครอบเอง
  bool get isSquare => width > 0 && height > 0 && (width - height).abs() < 8;
}

/// เสียงประจำบทวิปัสสนา
///
/// ★ ไม่มีคลังเสียงกลาง เสียงอยู่กับบท ผูกกับบทนั้นบทเดียว ★
///
/// เซิร์ฟส่งเฉพาะไฟล์ที่ถูกใช้จริงในเวอร์ชันนั้น
/// ไฟล์ที่อัปไว้แต่ไม่ได้ใช้จะไม่มาด้วย ไม่ต้องโหลด
class SoundClip {
  /// รหัสที่ steps[].sound · start.sound · end.sound อ้างถึง
  final String id;
  final String title;
  final String url;
  final String sha256;
  final int bytes;

  /// เชื่อได้ ใช้เว้นระยะระหว่างการตีซ้ำได้เลย
  final int durationMs;

  const SoundClip({
    required this.id,
    required this.title,
    required this.url,
    required this.sha256,
    required this.bytes,
    this.durationMs = 0,
  });

  factory SoundClip.fromJson(Map<String, dynamic> m) => SoundClip(
        id: m['id'] as String? ?? '',
        title: m['title'] as String? ?? '',
        url: m['url'] as String? ?? '',
        sha256: m['sha256'] as String? ?? '',
        bytes: (m['bytes'] as num?)?.toInt() ?? 0,
        durationMs: (m['duration_ms'] as num?)?.toInt() ?? 0,
      );

  /// ชื่อไฟล์ในเครื่อง
  ///
  /// ★ อ่านนามสกุลจาก url เสมอ อย่าเดาจาก id ★
  /// ไฟล์ที่อัปก่อนเซิร์ฟ v1.53.3 ยังเป็นนามสกุลเดิม ไม่ใช่ m4a ทุกไฟล์
  ///
  /// ★ ตั้งชื่อด้วย sha256 เพื่อกันโหลดซ้ำ แต่ห้ามถือว่า sha256 เดียวกัน
  ///   แปลว่าเป็นเสียงเดียวกันเสมอ ★
  ///
  /// เสียงวิปัสสนาเก็บสำเนาแยกต่อบท ไม่ใช่ระบบที่ตั้งชื่อตามเนื้อไฟล์
  /// ไฟล์ต้นฉบับเดียวกันที่อัปเข้าสองบท อาจได้ sha256 คนละค่า
  /// ถ้าเซิร์ฟอัป ffmpeg ระหว่างนั้น
  ///
  /// โค้ดจึงต้องทำงานได้ทั้งกรณีที่ซ้ำและไม่ซ้ำ — ซ้ำก็ประหยัดพื้นที่ไป
  /// ไม่ซ้ำก็แค่มีสองไฟล์ที่ฟังเหมือนกัน ไม่ใช่ข้อผิดพลาด
  String get fileName {
    final last = url.split('/').last;
    final dot = last.lastIndexOf('.');
    final ext = dot > 0 ? last.substring(dot) : '.m4a';
    return '$sha256$ext';
  }

  Duration get duration => Duration(milliseconds: durationMs);
}

/// หนึ่งรายการในแคตตาล็อก
class CatalogItem {
  final String id;
  final String kind;
  final String title;
  final String? subtitle;
  /// หมวดทั้งหมดที่บทนี้อยู่ — บทหนึ่งอยู่ได้หลายหมวด (สัญญา v1.44.0)
  ///
  /// เซิร์ฟยังส่ง `category` เดี่ยวมาด้วยเพื่อแอปรุ่นเก่า แต่มันแสดงได้แค่หมวดแรก
  /// ตัวอ่านนี้จึงใช้ `categories` เป็นหลัก แล้วถอยไปใช้ `category` ถ้าไม่มี
  final List<String> categories;

  /// คำค้นเพิ่มเติม — ชื่ออื่นของบท และอักษรโรมัน
  /// เซิร์ฟรับประกันว่าเป็นอาร์เรย์เสมอ ไม่เคยเป็น null
  final List<String> keywords;

  /// ข้อความทั้งหมดที่ใช้ค้นได้ รวมไว้แล้วเป็นตัวพิมพ์เล็ก
  ///
  /// คำนวณตอนอ่าน JSON ครั้งเดียว ไม่ใช่ตอนค้น
  /// เพราะการค้นวิ่งผ่านทุกบททุกครั้งที่ผู้ใช้พิมพ์ทีละตัวอักษร
  /// ถ้าต่อสตริงใหม่ทุกครั้งจะหน่วงชัดเจนเมื่อคลังโตถึงหลักพัน
  ///
  /// ใช้ late final ไม่ได้เพราะคลาสนี้มี const constructor
  final String searchText;
  final int order;
  final List<String> capabilities;

  final String tier;       // bundled / core / extra
  final bool bundled;      // ฝังมากับแอปแล้วหรือยัง
  final int priority;      // เลขน้อยโหลดก่อน

  final int version;
  final String minApp;
  final String severity;   // patch = ขยับเวลา · content = แก้คำผิด

  final RemoteFile data;
  final RemoteFile? audio; // คลังบทสวดและคาถา / คำภาวนา / กิจกรรม ไม่มีเสียง

  /// ที่อยู่สำหรับสตรีม — ตอนนี้ค่าเดียวกับ audio.url
  /// แต่ต้องอ่านจากฟิลด์นี้เสมอ วันหลังเซิร์ฟอาจแยกไฟล์คนละตัว
  /// แล้วแอปจะไม่ต้องแก้โค้ด
  final String? streamUrl;

  /// ห้ามเอาไฟล์เสียงเข้าคิวโหลดถาวร — สตรีมอย่างเดียว
  ///
  /// ★ ค่านี้ชนะ tier และ bundled เสมอ ★
  ///
  /// เคยเจอข้อมูลจริงที่ตั้ง `tier: bundled` คู่กับ `stream_only: true`
  /// ซึ่งสั่งตรงข้ามกัน ไฟล์นั้นใหญ่ 88 MB ถ้าเชื่อ bundled ตรง ๆ
  /// แอปจะพยายามฝังลง APK จนเกินเพดานของ Play
  ///
  /// ฝั่งเซิร์ฟกันที่ต้นทางแล้ว แต่กฎนี้คงไว้ถาวร
  /// เพราะฝั่งที่เล่นไฟล์ควรมีจุดยืนของตัวเอง ไม่ใช่เชื่อทุกอย่างที่ส่งมา
  ///
  /// ครอบเฉพาะไฟล์เสียง — viz ภาพ และ data ยังเก็บลงเครื่องได้
  final bool streamOnly;

  /// เส้นเสียงที่เซิร์ฟคำนวณมาให้ล่วงหน้า
  final VizInfo? viz;

  /// ภาพประกอบตามเวลา เรียงตาม at มาแล้ว ภาพแรก at เป็นศูนย์เสมอ
  final List<TimedImage> images;

  /// รูปปกจัตุรัสสำหรับแถบควบคุมบนหน้าจอล็อก
  final RemoteFile? artwork;

  /// เสียงประจำบท — ใช้กับวิปัสสนา
  final List<SoundClip> sounds;

  /// รูปปกในรายการ
  ///
  /// ★ ไม่มี = บทนั้นยังไม่ได้ตั้งรูปปก ★
  /// ห้ามไปหยิบ steps[0].image มาใช้แทน นั่นคือรูปของจังหวะ
  /// ไม่ใช่รูปที่คนทำเนื้อหาเลือกมาเป็นปก
  final CoverImage? cover;

  /// สารบัญของธรรมเทศนา — ไม่มี = กัณฑ์นั้นยังไม่ได้ใส่หัวข้อ
  /// กรณีนั้นต้องซ่อนปุ่มสารบัญ ไม่ใช่แสดงรายการว่าง
  final List<Chapter> chapters;

  /// เมทาดาทาของธรรมเทศนา — ผู้ใช้มักหาด้วยชื่อพระ ไม่ใช่ชื่อกัณฑ์
  final String? speaker;
  final String? place;
  final String? recordedAt;

  /// ภาพพื้นหลังประจำบทนี้ — ไม่มี = ใช้ชุดกลางแทน
  final List<Backdrop> backdrops;

  /// ที่มาของคำแปล เช่น "สวดมนต์แปล ฉบับวัด…"
  ///
  /// อยู่ระดับ item ไม่ใช่ในไฟล์ data เพราะ content_revisions เป็น append-only
  /// ถ้าเก็บในไฟล์ การแก้ที่มาคำแปลจะบังคับให้สร้างเวอร์ชันใหม่ทั้งไฟล์
  final String? translationSource;

  const CatalogItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    this.categories = const [],
    this.keywords = const [],
    this.searchText = '',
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
    this.streamUrl,
    this.streamOnly = false,
    this.viz,
    this.images = const [],
    this.artwork,
    this.sounds = const [],
    this.cover,
    this.chapters = const [],
    this.speaker,
    this.place,
    this.recordedAt,
    this.translationSource,
    this.backdrops = const [],
  });

  factory CatalogItem.fromJson(Map<String, dynamic> m) {
    return CatalogItem(
      id: m['id'] as String,
      kind: m['kind'] as String? ?? 'chant',
      title: m['title'] as String? ?? '',
      subtitle: m['subtitle'] as String?,
      categories: _stringList(m['categories']).isNotEmpty
          ? _stringList(m['categories'])
          // ถอยไปใช้ฟิลด์เดี่ยวถ้าลิสต์ยังไม่มา
          : [if (m['category'] is String) m['category'] as String],
      keywords: _stringList(m['keywords']),
      searchText: [
        m['title'] as String? ?? '',
        m['subtitle'] as String? ?? '',
        ..._stringList(m['keywords']),
      ].join(' ').toLowerCase(),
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
      streamUrl: m['stream_url'] as String?,
      streamOnly: m['stream_only'] as bool? ?? false,
      viz: VizInfo.from(m['viz'] as Map<String, dynamic>?),
      images: ((m['images'] as List?) ?? const [])
          .map((e) => TimedImage.fromJson((e as Map).cast<String, dynamic>()))
          .where((t) => t.id.isNotEmpty)
          .toList(),
      artwork: RemoteFile.from(m['artwork'] as Map<String, dynamic>?),
      cover: CoverImage.from(m['cover'] as Map<String, dynamic>?),
      sounds: ((m['sounds'] as List?) ?? const [])
          .map((e) => SoundClip.fromJson((e as Map).cast<String, dynamic>()))
          .where((c) => c.id.isNotEmpty && c.url.isNotEmpty)
          .toList(),
      chapters: ((m['chapters'] as List?) ?? const [])
          .map((e) => Chapter.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      speaker: m['speaker'] as String?,
      place: m['place'] as String?,
      recordedAt: m['recorded_at'] as String?,
      translationSource: m['translation_source'] as String?,
      backdrops: ((m['backdrops'] as List?) ?? const [])
          .map((e) => Backdrop.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
    );
  }

  /// ขนาดที่ต้องโหลดเก็บจริง
  ///
  /// ไม่นับเสียงของบทที่สตรีม เพราะไม่เคยลงเครื่อง
  /// ตัวเลขนี้ถูกเอาไปแสดงให้ผู้ใช้เห็นว่าจะกินพื้นที่เท่าไร
  /// ถ้านับรวมกัณฑ์ 88 MB เข้าไป คนที่เครื่องใกล้เต็มจะไม่กดโหลดอะไรเลย
  /// ทั้งที่ของจริงไม่ถึง 1 MB
  int get totalBytes => data.bytes + (streamOnly ? 0 : (audio?.bytes ?? 0));

  /// ขนาดเสียงที่สตรีมอย่างเดียว — แยกไว้เผื่ออยากบอกผู้ใช้ว่าจะกินเน็ตเท่าไร
  int get streamBytes => streamOnly ? (audio?.bytes ?? 0) : 0;

  /// เล่นโดยไม่โหลดเก็บ
  bool get isStreaming => streamOnly && (playUrl?.isNotEmpty ?? false);

  /// ใช้ตอนสตรีม — ตกลงมาที่ audio.url ถ้าเซิร์ฟไม่ได้ส่งมา
  String? get playUrl => streamUrl ?? audio?.url;

  bool get hasChapters => chapters.isNotEmpty;

  /// หมวดแรก — ใช้เมื่อต้องแสดงหมวดเดียว เช่นป้ายใต้ชื่อบท
  String? get primaryCategory =>
      categories.isEmpty ? null : categories.first;

  bool inCategory(String id) => categories.contains(id);

  /// หาเสียงจากรหัส — หาไม่เจอคืน null แล้วช่วงนั้นจะเงียบ
  SoundClip? soundById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final s in sounds) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// ตรงกับคำค้นนี้ไหม
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return searchText.contains(q);
  }

  String get kindLabel => switch (kind) {
        'chant' => 'บทสวดมนต์',
        'mantra' => 'คลังบทสวดและคาถา',
        // รหัสยังเป็น talk ตามที่ตกลงกับเซิร์ฟ เปลี่ยนแค่ชื่อที่แสดง
        // ชื่อ "เสียงธรรม" ครอบคลุมทั้งกัณฑ์เทศน์ นิทานชาดก พุทธประวัติ
        // และเรื่องเล่า ซึ่งใช้ฟังก์ชันเดียวกันหมด
        'talk' => 'เสียงธรรม',
        // รหัสยังเป็น meditation ตามที่เซิร์ฟส่งมา เปลี่ยนแค่ชื่อที่แสดง
        // ชื่อ "วิปัสสนา" ครอบคลุมทั้งเดินจงกรม นั่งสมาธิ และอย่างอื่น
        // ที่เจ้าของเนื้อหาคิดขึ้นเอง ส่วน "นั่งสมาธิ" แคบเกินไป
        'meditation' => 'วิปัสสนา',
        'recitation' => 'คำภาวนา',
        'routine' => 'กิจกรรมทางศาสนา',
        _ => kind,
      };
}

/// แคตตาล็อกทั้งก้อน
/// ภาพพื้นหลังของหน้าสวดมนต์
///
/// เป็นชุดกลางที่ทุกบทใช้ร่วมกัน แบบเดียวกับคลังเสียง
/// ไม่ผูกกับบทใดบทหนึ่ง จึงโหลดครั้งเดียวใช้ได้ทั้งแอป
class Backdrop {
  final String id;
  final String url;
  final String sha256;
  final int bytes;
  final List<String> tags;

  /// ขนาดจริงของภาพ — ต้องรู้ก่อนวาด
  /// เล็กกว่าจอ = ขยาย · ใหญ่กว่าจอ = เลื่อนช้า ๆ ใช้ส่วนเกินให้เป็นประโยชน์
  /// ไม่รู้ขนาดต้องรอถอดรหัสภาพก่อน ทำให้กระตุกตอนสลับ
  final int width;
  final int height;

  /// ฝังมากับ APK — ต้องมีอย่างน้อย 2–3 รูป
  /// ไม่งั้นเปิดแอปครั้งแรกก่อนซิงก์จะไม่มีพื้นหลังเลย
  final bool bundled;

  const Backdrop({
    required this.id,
    required this.url,
    required this.sha256,
    required this.bytes,
    this.tags = const [],
    this.bundled = false,
    this.width = 0,
    this.height = 0,
  });

  factory Backdrop.fromJson(Map<String, dynamic> m) => Backdrop(
        id: m['id'] as String? ?? '',
        url: m['url'] as String? ?? '',
        sha256: m['sha256'] as String? ?? '',
        bytes: (m['bytes'] as num?)?.toInt() ?? 0,
        tags: ((m['tags'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        bundled: m['bundled'] as bool? ?? false,
        width: (m['width'] as num?)?.toInt() ?? 0,
        height: (m['height'] as num?)?.toInt() ?? 0,
      );

  bool get hasSize => width > 0 && height > 0;

  double get aspect => hasSize ? width / height : 0;

  /// ชื่อไฟล์ในเครื่อง — ตั้งด้วย sha256 แบบเดียวกับไฟล์เสียง
  /// ภาพเดิมที่ถูกใช้ซ้ำในหลายรอบจึงไม่ต้องโหลดใหม่
  ///
  /// นามสกุลต้องเอาจาก url จริง ไม่ใช่เดาว่าเป็น webp
  /// เซิร์ฟส่ง jpg มาก็มี และถ้าตั้งชื่อผิดนามสกุล
  /// จะเช็คไม่เจอไฟล์เดิมแล้วโหลดซ้ำทุกรอบ
  String get fileName {
    final base = sha256.isEmpty ? id : sha256;
    return '$base$ext';
  }

  /// นามสกุลจาก url เช่น .jpg .webp .png
  String get ext {
    final path = Uri.tryParse(url)?.path ?? url;
    final i = path.lastIndexOf('.');
    if (i < 0 || path.length - i > 6) return '.img';
    return path.substring(i);
  }
}

/// หมวดหนึ่งหมวดในคลัง
///
/// เซิร์ฟส่งเฉพาะหมวดที่มีเนื้อหาจริง หมวดว่างจะไม่ถูกส่งมา
/// แอปจึงไม่ต้องกันเรื่องแถบกรองที่กดแล้วไม่เจออะไร
class Category {
  final String id;
  final String title;

  /// ลำดับที่ตั้งไว้ในหลังบ้าน ใช้เรียงแถบกรองได้เลย
  final int order;

  /// หมวดนี้เป็นของเนื้อหาชนิดไหน (เซิร์ฟ v1.54.0)
  ///
  /// ตรงกับ items[].kind เป๊ะ — talk · meditation · chant · mantra · routine
  ///
  /// เดิมส่งแค่ id title order แอปจึงรู้ว่ามีหมวดอะไรบ้าง
  /// แต่ไม่รู้ว่าหมวดไหนเป็นของชนิดไหน จะทำหมวดย่อยไม่ได้เลย
  ///
  /// ★ ห้ามเขียนรายการหมวดย่อยตายตัวในโค้ด ★
  /// เจ้าของเนื้อหาเพิ่มหมวดใหม่ได้ตลอดโดยไม่ต้องอัปแอป
  /// ต้องสร้างจากลิสต์ที่ส่งมาเสมอ
  final String scope;

  /// รูปประจำหมวด (เซิร์ฟ v1.55.1)
  ///
  /// ★ ส่งเป็นก้อนพร้อม URL ไม่ใช่รหัสให้ไปหาใน backdrops ★
  ///
  /// เพราะถ้าวันหนึ่งเซิร์ฟเปลี่ยนเป็นส่งเฉพาะภาพที่ถูกบทใช้จริง
  /// ภาพของหมวดจะหายไปจากลิสต์นั้นทันที เพราะไม่มีบทไหนใช้มัน
  ///
  /// ★ หมวดที่ไม่ได้ตั้งรูปจะไม่มีคีย์นี้เลย ไม่ใช่ image: null ★
  ///
  /// นี่คือรูปของหมวด ไม่ใช่รูปของบทในหมวด
  final CoverImage? image;

  const Category({
    required this.id,
    required this.title,
    this.order = 0,
    this.scope = '',
    this.image,
  });

  factory Category.fromJson(Map<String, dynamic> m) => Category(
        id: m['id'] as String? ?? '',
        title: m['title'] as String? ?? '',
        order: (m['order'] as num?)?.toInt() ?? 0,
        scope: m['scope'] as String? ?? '',
        // CoverImage.from คืน null ให้เองเมื่อไม่มีคีย์หรือไม่มี url
        image: CoverImage.from(m['image'] as Map<String, dynamic>?),
      );
}

class Catalog {
  final int listVersion;
  final int catalogRevision;
  final String minAppVersion;
  final String generatedAt;
  final List<CatalogItem> items;
  final List<Backdrop> backdrops;

  /// หมวดหลักในหน้าแรก — ว่างได้เมื่อเซิร์ฟยังไม่ส่ง
  final List<Section> sections;

  /// ขนาดที่ต้องโหลดเก็บจริงทั้งหมด
  ///
  /// คำนวณเองจากรายการ ไม่ใช้ total_bytes ที่เซิร์ฟส่งมา
  /// เพราะเคยรวมไฟล์ที่สตรีมอย่างเดียวเข้าไปด้วย
  /// เมื่อเซิร์ฟแยก stream_bytes ออกมาแล้วค่อยพิจารณาใช้ของเซิร์ฟ
  int get storedBytes => items.fold(0, (n, i) => n + i.totalBytes);

  /// ขนาดเสียงที่สตรีมอย่างเดียว — ไม่กินพื้นที่เครื่อง
  int get streamBytes => items.fold(0, (n, i) => n + i.streamBytes);

  /// หมวดหลักเรียงตาม order
  ///
  /// ★ ว่างได้ — เซิร์ฟรุ่นเก่ายังไม่ส่งคีย์นี้ ★
  /// หน้าจอต้องมีทางถอยเป็นรายชื่อที่ฝังในแอป
  ///
  /// ★ หมวดที่เจ้าของสั่งซ่อนจะไม่อยู่ในลิสต์เลย ★
  /// ไม่ได้ส่งมาพร้อมธงปิด จึงไม่ต้องกรองเอง
  List<Section> get sortedSections {
    final out = List<Section>.of(sections);
    out.sort((a, b) => a.order.compareTo(b.order));
    return out;
  }

  /// หมวดย่อยของเนื้อหาชนิดหนึ่ง เรียงตาม order แล้ว
  ///
  /// ★ ตั้งแต่เซิร์ฟ v1.55.1 หมวดที่ยังไม่มีบทก็ถูกส่งมาด้วย ★
  ///
  /// ไม่ใช่ข้อมูลเสีย — เจ้าของโปรเจกต์สั่งให้เมนูครบตั้งแต่แรก
  /// หมวดที่เขาสร้างไว้แล้วแต่ยังไม่ใส่บทต้องเห็นในแอป
  /// ไม่ใช่โผล่มาทีหลังตอนใส่บทเสร็จ
  ///
  /// หมวดที่เขาสั่งซ่อนจริง ๆ จะไม่ถูกส่งมาตั้งแต่ต้น ไม่ต้องกรองเอง
  List<Category> subCategories(String kind) =>
      categories.where((c) => c.scope == kind).toList();

  /// จำนวนบทในหมวดหนึ่ง — ศูนย์ได้ ไม่ใช่ข้อผิดพลาด
  int countIn(String categoryId) =>
      items.where((i) => i.categories.contains(categoryId)).length;

  /// หาภาพจากรหัส — ใช้กับ images ของเสียงธรรม
  Backdrop? backdropById(String id) {
    for (final b in backdrops) {
      if (b.id == id) return b;
    }
    return null;
  }

  /// หมวดทั้งหมด เรียงตาม order แล้ว
  ///
  /// รหัสหมวดเป็นค่าที่ระบบสุ่มให้ ห้าม hardcode ในแอป
  /// ต้องอ่านจากลิสต์เสมอ
  final List<Category> categories;

  const Catalog({
    required this.listVersion,
    required this.catalogRevision,
    required this.minAppVersion,
    required this.generatedAt,
    required this.items,
    this.backdrops = const [],
    this.categories = const [],
    this.sections = const [],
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
      backdrops: ((m['backdrops'] as List?) ?? [])
          .map((e) => Backdrop.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      categories: (((m['categories'] as List?) ?? [])
          .map((e) => Category.fromJson((e as Map).cast<String, dynamic>()))
          .toList()
        ..sort((a, b) => a.order.compareTo(b.order))),
      sections: ((m['sections'] as List?) ?? const [])
          .map((e) => Section.fromJson((e as Map).cast<String, dynamic>()))
          .where((x) => x.key.isNotEmpty)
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
