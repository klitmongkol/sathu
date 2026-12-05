// ═══════════════════════════════════════════════════════════════
//  PATH: lib/main.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  โครงสามชั้นที่แยกกัน
//    หน้าเปิดแอป — เห็นครั้งแรกครั้งเดียว
//    footer      — ที่อยู่ระดับแอป 5 ช่อง หน้าหลักอยู่ตรงกลาง
//    ตะแกรง      — ประตูเข้าหมวดเนื้อหา เพิ่มได้ไม่จำกัด
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'background.dart';
import 'config.dart';
import 'mine.dart';
import 'models.dart';
import 'notes.dart';
import 'notify.dart';
import 'prefs.dart';
import 'screens/ask.dart';
import 'screens/calendar.dart';
import 'screens/home.dart';
import 'screens/pages.dart';
import 'screens/player.dart';
import 'screens/routine.dart';
import 'screens/scripture.dart';
import 'screens/settings.dart';
import 'screens/splash.dart';
import 'screens/talk.dart';
import 'screens/vipassana.dart';
import 'sync.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── เล่นเสียงต่อเมื่อสลับแอปหรือดับจอ ──
  //
  // ต้องเรียกก่อน runApp เสมอ ไม่งั้นตัวเล่นที่สร้างขึ้นก่อนหน้าจะไม่ถูกจัดการ
  //
  // ตัวนี้ห่อ just_audio อีกชั้น ไม่ได้แทนที่ — โค้ดที่ใช้ AudioPlayer อยู่แล้ว
  // ไม่ต้องแก้อะไร ต่างกันแค่ว่าถ้าอยากให้เสียงไหนเล่นต่อและมีแถบควบคุม
  // ต้องใส่ MediaItem ตอนตั้งไฟล์
  //
  // ถ้าเรียกไม่สำเร็จ แอปยังทำงานได้ตามปกติ แค่เสียงจะหยุดเมื่อออกจากแอป
  // จึงไม่ปล่อยให้ error หลุดออกไปทำให้เปิดแอปไม่ได้
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'dev.klitdeveloper.sathu.audio',
      androidNotificationChannelName: 'ฟังธรรม',
      // ค้างแถบไว้แม้กดหยุด ผู้ใช้จะได้กดเล่นต่อจากหน้าจอล็อกได้
      // ไม่ต้องเปิดแอปใหม่ทั้งแอป
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: true,
    );
  } catch (e) {
    debugPrint('ตั้งค่าเล่นเบื้องหลังไม่สำเร็จ: $e');
  }

  runApp(const SathuApp());
}

class SathuApp extends StatefulWidget {
  const SathuApp({super.key});

  @override
  State<SathuApp> createState() => _SathuAppState();
}

class _SathuAppState extends State<SathuApp> with WidgetsBindingObserver {
  final engine = SyncEngine();
  final prefs = Prefs();
  final notifier = Notifier();

  /// ของที่ผู้ใช้สร้างเอง — อยู่ในเครื่องล้วน ไม่เกี่ยวกับ engine
  final mine = MineStore();

  /// โน้ตที่ผู้ใช้ปักไว้กับวันในปฏิทิน — อยู่ในเครื่องล้วนเหมือนกัน
  final notes = NoteStore();

  bool _booted = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    // ★ ต้องมี catchError ★
    // ถ้า load() โยน แล้วไม่มีใครรับ _ready จะไม่มีวันเป็นจริง
    // ผู้ใช้เจอจอดำเปล่าถาวร ไม่มีข้อความ ไม่มีปุ่ม แก้เองไม่ได้เลย
    prefs.load().then((_) {
      // engine ต้องรู้ค่าสวิตช์ WiFi ก่อนซิงก์รอบแรก
      engine.wifiOnly = prefs.wifiOnly;
      if (mounted) setState(() => _ready = true);
    }).catchError((Object e) {
      debugPrint('อ่านค่าที่ตั้งไว้ไม่สำเร็จ ใช้ค่าเริ่มต้นแทน: $e');
      if (mounted) setState(() => _ready = true);
    });

