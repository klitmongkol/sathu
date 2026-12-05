// ═══════════════════════════════════════════════════════════════
//  PATH: lib/notify.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  แจ้งเตือนวันพระ วันสำคัญ และโน้ตที่ผู้ใช้ปักไว้
//
//  ═══ ตั้งเตือนในเครื่อง ไม่พึ่งเซิร์ฟ ═══
//
//  ปฏิทินโหลดเก็บไว้ถึงปี ๒๐๓๕ แล้ว จึงตั้งเตือนล่วงหน้าได้เลย
//  ทำงานแม้ไม่มีเน็ต และไม่ต้องให้เซิร์ฟรู้ว่าใครใช้แอปอยู่บ้าง
//
//  ★ ระบบจำกัดจำนวนที่ตั้งค้างไว้ได้ราว ๕๐๐ รายการ ★
//
//  วันพระมีปีละ ๕๐ กว่าวัน ถ้าตั้งหมดทุกวันจะเต็มโควตาใน ๙ ปี
//  แต่ยังต้องเผื่อวันสำคัญอื่นและโน้ตของผู้ใช้ด้วย จึงตั้งแค่ ๙๐ วันข้างหน้า
//  แล้วตั้งเพิ่มทุกครั้งที่เปิดแอป — ผู้ใช้เปิดแอปบ่อยกว่า ๙๐ วันแน่นอน
//
//  ★ ใช้เขตเวลาไทยเสมอ ★
//
//  วันพระเป็นวันตามปฏิทินไทย ไม่ใช่ตามที่ผู้ใช้ยืนอยู่
//  คนไทยในอเมริกาต้องได้เตือนตรงกับวันพระที่ไทย ไม่ใช่วันของเขา
//
//  ★ ใช้การเตือนแบบไม่เป๊ะวินาที ★
//
//  Android ๑๒ ขึ้นไปต้องขอสิทธิ์พิเศษถ้าอยากเป๊ะ ซึ่งผู้ใช้ต้องไปกดในหน้าตั้งค่า
//  ระบบ เป็นขั้นตอนที่คนส่วนใหญ่ไม่ทำ และการเตือนตอนเช้าคลาดสองสามนาที
//  ไม่มีผลอะไรเลย
//
//  ═══ โน้ตของผู้ใช้ ═══
//
//  ★ โน้ตเตือนเสมอ ไม่ขึ้นกับสวิตช์ห้าตัว ★
//
//  สวิตช์ห้าตัวคุมเฉพาะวันที่เซิร์ฟส่งมา ผู้ใช้ที่ปิดหมดแล้วไปปักโน้ตเอง
//  แปลว่าเขาอยากให้เตือนโน้ตอันนั้น ไม่ใช่อยากให้เงียบ
//
//  ★ ล่วงหน้าแยกข้อความต่ออัน แต่วันจริงรวบเป็นอันเดียว ★
//
//  แต่ละโน้ตเลือกจำนวนวันล่วงหน้าเองได้ จึงรวบกันไม่ได้
//  แต่ตอน ๐๐:๐๑ ของวันจริงทุกโน้ตถึงกำหนดพร้อมกัน ถ้าไม่รวบจะเด้งซ้ำ ๆ
//
//  ★ ช่วงรหัสต้องไม่ชนกัน ★
//
//  ปฏิทิน 0–9999 · โน้ตล่วงหน้า 10000–19999 · โน้ตวันจริง 20000–29999
//  ถ้าชนกันตัวหลังจะทับตัวหน้าเงียบ ๆ แล้วผู้ใช้จะไม่ได้เตือนโดยไม่มีใครรู้
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'calendar.dart';
import 'notes.dart';

/// สิ่งที่ผู้ใช้เลือกได้ว่าจะให้เตือนหรือไม่
class NotifyPrefs {
  final bool uposatha;
  final bool buddhistDays;
  final bool stateHolidays;
  final bool chineseDays;
  final bool christianDays;

  /// เวลาที่จะเตือน นับเป็นนาทีจากเที่ยงคืน
  final int minuteOfDay;

  const NotifyPrefs({
    this.uposatha = true,
    this.buddhistDays = true,
    this.stateHolidays = false,
    this.chineseDays = false,
    this.christianDays = false,
    this.minuteOfDay = 7 * 60,
  });

  int get hour => minuteOfDay ~/ 60;
  int get minute => minuteOfDay % 60;

