// ═══════════════════════════════════════════════════════════════
//  PATH: lib/calendar.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  ปฏิทินไทย — วันพระ วันสำคัญ และเลขข้างขึ้นข้างแรม
//
//  ═══ ข้อมูลมาจาก /v1/calendar ═══
//
//  ๔,๐๑๗ วัน ครอบคลุมย้อนหลัง ๑ ปี ล่วงหน้า ๙ ปี
//  ๔๓๒ KB ดิบ แต่เหลือ ๒๘ KB หลัง gzip
//
//  ★ ต้องขอ gzip เสมอ ★ ไม่งั้นได้ ๔๓๒ KB เต็ม
//
//  ═══ สามกฎที่พลาดง่ายที่สุด ═══
//
//  ★ ๑ · month เป็น 88 ได้ ★
//
//  ๘๘ คือเดือน ๘ หลังของปีอธิกมาส ไม่ใช่ค่าพัง ไม่ใช่ค่าที่ต้องกรองทิ้ง
//  ถ้าเขียน month >= 1 && month <= 12 จะทิ้งทั้งเดือนไป
//  ปี ๒๕๖๙ เป็นปีอธิกมาส เดือน ๘ หลังคือ ๑๕ ก.ค. ถึง ๑๓ ส.ค. (๓๐ วัน)
//  ★ อย่าจำเป็น ๒๒ ก.ค. ★ นั่นคือวันพระวันแรกของเดือนนั้น ไม่ใช่วันแรกของเดือน
//
//  ★ ๒ · ไม่มีคีย์ uposatha แปลว่าไม่ใช่วันพระ ★
//
//  เซิร์ฟไม่ส่ง false มาให้ เพราะวันธรรมดามีเยอะกว่ามาก
//  การส่ง false สามพันกว่าครั้งคือน้ำหนักเปล่า
//
//  ★ ๓ · ETag มีปีปัจจุบันอยู่ในนั้น ★
//
//  ช่วงปีเลื่อนเองทุกวันที่ ๑ มกราคม คำตอบจึงต่างจากวันที่ ๓๑ ธันวา
//  แม้ข้อมูลไม่เปลี่ยนสักแถว ถ้าเก็บแค่ calendar_revision จะไม่รู้ว่าช่วงเลื่อนแล้ว
// ═══════════════════════════════════════════════════════════════

/// ข้างขึ้นข้างแรม
class Lunar {
  /// ขึ้น หรือ แรม
  final bool waxing;

  /// ๑–๑๕ เป็นเลขที่คนอ่าน ไม่ใช่เลขดิบ ๑–๓๐
  final int day;

  /// เดือนจันทรคติ ๑–๑๒ **และ ๘๘**
  ///
  /// ★ ๘๘ คือเดือน ๘ หลัง ห้ามกรองทิ้ง ★
  final int month;

  const Lunar({required this.waxing, required this.day, required this.month});

  factory Lunar.fromJson(Map<String, dynamic> m) => Lunar(
        waxing: (m['phase'] as String?) == 'waxing',
        day: (m['day'] as num?)?.toInt() ?? 0,
        month: (m['month'] as num?)?.toInt() ?? 0,
      );

  /// เดือนนี้เป็นเดือน ๘ หลังไหม
  bool get isLeapMonth => month == 88;

  /// เลขเดือนที่จะแสดง — ๘๘ แสดงเป็น ๘
  int get displayMonth => month == 88 ? 8 : month;

  /// ข้อความเต็ม เช่น "ขึ้น ๑๕ ค่ำ เดือน ๘ หลัง"
  String get text {
    final d = _thai(day);
    final mo = _thai(displayMonth);
    final suffix = isLeapMonth ? ' หลัง' : '';
    return '${waxing ? 'ขึ้น' : 'แรม'} $d ค่ำ เดือน $mo$suffix';
  }

  /// ข้อความสั้นสำหรับช่องในตาราง เช่น "ขึ้น ๑๕"
  String get short => '${waxing ? 'ขึ้น' : 'แรม'} ${_thai(day)}';

  static String _thai(int n) {
    const d = ['๐', '๑', '๒', '๓', '๔', '๕', '๖', '๗', '๘', '๙'];
    return n.toString().split('').map((c) => d[int.parse(c)]).join();
  }
}

/// วันสำคัญหนึ่งรายการ
class DayEvent {
  /// รหัสคงที่ — buddha · state · christian · chinese · other
  ///
  /// ★ ห้ามเดาจากชื่อ ★ ชื่อเป็นข้อความที่เจ้าของแก้ได้ตลอด
  final String group;

  final String title;