    // อ่านปฏิทินที่เก็บไว้ทันที ไม่ต้องรอซิงก์
    // ผู้ใช้ที่ไม่มีเน็ตจะยังเห็นวันพระได้
    engine.loadStoredCalendar().then((_) => _refreshAlarms());

    // หน้าเปิดแอปซิงก์ให้แล้ว นับเวลาจากตรงนี้
    // ไม่งั้นสลับแอปครั้งแรกหลังเปิดจะซิงก์ซ้ำทันที
    _lastSync = DateTime.now();

    // ตั้งเตือนใหม่ทุกครั้งที่ปฏิทินเปลี่ยน
    // เพราะเซิร์ฟอาจเพิ่มวันหยุดชดเชยหรือผูกบทกับวันใหม่
    engine.addListener(_refreshAlarms);

    notifier.init();

    // ── คลังของผู้ใช้ ──
    //
    // อ่านจากดิสก์ไม่ได้ก็ไม่เป็นไร หน้าจะขึ้นเป็นคลังว่าง
    // ★ ห้ามปล่อยให้ throw หลุด ★ มันจะพาแอปตายตั้งแต่เปิด
    // ทั้งที่เรื่องนี้กระทบแค่หมวดเดียว
    mine.init().catchError((Object e) {
      debugPrint('อ่านคลังของฉันไม่สำเร็จ: \$e');
    });

    // ── โน้ตของผู้ใช้ ──
    //
    // ★ ต้องตั้งเตือนใหม่หลังอ่านเสร็จ ★
    // ตอน _refreshAlarms รอบแรกทำงาน โน้ตยังอ่านไม่เสร็จ รายการจะว่าง
    // ถ้าไม่เรียกซ้ำ โน้ตที่ปักไว้จะไม่ได้ตั้งเตือนจนกว่าผู้ใช้จะแก้อะไรสักอย่าง
    notes.init().then((_) => _refreshAlarms()).catchError((Object e) {
      debugPrint('อ่านโน้ตไม่สำเร็จ: \$e');
    });

    // ── ซิงก์เมื่อกลับเข้าแอป ──
    //
    // เดิมซิงก์เฉพาะตอนเปิดแอปใหม่เท่านั้น
    // ผู้ใช้ที่เปิดค้างไว้หลายวันจะไม่เห็นเนื้อหาใหม่และปฏิทินไม่อัปเดตเลย
    //
    // ผู้ใช้ไม่ควรต้องรู้ว่ามีปุ่มซิงก์อยู่ในหน้าตั้งค่า
    WidgetsBinding.instance.addObserver(this);

    // ผู้ใช้สลับสวิตช์ในหน้าตั้งค่าแล้วต้องมีผลทันที
    prefs.addListener(_syncWifiPref);
    prefs.addListener(_refreshAlarms);