  /// ปิดหมดทุกอย่างไหม
  ///
  /// ★ ไม่ได้แปลว่าไม่ต้องตั้งเตือนอะไรเลย ★ โน้ตของผู้ใช้ยังต้องตั้ง
  bool get allOff =>
      !uposatha &&
      !buddhistDays &&
      !stateHolidays &&
      !chineseDays &&
      !christianDays;

  /// สวิตช์ของกลุ่มนี้เปิดอยู่ไหม
  ///
  /// ★ ดูจากรหัสกลุ่ม ไม่ใช่จากชื่อ ★
  bool onFor(String group) => switch (group) {
        'buddha' => buddhistDays,
        'state' => stateHolidays,
        'chinese' => chineseDays,
        'christian' => christianDays,
        _ => false,
      };

  NotifyPrefs copyWith({
    bool? uposatha,
    bool? buddhistDays,
    bool? stateHolidays,
    bool? chineseDays,
    bool? christianDays,
    int? minuteOfDay,
  }) =>
      NotifyPrefs(
        uposatha: uposatha ?? this.uposatha,
        buddhistDays: buddhistDays ?? this.buddhistDays,
        stateHolidays: stateHolidays ?? this.stateHolidays,
        chineseDays: chineseDays ?? this.chineseDays,
        christianDays: christianDays ?? this.christianDays,
        minuteOfDay: minuteOfDay ?? this.minuteOfDay,
      );
}

class Notifier {
  final _plugin = FlutterLocalNotificationsPlugin();

  bool _ready = false;

  /// งานตั้งค่าที่กำลังทำอยู่
  ///
  /// ★ ต้องเก็บไว้ ไม่งั้นจะตั้งซ้อนกัน ★
  ///
  /// main เรียก init() แบบไม่รอ แล้ว reschedule เรียกอีกรอบทันที
  /// ตอนนั้นตัวแรกยังไม่เสร็จ _ready จึงยังเป็นเท็จ รอบสองจึงเข้ามาด้วย
  Future<void>? _initTask;

  /// เขตเวลาไทย — วันพระอิงปฏิทินไทยเสมอ
  tz.Location? _bangkok;

  /// ตั้งเตือนล่วงหน้ากี่วัน
  static const _horizonDays = 90;

  /// ช่วงรหัส — ★ ห้ามทับกัน ★
  static const _idCalendar = 0;
  static const _idNoteLead = 10000;
  static const _idNoteDay = 20000;

  static const _channelId = 'dev.klitdeveloper.sathu.calendar';

  /// ช่องแยกของโน้ต
  ///
  /// แยกเพราะผู้ใช้อาจอยากปิดเสียงเตือนวันพระแต่ให้โน้ตของตัวเองดัง
  /// ระบบ Android ให้ปิดเป็นรายช่องได้ ถ้ารวมช่องเดียวจะเลือกไม่ได้
  static const _noteChannelId = 'dev.klitdeveloper.sathu.notes';

  Future<void> init() {
    if (_ready) return Future.value();
    return _initTask ??= _doInit();
  }