  /// lunar = คำนวณ · fixed = ตรงวันเดิมทุกปี · manual = เจ้าของเพิ่มเอง
  final String source;

  const DayEvent({
    required this.group,
    required this.title,
    required this.source,
  });

  factory DayEvent.fromJson(Map<String, dynamic> m) => DayEvent(
        group: m['group'] as String? ?? 'other',
        title: m['title'] as String? ?? '',
        source: m['source'] as String? ?? '',
      );

  /// วันที่เจ้าของเพิ่มเอง เช่นวันหยุดชดเชย
  ///
  /// สำคัญเพราะปีข้างหน้าจะไม่มีวันพวกนี้จนกว่าจะมีคนกรอก
  /// แอปจึงห้ามเขียนว่า "วันหยุดยาว" หรือนับวันหยุดติดกัน
  bool get isManual => source == 'manual';
}

/// บทที่ผูกไว้กับวันนั้น
///
/// มีเฉพาะวันที่เจ้าของผูกไว้ — วันที่ไม่มีจะไม่มีคีย์ practice เลย ไม่ใช่ []
///
/// ★ ยาวไม่เท่ากันในแต่ละวัน ★
/// วันพระธรรมดาอาจได้ ๒ บท วันมาฆบูชาอาจได้ ๖ บท
/// เพราะฝั่งเซิร์ฟผูกบทกับกฎ ไม่ใช่กับวัน วันที่เข้าหลายกฎจึงได้ของรวมกัน
class DayPractice {
  /// ตรงกับ id ใน /v1/list เปิดบทได้ตรง ๆ
  final String id;

  /// chant · routine · meditation · mantra — ไม่มี talk
  final String kind;

  final String title;

  const DayPractice({
    required this.id,
    required this.kind,
    required this.title,
  });

  factory DayPractice.fromJson(Map<String, dynamic> m) => DayPractice(
        id: m['id'] as String? ?? '',
        kind: m['kind'] as String? ?? '',
        title: m['title'] as String? ?? '',
      );
}

/// หนึ่งวันในปฏิทิน
class CalendarDay {
  /// รูปแบบ YYYY-MM-DD ตามเวลาไทยเสมอ
  final String date;

  final Lunar lunar;

  /// ★ ไม่มีคีย์นี้ = ไม่ใช่วันพระ ★
  final bool uposatha;

  /// วันสำคัญทางพุทธหกวัน — มาฆ · วิสาข · อัฏฐมี · อาสาฬห · เข้าพรรษา · ออกพรรษา
  ///
  /// ★ ห้ามเดาจากชื่อไทย ★
  ///
  /// วันพระธรรมดากับวันมาฆบูชาเป็น group: buddha เหมือนกันทั้งคู่
  /// ต่างกันแค่ชื่อ ซึ่งเจ้าของแก้ได้ตลอด
  /// ถ้าเทียบชื่อจะพังเงียบ ๆ ทันทีที่มีคนแก้ป้ายฝั่งเซิร์ฟ
  ///
  /// ★ วันสำคัญไม่จำเป็นต้องเป็นวันพระ ★
  /// วันเข้าพรรษาเป็น major แต่ไม่มี uposatha
  ///
  /// ★ เซิร์ฟส่งมาแล้วตั้งแต่ v1.68.0 ★ และส่งเฉพาะตอนเป็นจริง
  /// วันที่ไม่ใช่วันสำคัญจะไม่มีคีย์นี้เลย ไม่ได้ส่ง false มา
  ///
  /// นิยามคือหกวันใน ThaiLunar::MAJORS ฝั่งเซิร์ฟ
  /// มาฆ · วิสาข · อัฏฐมี · อาสาฬห · เข้าพรรษา · ออกพรรษา
  /// กฎผูกบทสวดกับวันก็อ่านจากรายการเดียวกัน ธงกับบทจึงตรงกันเสมอ
  final bool major;

  /// ว่างได้ — วันธรรมดาไม่มีคีย์ events เลย
  final List<DayEvent> events;

  /// บทที่ผูกไว้ — ว่างได้
  final List<DayPractice> practice;

  const CalendarDay({
    required this.date,
    required this.lunar,
    this.uposatha = false,
    this.major = false,
    this.events = const [],
    this.practice = const [],
  });