    // เพิ่ม แก้ หรือลบโน้ตแล้วต้องตั้งเตือนใหม่ทันที
    notes.addListener(_refreshAlarms);
  }

  /// สวิตช์ WiFi เปลี่ยนแล้วลองเติมเนื้อหาต่อทันที
  ///
  /// ปิดสวิตช์ทิ้งไว้บนเน็ตมือถือแล้วเพิ่งเปิด ต้องเริ่มโหลดได้เลย
  /// ไม่ใช่รอให้ปิดแอปแล้วเปิดใหม่
  bool? _lastWifiOnly;

  void _syncWifiPref() {
    // Prefs แจ้งทุกการเปลี่ยน ไม่ใช่แค่สวิตช์ WiFi
    // กดที่คั่นหนังสือหรือเปลี่ยนฉากก็เข้ามาที่นี่ ต้องเทียบก่อนทำงาน
    if (_lastWifiOnly == prefs.wifiOnly) return;
    _lastWifiOnly = prefs.wifiOnly;

    engine.wifiOnly = prefs.wifiOnly;
    engine.autoFill();
  }

  /// ครั้งล่าสุดที่ซิงก์สำเร็จ
  DateTime? _lastSync;

  /// เว้นระยะก่อนซิงก์ซ้ำ
  ///
  /// ★ ต้องเว้น ไม่งั้นสลับแอปไปมาจะยิงเซิร์ฟรัว ★
  ///
  /// สามสิบนาทีพอเพราะเนื้อหาไม่ได้เปลี่ยนทุกชั่วโมง
  /// และ /v1/head เล็กมาก ถ้าไม่มีอะไรเปลี่ยนก็จบตรงนั้น
  static const _syncGap = Duration(minutes: 30);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;

    final last = _lastSync;
    if (last != null && DateTime.now().difference(last) < _syncGap) return;

    _lastSync = DateTime.now();

    // เงียบ ๆ ไม่ขึ้นอะไรให้ผู้ใช้เห็น
    // ล้มเหลวก็ไม่เป็นไร รอบหน้าที่กลับเข้าแอปจะลองใหม่
    engine.sync();
  }

  /// ตั้งเตือนใหม่ตามปฏิทินและค่าที่ผู้ใช้เลือก
  ///
  /// ★ ต้องล้างของเก่าทุกครั้ง ★ ตัว reschedule ทำให้แล้ว
  /// ไม่งั้นเปลี่ยนเวลาเตือนแล้วจะได้เตือนสองครั้ง
  /// ลายเซ็นของสิ่งที่ใช้ตั้งเตือนรอบล่าสุด
  String? _alarmSig;

  void _refreshAlarms() {
    // ★ ผูกกับ engine ซึ่งแจ้งเปลี่ยนถี่มาก ★
    //
    // ตัวจับเวลาบันทึกตำแหน่งในหน้าสวดยิงทุก ๑๐ วินาที
    // ฟังธรรมเทศนา ๔๐ นาที = ยกเลิกและตั้งเตือนใหม่ราว ๒๔๐ รอบ
    // และทุกรอบมีเสี้ยววินาทีที่การเตือนวันพระถูกลบจนหมด
    final sig = '${engine.calendar?.revision}·${engine.calendar?.days.length}·'
        '${prefs.notifyUposatha}${prefs.notifyBuddhist}${prefs.notifyState}'
        '${prefs.notifyChinese}${prefs.notifyChristian}${prefs.notifyMinute}'
        // โน้ตเปลี่ยนก็ต้องตั้งใหม่ — นับจำนวนกับเวลาแก้ล่าสุดก็พอ
        '·${notes.total}·${_notesStamp()}';
    if (sig == _alarmSig) return;
    _alarmSig = sig;

    notifier.reschedule(
      engine.calendar,
      NotifyPrefs(
        uposatha: prefs.notifyUposatha,
        buddhistDays: prefs.notifyBuddhist,
        stateHolidays: prefs.notifyState,
        chineseDays: prefs.notifyChinese,
        christianDays: prefs.notifyChristian,
        minuteOfDay: prefs.notifyMinute,
      ),
      // ★ โน้ตส่งไปเสมอ ★ ไม่ขึ้นกับสวิตช์ห้าตัว
      notes: notes.all,
    );
  }

  /// ลายเซ็นของโน้ตทั้งหมด — ใช้ดูว่ามีอะไรเปลี่ยนจริงไหม
  ///
  /// เวลาแก้ล่าสุดอย่างเดียวไม่พอ ผู้ใช้แก้ข้อความโน้ตโดยไม่เปลี่ยนจำนวน
  /// และย้ายวันก็ไม่เปลี่ยนจำนวนเหมือนกัน
  String _notesStamp() {
    var v = 0;
    for (final n in notes.all) {
      v = (v * 31 + n.updatedAt.millisecondsSinceEpoch) & 0x3FFFFFFF;
      v = (v * 31 + n.leadDays) & 0x3FFFFFFF;
    }
    return '$v';
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    prefs.removeListener(_syncWifiPref);
    prefs.removeListener(_refreshAlarms);
    notes.removeListener(_refreshAlarms);
    engine.removeListener(_refreshAlarms);
    engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'สาธุ',
      debugShowCheckedModeBanner: false,
      theme: T.theme(),

      // ── ป้ายรุ่นมุมจอ ──
      //
      // ห่อทุกหน้าไว้ จึงเห็นได้ทุกที่โดยไม่ต้องไปเติมทีละหน้า
      // มีเฉพาะตอนพัฒนา ไม่ติดไปกับรุ่นที่ปล่อยจริง
      builder: (context, child) {
        if (!kDebugMode) return child ?? const SizedBox.shrink();
        return Stack(
          children: [
            child ?? const SizedBox.shrink(),
            Positioned(
              right: 4,
              bottom: 2,
              child: IgnorePointer(
                child: Text(
                  Config.buildTag,
                  style: const TextStyle(
                    fontSize: 8,
                    color: Color(0x59FFFFFF),
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
          ],
        );
      },

      home: !_ready
          ? const Scaffold(body: SizedBox.shrink())
          : _booted
              ? Shell(
                  engine: engine,
                  prefs: prefs,
                  notifier: notifier,
                  mine: mine,
                  notes: notes,
                )
              : SplashScreen(
                  engine: engine,
                  prefs: prefs,
                  onDone: () => setState(() => _booted = true),
                ),
    );
  }
}

// ══════════════ เปลือกหลัก ══════════════

class Shell extends StatefulWidget {
  final SyncEngine engine;
  final Prefs prefs;
  final Notifier notifier;
  final MineStore mine;
  final NoteStore notes;

  const Shell({
    super.key,
    required this.engine,
    required this.prefs,
    required this.notifier,
    required this.mine,
    required this.notes,
  });

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  /// ── แท็บล่าง ──
  ///
  /// เหลือสามอันเท่านั้น — บันทึก · หน้าหลัก · ตั้งค่า
  ///
  /// ปฏิทินย้ายไปเป็นหมวดในหน้าหลักแล้ว เพราะมันเป็นเนื้อหาเหมือนหมวดอื่น
  /// ไม่ใช่ที่ที่ต้องไปบ่อยจนต้องกินที่ในแถบล่าง
  ///
  /// 2 หน้าหลัก · 3 บันทึก · 4 ตั้งค่า
  /// เลขไม่ต่อกันเพราะเคยมีห้าแท็บ เปลี่ยนเลขจะทำให้ค่าที่ผู้ใช้ค้างไว้เพี้ยน
  int _tab = 2;

  /// หมวดที่กำลังเปิดอยู่ — null คือหน้าหลัก
  KindTile? _openKind;

  bool _showDownloads = false;

  void _go(int i) {
    setState(() {
      _tab = i;
      _openKind = null;
      _showDownloads = false;
    });
  }

  String get _title {
    if (_showDownloads) return 'กำลังโหลด';
    if (_openKind != null) return _openKind!.label;
    return switch (_tab) {

      3 => 'บันทึก',
      4 => 'ตั้งค่า',
      _ => 'สาธุ',
    };
  }

  bool get _canGoBack => _showDownloads || _openKind != null;

  Widget _page() {
    if (_showDownloads) return DownloadsScreen(engine: widget.engine, prefs: widget.prefs);
    if (_openKind != null) {
      // ปฏิทินไม่ใช่ชนิดเนื้อหาจากเซิร์ฟ จึงไม่มีรายการบทให้แสดง
      // แต่ให้ผู้ใช้เข้าถึงแบบเดียวกับหมวดอื่นเพื่อไม่ต้องเรียนรู้สองแบบ
      if (_openKind!.kind == kCalendarKind) {
        return CalendarScreen(
          engine: widget.engine,
          prefs: widget.prefs,
          notes: widget.notes,
          notifier: widget.notifier,
          onOpenItem: _openById,
        );
      }
      if (_openKind!.kind == kAskKind) {
        return AskScreen(engine: widget.engine);
      }
      return CategoryScreen(
        engine: widget.engine,
        tile: _openKind!,
        prefs: widget.prefs,
        mine: widget.mine,
      );
    }
    return switch (_tab) {

      3 => SavedScreen(engine: widget.engine, prefs: widget.prefs),
      4 => SettingsScreen(
          prefs: widget.prefs,
          engine: widget.engine,
          notifier: widget.notifier,
          onOpenDownloads: () => setState(() => _showDownloads = true),
        ),
      _ => HomeScreen(
          engine: widget.engine,
          prefs: widget.prefs,
          onOpenKind: (t) => setState(() => _openKind = t),
        ),
    };
  }

  /// เปิดบทจากรหัส — ใช้ตอนแตะบทที่ผูกไว้กับวันในปฏิทิน
  ///
  /// หาไม่เจอก็เงียบไป ไม่ขึ้นข้อความผิดพลาด
  /// เพราะบทอาจถูกลบหลังจากที่ปฏิทินโหลดมาแล้ว ซึ่งไม่ใช่ความผิดของผู้ใช้
  void _openById(String id) {
    final items = widget.engine.catalog?.items ?? const <CatalogItem>[];
    final found = items.where((i) => i.id == id).toList();
    if (found.isEmpty) return;

    final item = found.first;
    Navigator.of(context)
        .push(MaterialPageRoute(
          builder: (_) => switch (item.kind) {
            'routine' => RoutineScreen(
                engine: widget.engine, item: item, prefs: widget.prefs),
            'talk' => TalkScreen(
                engine: widget.engine, item: item, prefs: widget.prefs),
            'meditation' => VipassanaScreen(
                engine: widget.engine, item: item, prefs: widget.prefs),
            // คาถาคือตัวหนังสือล้วน — ดูคอมเมนต์ใน pages.dart
            'mantra' => ScriptureScreen(
                engine: widget.engine, item: item, prefs: widget.prefs),
            _ => PlayerScreen(
                engine: widget.engine, item: item, prefs: widget.prefs),
          },
        ))
        .then((_) => widget.engine.refreshLastPlayed());
  }

  @override
  Widget build(BuildContext context) {
    // หน้าที่มีตัวอักษรเยอะ ให้เอฟเฟกต์เบาลงอัตโนมัติ
    final contentScreen = _openKind != null || _showDownloads || _tab != 2;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AmbientBackground(
        prefs: widget.prefs,
        contentScreen: contentScreen,
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            _topBar(),
            Expanded(child: _page()),
          ]),
        ),
      ),
      bottomNavigationBar: _footer(),
    );
  }

  Widget _topBar() {
    return ListenableBuilder(
      listenable: widget.engine,
      builder: (context, _) {
        final pending = widget.engine.pending.length;

        return Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          child: Row(children: [
            // ── ปุ่มกลับ ──
            //
            // ★ ชื่อหน้ากดกลับได้ด้วย ไม่ใช่แค่ลูกศร ★
            //
            // ลูกศรตัวเดียวกว้างราว 20 พิกเซล เล็กเกินไปสำหรับนิ้วผู้ใหญ่
            // โดยเฉพาะผู้ใช้สูงอายุที่เป็นกลุ่มหลัก
            //
            // รวมลูกศรกับชื่อเป็นพื้นที่กดเดียวกัน แล้วสว่างขึ้นพร้อมกันตอนแตะ
            if (_canGoBack)
              _BackTap(
                title: _title,
                onTap: () => setState(() {
                  _showDownloads = false;
                  _openKind = null;
                }),
              )
            else ...[
              const Sigil(size: 26),
              const SizedBox(width: 9),
              GiltText(_title, size: 17, spacing: 1),
            ],
            const Spacer(),

            // ไอคอนกำลังโหลด — ไม่มีอะไรโหลดก็ซ่อนไปเลย
            // คนที่ไม่สนใจจะไม่เห็นมันตลอดชีวิตการใช้งาน
            if (pending > 0 && !_showDownloads)
              GestureDetector(
                onTap: () => setState(() => _showDownloads = true),
                child: Stack(clipBehavior: Clip.none, children: [
                  const Padding(
                    padding: EdgeInsets.all(3),
                    child: Text('↓',
                        style: TextStyle(fontSize: 17, color: T.gold)),
                  ),
                  Positioned(
                    top: -3,
                    right: -6,
                    child: Gilt(
                      radius: 8,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 1),
                      child: Text('$pending',
                          style: const TextStyle(
                              fontSize: 8.5,
                              color: Color(0xFF241A08),
                              fontWeight: FontWeight.w600)),
                    ),
                  ),
                ]),
              ),
          ]),
        );
      },
    );
  }

  // ══ footer 5 ช่อง · หน้าหลักตรงกลาง · ฟอนต์ใหญ่ ══
  Widget _footer() {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xF0100C08),
        border: Border(top: BorderSide(color: T.hair)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Stack(clipBehavior: Clip.none, children: [
            Row(children: [
              _tabItem(3, '❁', 'บันทึก'),
              const Expanded(child: SizedBox()), // ที่ของปุ่มกลาง
              _tabItem(4, '⚙', 'ตั้งค่า'),
            ]),

            // ปุ่มกลาง — วงกลมทองยกขึ้น
            // นิ้วโป้งเอื้อมง่ายที่สุด และเป็นจุดกลับบ้านเสมอ
            Positioned(
              left: 0,
              right: 0,
              top: -24,
              child: Center(
                child: GestureDetector(
                  onTap: () => _go(2),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: T.giltGradient,
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: const Color(0xFF100C08), width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: T.gold
                                .withValues(alpha: _tab == 2 ? 0.5 : 0.34),
                            blurRadius: _tab == 2 ? 32 : 22,
                          ),
                          BoxShadow(
                              color: Colors.black.withValues(alpha: 0.55),
                              blurRadius: 14,
                              offset: const Offset(0, 4)),
                        ],
                      ),
                      child: const Text('๛',
                          style: TextStyle(
                              fontSize: 22,
                              color: Color(0xFF2A1F0C),
                              fontFamily: T.serif,
                              height: 1)),
                    ),
                    const SizedBox(height: 4),
                    Text('หน้าหลัก',
                        style: TextStyle(
                            fontSize: 11.5,
                            color: _tab == 2 ? T.goldLit : T.ash)),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _tabItem(int index, String glyph, String label) {
    final on = _tab == index && _openKind == null && !_showDownloads;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _go(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (on)
              Container(
                width: 22,
                height: 1,
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  color: T.gold,
                  boxShadow: [
                    BoxShadow(
                        color: T.gold.withValues(alpha: 0.7), blurRadius: 8),
                  ],
                ),
              )
            else
              const SizedBox(height: 7),
            Text(glyph,
                style: TextStyle(
                    fontSize: 18,
                    height: 1,
                    color: on ? T.goldLit : T.ash.withValues(alpha: 0.75))),
            const SizedBox(height: 3),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 11.5, color: on ? T.goldLit : T.ash)),
          ],
        ),
      ),
    );
  }
}

