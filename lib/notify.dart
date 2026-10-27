// ═══════════════════════════════════════════════════════════════
//  PATH: lib/notify.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  แจ้งเตือนวันพระและวันสำคัญ
//
//  ═══ ตั้งเตือนในเครื่อง ไม่พึ่งเซิร์ฟ ═══
//
//  ปฏิทินโหลดเก็บไว้ถึงปี ๒๐๓๕ แล้ว จึงตั้งเตือนล่วงหน้าได้เลย
//  ทำงานแม้ไม่มีเน็ต และไม่ต้องให้เซิร์ฟรู้ว่าใครใช้แอปอยู่บ้าง
//
//  ★ ระบบจำกัดจำนวนที่ตั้งค้างไว้ได้ราว ๕๐๐ รายการ ★
//
//  วันพระมีปีละ ๕๐ กว่าวัน ถ้าตั้งหมดทุกวันจะเต็มโควตาใน ๙ ปี
//  แต่ยังต้องเผื่อวันสำคัญอื่นด้วย จึงตั้งแค่ ๙๐ วันข้างหน้า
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
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'calendar.dart';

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
  ///
  /// เดิมพังที่ _bangkok เพราะเป็น late final ที่เขียนซ้ำไม่ได้
  /// แก้ที่ตัวแปรอย่างเดียวไม่พอ เพราะการตั้งค่าซ้อนกันเป็นปัญหาอยู่ดี
  Future<void>? _initTask;

  /// เขตเวลาไทย — วันพระอิงปฏิทินไทยเสมอ
  ///
  /// ไม่ใช่ late final เพราะถ้าตั้งพลาดแล้วต้องลองใหม่ได้
  tz.Location? _bangkok;

  /// ตั้งเตือนล่วงหน้ากี่วัน
  ///
  /// ๙๐ วันได้ราว ๑๓ รายการ ซึ่งห่างจากเพดาน ๕๐๐ มาก
  /// และผู้ใช้เปิดแอปบ่อยกว่านั้นแน่นอน ทำให้ตั้งเพิ่มได้เรื่อย ๆ
  static const _horizonDays = 90;

  /// รหัสช่องแจ้งเตือน
  static const _channelId = 'dev.klitdeveloper.sathu.calendar';

  Future<void> init() {
    if (_ready) return Future.value();

    // มีงานค้างอยู่ก็รอตัวนั้น ไม่เริ่มใหม่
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
            // การขอทันทีที่เปิดแอปทำให้คนกดปฏิเสธเยอะ เพราะยังไม่รู้ว่าจะได้อะไร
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
      // ไม่งั้นพลาดครั้งเดียวแล้วแจ้งเตือนตายถาวรทั้งรอบการใช้งาน
      _initTask = null;
    }
  }

  /// ขอสิทธิ์แจ้งเตือน — เรียกตอนผู้ใช้เปิดสวิตช์
  ///
  /// คืน true ถ้าได้สิทธิ์ ผู้ใช้ปฏิเสธก็คืน false แล้วสวิตช์ต้องกลับไปปิด
  /// ไม่ใช่แสดงว่าเปิดอยู่ทั้งที่ไม่มีสิทธิ์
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

  /// ตั้งเตือนใหม่ทั้งหมดตามปฏิทินและค่าที่ผู้ใช้เลือก
  ///
  /// ★ ล้างของเก่าก่อนเสมอ ★
  ///
  /// ถ้าผู้ใช้เปลี่ยนเวลาเตือนหรือปิดสวิตช์ ของเก่าที่ตั้งไว้ยังทำงานอยู่
  /// จะกลายเป็นเตือนสองครั้งหรือเตือนทั้งที่ปิดไปแล้ว
  Future<void> reschedule(CalendarDoc? cal, NotifyPrefs prefs) async {
    if (!_ready) await init();
    if (!_ready) return;

    try {
      await _plugin.cancelAll();
      if (cal == null || prefs.allOff) return;

      final zone = _bangkok;
      if (zone == null) return;

      final now = tz.TZDateTime.now(zone);
      final until = now.add(const Duration(days: _horizonDays));

      var id = 0;

      for (final day in cal.days) {
        final d = day.parsed;
        if (d == null) continue;

        // เวลาเตือนตามเขตเวลาไทย ไม่ใช่เขตของเครื่อง
        final at = tz.TZDateTime(
          zone,
          d.year,
          d.month,
          d.day,
          prefs.hour,
          prefs.minute,
        );

        if (at.isBefore(now) || at.isAfter(until)) continue;

        final text = _textFor(cal, day, prefs);
        if (text == null) continue;

        await _plugin.zonedSchedule(
          id++,
          text.$1,
          text.$2,
          at,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              _channelId,
              'ปฏิทินวันพระ',
              channelDescription: 'เตือนวันพระและวันสำคัญทางศาสนา',
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
            ),
            iOS: DarwinNotificationDetails(),
          ),
          // ไม่เป๊ะวินาที — ไม่ต้องขอสิทธิ์พิเศษ และคลาดสองสามนาทีไม่มีผล
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,

          // ★ absoluteTime เท่านั้น ★
          //
          // เราคำนวณเวลาไทยไว้แล้วใน at ระบบต้องใช้ค่านั้นตรง ๆ
          // ถ้าใช้ wallClockTime ระบบจะตีความใหม่ตามเขตเวลาของเครื่อง
          // แล้วคนไทยในต่างประเทศจะได้เตือนผิดวัน ซึ่งเป็นสิ่งที่ตั้งใจกันไว้
          // ตั้งแต่ต้นว่าต้องไม่เกิด
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          // ส่งวันที่ไปด้วย จะได้เปิดตรงไปหน้าวันนั้นเมื่อผู้ใช้แตะ
          payload: day.date,
        );
      }

      debugPrint('ตั้งเตือนแล้ว $id รายการ');
    } catch (e) {
      debugPrint('ตั้งเตือนไม่สำเร็จ: $e');
    }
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
  ///
  /// เคยเขียนเดาจากจำนวน event ซึ่งทำให้วันมาฆบูชาถูกมองเป็นวันพระธรรมดา
  ///
  /// ── ระหว่างที่เซิร์ฟยังไม่ส่ง major ──
  ///
  /// วันที่เป็นทั้งวันพระและวันสำคัญจะแยกไม่ออก จึงเตือนเมื่อเปิดสวิตช์ใดก็ได้
  /// ในสองอันนั้น ดีกว่าพลาดวันมาฆบูชาเพราะผู้ใช้ปิดสวิตช์วันพระไว้
  ///
  /// ชื่อที่ขึ้นมาจาก event ที่เซิร์ฟส่งเสมอ จึงถูกต้องอยู่แล้วทั้งสองกรณี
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

    // ── วันที่มีชื่อทางพุทธแต่ไม่ใช่วันพระ ──
    //
    // เช่นวันเข้าพรรษาในช่วงที่เซิร์ฟยังไม่ส่ง major
    if (!day.uposatha && buddhist.isNotEmpty && prefs.buddhistDays) {
      return (buddhist.first.title, _body(day));
    }

    // ── วันพระ ──
    //
    // ระหว่างรอ major วันสำคัญที่เป็นวันพระด้วยจะมาถึงตรงนี้
    // จึงยอมให้สวิตช์วันสำคัญเปิดใช้ได้ด้วย
    if (day.uposatha && (prefs.uposatha || prefs.buddhistDays)) {
      // ใช้ชื่อจากเซิร์ฟถ้ามี ไม่ใช่คำตายตัว
      // วันมาฆบูชาจะขึ้นว่า "วันมาฆบูชา" ไม่ใช่ "วันนี้วันพระ"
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
  /// ใช้ได้กับทุกเทศกาลไม่ว่าจะยาวกี่วันและตั้งชื่อยังไง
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

  /// ยกเลิกทั้งหมด — ใช้ตอนผู้ใช้ปิดสวิตช์ทุกอัน
  Future<void> cancelAll() async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {
      // ยกเลิกไม่ได้ก็ไม่เป็นไร รอบหน้าที่ reschedule จะล้างให้เอง
    }
  }
}