  factory CalendarDay.fromJson(Map<String, dynamic> m) => CalendarDay(
        date: m['date'] as String? ?? '',
        lunar: Lunar.fromJson(
            (m['lunar'] as Map?)?.cast<String, dynamic>() ?? const {}),
        // ไม่มีคีย์ = false ไม่ใช่ข้อมูลขาด
        uposatha: m['uposatha'] as bool? ?? false,
        major: m['major'] as bool? ?? false,
        events: ((m['events'] as List?) ?? const [])
            .map((e) => DayEvent.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        practice: ((m['practice'] as List?) ?? const [])
            .map((e) =>
                DayPractice.fromJson((e as Map).cast<String, dynamic>()))
            .where((p) => p.id.isNotEmpty)
            .toList(),
      );

  /// มีอะไรให้แสดงในช่องตารางไหม
  bool get hasMark => uposatha || events.isNotEmpty;

  /// วันสำคัญทางพุทธ — ★ ใช้ major เท่านั้น ★
  ///
  /// เดิมเขียนเดาจากจำนวน event ซึ่งผิด
  /// วันมาฆบูชามี buddha event รายการเดียวเหมือนวันพระธรรมดาเป๊ะ
  /// ต่างกันแค่ชื่อ ซึ่งห้ามเอามาตัดสิน
  ///
  /// ★ วันสำคัญไม่จำเป็นต้องเป็นวันพระ ★
  /// วันเข้าพรรษาเป็นแรม ๑ ค่ำ — major เป็นจริงแต่ไม่มี uposatha
  /// หน้าไหนที่กรองด้วย uposatha อย่างเดียวจะทำวันนี้หายไป
  /// ต้องกรองด้วย uposatha || major เสมอ
  bool get isMajorDay => major;

  /// แยกปีเดือนวันจากข้อความ — คืน null ถ้ารูปแบบผิด
  DateTime? get parsed => DateTime.tryParse(date);
}

/// ปฏิทินทั้งก้อน
class CalendarDoc {
  final int revision;
  final String from;
  final String to;
  final List<CalendarDay> days;

  /// ปีที่ดึงข้อมูลมา
  ///
  /// ★ ต้องเก็บไว้ด้วย ★
  ///
  /// ช่วงปีเลื่อนเองทุกวันที่ ๑ มกราคม ถ้าเทียบแค่ revision
  /// จะไม่รู้ว่าช่วงเลื่อนแล้วและใช้ข้อมูลเก่าที่ขาดปีท้ายไป
  final int fetchedYear;

  const CalendarDoc({
    required this.revision,
    required this.from,
    required this.to,
    required this.days,
    required this.fetchedYear,
  });

  factory CalendarDoc.fromJson(Map<String, dynamic> m, {int? year}) =>
      CalendarDoc(
        revision: (m['calendar_revision'] as num?)?.toInt() ?? 0,
        from: m['from'] as String? ?? '',
        to: m['to'] as String? ?? '',
        fetchedYear: year ?? DateTime.now().year,
        days: ((m['days'] as List?) ?? const [])
            .map((e) =>
                CalendarDay.fromJson((e as Map).cast<String, dynamic>()))
            .where((d) => d.date.isNotEmpty)
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'calendar_revision': revision,
        'from': from,
        'to': to,
        'fetched_year': fetchedYear,
        'days': [
          for (final d in days)
            {
              'date': d.date,
              'lunar': {
                'phase': d.lunar.waxing ? 'waxing' : 'waning',
                'day': d.lunar.day,
                'month': d.lunar.month,
              },
              if (d.uposatha) 'uposatha': true,
              if (d.major) 'major': true,
              if (d.events.isNotEmpty)
                'events': [
                  for (final e in d.events)
                    {'group': e.group, 'title': e.title, 'source': e.source}
                ],
              if (d.practice.isNotEmpty)
                'practice': [
                  for (final p in d.practice)
                    {'id': p.id, 'kind': p.kind, 'title': p.title}
                ],
            }
        ],
      };

  /// หาวันจากข้อความวันที่
  CalendarDay? dayOf(String date) {
    for (final d in days) {
      if (d.date == date) return d;
    }
    return null;
  }

  /// ทุกวันในเดือนหนึ่ง เรียงตามวันที่
  List<CalendarDay> month(int year, int month) {
    final prefix =
        '$year-${month.toString().padLeft(2, '0')}-';
    return days.where((d) => d.date.startsWith(prefix)).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  /// วันพระถัดไปนับจากวันที่ให้มา
  CalendarDay? nextUposatha(String after) {
    for (final d in days) {
      if (d.date.compareTo(after) > 0 && d.uposatha) return d;
    }
    return null;
  }

  /// ข้อมูลเก่าเกินไปแล้วหรือยัง
  ///
  /// ปีเปลี่ยน = ช่วงที่เซิร์ฟส่งเลื่อนแล้ว ต้องดึงใหม่แม้ revision เท่าเดิม
  bool isStale(int revision) =>
      this.revision != revision || fetchedYear != DateTime.now().year;
}