/// แท็บ "วันนี้" ยังไม่มีของจริง — ต้องรอระบบกิจวัตรกับการเตือนความจำ

/// ปุ่มกลับในหัวจอหลัก — ลูกศรกับชื่อกดได้ทั้งคู่
///
/// แยกเป็นคลาสเพราะต้องจำว่านิ้วยังแตะอยู่ไหม ซึ่ง Shell ไม่ควรต้องรู้
class _BackTap extends StatefulWidget {
  final String title;
  final VoidCallback onTap;

  const _BackTap({required this.title, required this.onTap});

  @override
  State<_BackTap> createState() => _BackTapState();
}

class _BackTapState extends State<_BackTap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      // opaque = กดโดนแม้ตรงที่ว่างระหว่างลูกศรกับตัวหนังสือ
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      child: Padding(
        // สูงพอให้นิ้วกดโดนตามที่ระบบแนะนำ
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 110),
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _down ? const Color(0x24DCAE4E) : Colors.transparent,
              ),
              child: Text('‹',
                  style: TextStyle(
                    fontSize: 22,
                    color: _down ? T.goldLit : T.ash,
                  )),
            ),
            const SizedBox(width: 4),
            Text(
              widget.title,
              style: TextStyle(
                fontFamily: T.serif,
                fontSize: 17,
                color: _down ? T.goldLit : T.ivory,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