  Future<void> _doInit() async {
    try {
      tzdata.initializeTimeZones();
      _bangkok = tz.getLocation('Asia/Bangkok');

      await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            // ขอสิทธิ์ตอนผู้ใช้เปิดสวิตช์เอง ไม่ใช่ตอนเปิดแอปครั้งแรก
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );

      _ready = true;
    } catch (e) {
      debugPrint('ตั้งระบบแจ้งเตือนไม่สำเร็จ: $e');
      // ล้างงานที่ค้างไว้ เพื่อให้ครั้งหน้าลองใหม่ได้
      _initTask = null;
    }
  }

  /// ขอสิทธิ์แจ้งเตือน — เรียกตอนผู้ใช้เปิดสวิตช์หรือบันทึกโน้ตอันแรก
  Future<bool> requestPermission() async {
    if (!_ready) await init();

    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        return await android.requestNotificationsPermission() ?? false;
      }

      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        return await ios.requestPermissions(alert: true, sound: true) ?? false;
      }
    } catch (e) {
      debugPrint('ขอสิทธิ์แจ้งเตือนไม่สำเร็จ: $e');
    }
    return false;
  }

  /// ตั้งเตือนใหม่ทั้งหมด
  ///
  /// ★ ล้างของเก่าก่อนเสมอ ★
  ///
  /// ถ้าผู้ใช้เปลี่ยนเวลาเตือน ปิดสวิตช์ หรือลบโน้ต ของเก่ายังทำงานอยู่
  /// จะกลายเป็นเตือนสองครั้งหรือเตือนทั้งที่ลบไปแล้ว
  Future<void> reschedule(
    CalendarDoc? cal,
    NotifyPrefs prefs, {
    List<DayNote> notes = const [],
  }) async {
    if (!_ready) await init();
    if (!_ready) return;

    try {
      await _plugin.cancelAll();

      final zone = _bangkok;
      if (zone == null) return;

      final now = tz.TZDateTime.now(zone);
      final until = now.add(const Duration(days: _horizonDays));

      var nCal = 0, nNote = 0;

      // ── วันจากเซิร์ฟ ──
      //
      // ★ โน้ตไม่ได้อยู่ในนี้ ★ ปิดสวิตช์หมดก็ข้ามแค่ส่วนนี้
      if (cal != null && !prefs.allOff) {
        var id = _idCalendar;

        for (final day in cal.days) {
          final d = day.parsed;
          if (d == null) continue;

          // เวลาเตือนตามเขตเวลาไทย ไม่ใช่เขตของเครื่อง
          final at = tz.TZDateTime(
              zone, d.year, d.month, d.day, prefs.hour, prefs.minute);
          if (at.isBefore(now) || at.isAfter(until)) continue;

          final text = _textFor(cal, day, prefs);
          if (text == null) continue;

          await _put(id++, text.$1, text.$2, at, day.date, note: false);
          nCal++;
        }
      }

      // ── โน้ตของผู้ใช้ ──
      nNote = await _scheduleNotes(notes, cal, prefs, zone, now, until);

      debugPrint('ตั้งเตือนแล้ว ปฏิทิน $nCal · โน้ต $nNote');
    } catch (e) {
      debugPrint('ตั้งเตือนไม่สำเร็จ: $e');
    }
  }

  /// ตั้งเตือนของโน้ต — คืนจำนวนที่ตั้งได้
  Future<int> _scheduleNotes(
    List<DayNote> notes,
    CalendarDoc? cal,
    NotifyPrefs prefs,
    tz.Location zone,
    tz.TZDateTime now,
    tz.TZDateTime until,
  ) async {
    if (notes.isEmpty) return 0;

    var n = 0;
    var leadId = _idNoteLead;

    // ── เตือนล่วงหน้า — หนึ่งข้อความต่อหนึ่งโน้ต ──
    for (final note in notes) {
      if (!note.hasLead) continue;

      final d = DateTime.tryParse(note.date);
      if (d == null) continue;

      final target = d.subtract(Duration(days: note.leadDays));
      final at = tz.TZDateTime(zone, target.year, target.month, target.day,
          prefs.hour, prefs.minute);
      if (at.isBefore(now) || at.isAfter(until)) continue;

      // ★ หัวข้อต้องบอกวันเป้าหมาย ไม่ใช่วันที่เตือน ★
      // "อีก ๓ วัน" อย่างเดียวผู้ใช้ต้องนั่งนับเอง
      final head = note.leadDays == 1
          ? 'พรุ่งนี้ ${_dayLabel(d)}'
          : 'อีก ${_thai(note.leadDays)} วัน ${_dayLabel(d)}';
      final name = _eventName(cal, note.date);

      await _put(
        leadId++,
        name == null ? head : '$head $name',
        '📌 ${note.text}',
        at,
        note.date,
        note: true,
      );
      n++;
    }

    // ── เตือนวันจริง ๐๐:๐๑ — รวบทุกโน้ตของวันนั้นเป็นอันเดียว ──
    //
    // ★ ทำเสมอ แม้โน้ตนั้นเลือก "ไม่เตือน" ★
    // "ไม่เตือน" หมายถึงไม่เตือนล่วงหน้า ไม่ได้แปลว่าวันจริงก็เงียบ
    final byDate = <String, List<DayNote>>{};
    for (final note in notes) {
      byDate.putIfAbsent(note.date, () => []).add(note);
    }

    var dayId = _idNoteDay;
    final dates = byDate.keys.toList()..sort();

    for (final date in dates) {
      final d = DateTime.tryParse(date);
      if (d == null) continue;

      final at = tz.TZDateTime(zone, d.year, d.month, d.day, 0, 1);
      if (at.isBefore(now) || at.isAfter(until)) continue;

      final list = byDate[date]!;
      final name = _eventName(cal, date);

      final title = list.length == 1
          ? (name == null ? 'วันนี้มีโน้ตไว้' : 'วันนี้ $name')
          : 'วันนี้มีโน้ตไว้ ${_thai(list.length)} รายการ';

      await _put(
        dayId++,
        title,
        list.map((e) => e.text).join('\n'),
        at,
        date,
        note: true,
      );
      n++;
    }

    return n;
  }

  /// ชื่อวันสำคัญทางพุทธของวันนั้น — ใช้ประกอบข้อความของโน้ต
  ///
  /// ★ ตัดสินด้วย major ไม่ใช่ด้วยชื่อ ★
  /// วันพระธรรมดาก็มี buddha event ชื่อ "วันพระ ขึ้น ๘ ค่ำ เดือน ๒"
  /// ซึ่งยาวและไม่ได้ช่วยอะไรในหัวข้อแจ้งเตือน
  String? _eventName(CalendarDoc? cal, String date) {
    final day = cal?.dayOf(date);
    if (day == null || !day.major) return null;
    for (final e in day.events) {
      if (e.group == 'buddha') return e.title;
    }
    return null;
  }

  String _dayLabel(DateTime d) =>
      '${d.day} ${_monthShort(d.month)}';

  String _monthShort(int m) => const [
        '',
        'ม.ค.',
        'ก.พ.',
        'มี.ค.',
        'เม.ย.',
        'พ.ค.',
        'มิ.ย.',
        'ก.ค.',
        'ส.ค.',
        'ก.ย.',
        'ต.ค.',
        'พ.ย.',
        'ธ.ค.',
      ][m.clamp(0, 12)];

  Future<void> _put(
    int id,
    String title,
    String body,
    tz.TZDateTime at,
    String payload, {
    required bool note,
  }) async {
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      at,
      NotificationDetails(
        android: AndroidNotificationDetails(
          note ? _noteChannelId : _channelId,
          note ? 'โน้ตของฉัน' : 'ปฏิทินวันพระ',
          channelDescription: note
              ? 'เตือนตามโน้ตที่คุณปักไว้กับวันในปฏิทิน'
              : 'เตือนวันพระและวันสำคัญทางศาสนา',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          // โน้ตมีได้หลายบรรทัด ถ้าไม่บอกระบบจะตัดเหลือบรรทัดเดียว
          styleInformation:
              note ? BigTextStyleInformation(body) : null,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      // ไม่เป๊ะวินาที — ไม่ต้องขอสิทธิ์พิเศษ และคลาดสองสามนาทีไม่มีผล
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,

      // ★ absoluteTime เท่านั้น ★
      //
      // เราคำนวณเวลาไทยไว้แล้วใน at ระบบต้องใช้ค่านั้นตรง ๆ
      // ถ้าใช้ wallClockTime ระบบจะตีความใหม่ตามเขตเวลาของเครื่อง
      // แล้วคนไทยในต่างประเทศจะได้เตือนผิดวัน
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      // ส่งวันที่ไปด้วย จะได้เปิดตรงไปหน้าวันนั้นเมื่อผู้ใช้แตะ
      payload: payload,
    );
  }

  /// ข้อความที่จะขึ้น — คืน null ถ้าวันนี้ไม่ต้องเตือน
  ///
  /// คืนเป็นคู่ (หัวข้อ, เนื้อความ)
  ///
  /// ═══ ห้ามเดาว่าวันไหนสำคัญ ═══
  ///
  /// ★ ใช้ major กับ uposatha เท่านั้น ห้ามเทียบชื่อไทย ★
  ///
  /// วันพระธรรมดากับวันมาฆบูชาเป็น group: buddha เหมือนกันทั้งคู่
  /// และมี event รายการเดียวเท่ากัน ต่างกันแค่ชื่อ
  (String, String)? _textFor(
      CalendarDoc cal, CalendarDay day, NotifyPrefs prefs) {
    final buddhist = day.events.where((e) => e.group == 'buddha').toList();
    final state = day.events.where((e) => e.group == 'state').toList();

    // ── วันสำคัญทางพุทธ ──
    //
    // วันเข้าพรรษาเป็นวันสำคัญแต่ไม่ใช่วันพระ จึงเช็ค major ก่อน uposatha
    if (day.isMajorDay && prefs.buddhistDays && buddhist.isNotEmpty) {
      return (buddhist.first.title, _body(day));
    }

    // ── วันที่มีชื่อทางพุทธแต่ไม่ใช่วันพระและไม่ใช่วันสำคัญ ──
    if (!day.uposatha && buddhist.isNotEmpty && prefs.buddhistDays) {
      return (buddhist.first.title, _body(day));
    }

    // ── วันพระ ──
    //
    // ★ ดูสวิตช์วันพระอย่างเดียว ★
    //
    // เดิมเขียน (prefs.uposatha || prefs.buddhistDays) ไว้ชั่วคราว
    // ตอนที่เซิร์ฟยังไม่ส่ง major เพื่อไม่ให้พลาดวันมาฆบูชา
    // เซิร์ฟส่ง major มาแล้วตั้งแต่ v1.68.0 วันสำคัญจึงถูกดักไปตั้งแต่กิ่งแรก
    // เงื่อนไขเผื่อนั้นเหลือผลเดียวคือ เปิดสวิตช์วันสำคัญแล้วได้เตือนวันพระ
    // ทั้งห้าสิบกว่าวันทั้งที่ปิดสวิตช์วันพระไว้ ซึ่งเจ้าของสั่งให้แก้
    if (day.uposatha && prefs.uposatha) {
      // ใช้ชื่อจากเซิร์ฟถ้ามี ไม่ใช่คำตายตัว
      final title =
          buddhist.isNotEmpty ? buddhist.first.title : 'วันนี้วันพระ';
      return (title, _body(day));
    }

    if (state.isNotEmpty && prefs.stateHolidays) {
      return (state.first.title, day.lunar.text);
    }

    // ── กลุ่มอื่น — จีน คริสต์ ──
    //
    // ★ เตือนเฉพาะวันแรกของเทศกาลที่ยาวหลายวัน ★
    //
    // เทศกาลกินเจยาวเก้าวันติด ถ้าเตือนทุกวันผู้ใช้จะได้เก้าครั้ง
    // แล้วปิดสวิตช์ทิ้ง ซึ่งทำให้พลาดตรุษจีนที่เขาอยากรู้จริง ๆ ไปด้วย
    for (final e in day.events) {
      if (e.group == 'buddha' || e.group == 'state') continue;
      if (!prefs.onFor(e.group)) continue;
      if (!_isFirstOfRun(cal, day, e.group)) continue;

      return (e.title, day.lunar.text);
    }

    return null;
  }

  /// วันนี้เป็นวันแรกของเทศกาลกลุ่มนี้ไหม
  ///
  /// ★ ห้ามเทียบชื่อไทย ★
  ///
  /// เทศกาลกินเจตั้งชื่อว่า "วันที่ ๑" ถึง "วันที่ ๙" ซึ่งดูเหมือนแยกง่าย
  /// แต่ชื่อเป็นข้อความที่เจ้าของแก้ได้ตลอด และเทศกาลอื่นอาจตั้งชื่อคนละแบบ
  ///
  /// ดูจากวันก่อนหน้าแทน — ถ้าเมื่อวานไม่มีวันของกลุ่มนี้ วันนี้คือวันแรก
  bool _isFirstOfRun(CalendarDoc cal, CalendarDay day, String group) {
    final d = day.parsed;
    if (d == null) return true;

    final prev = d.subtract(const Duration(days: 1));
    final key = '${prev.year}-'
        '${prev.month.toString().padLeft(2, '0')}-'
        '${prev.day.toString().padLeft(2, '0')}';

    final before = cal.dayOf(key);
    // ไม่มีข้อมูลเมื่อวาน เช่นวันแรกของช่วงที่โหลดมา — ถือว่าเป็นวันแรก
    if (before == null) return true;

    return !before.events.any((e) => e.group == group);
  }

  String _body(CalendarDay day) => '${day.lunar.text}${_practiceNote(day)}';

  /// บอกว่ามีบทเตรียมไว้กี่บท — ไม่มีก็ไม่พูดถึง
  String _practiceNote(CalendarDay day) {
    final n = day.practice.length;
    if (n == 0) return '';
    return ' · มีบทเตรียมไว้ ${_thai(n)} บท';
  }

  static String _thai(int n) {
    const d = ['๐', '๑', '๒', '๓', '๔', '๕', '๖', '๗', '๘', '๙'];
    return n.toString().split('').map((c) => d[int.parse(c)]).join();
  }

  /// ยกเลิกทั้งหมด
  Future<void> cancelAll() async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {
      // ยกเลิกไม่ได้ก็ไม่เป็นไร รอบหน้าที่ reschedule จะล้างให้เอง
    }
  }
}
