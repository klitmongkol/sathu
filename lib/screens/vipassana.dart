// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/vipassana.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  หน้าปฏิบัติวิปัสสนา
//
//  ═══ หลักที่ยึด ═══
//
//  ★ แอปไม่รู้ว่าบทนี้เป็นการปฏิบัติแบบไหน และไม่ต้องรู้ ★
//
//  แสดงรูปกับคำที่ส่งมา ตีเสียงตามจังหวะที่กำหนด วนไปจนครบเวลา
//  ไม่มีที่ไหนในไฟล์นี้ที่ถามว่า "นี่คือการเดินหรือการนั่ง"
//
//  ถ้าวันหนึ่งต้องเพิ่มเงื่อนไขแบบนั้น แปลว่าโครงข้อมูลมีปัญหา
//  ให้กลับไปคุยกับฝั่งเซิร์ฟ อย่าแก้ที่นี่
//
//  ═══ ลำดับการเล่น ═══
//
//    เสียงเปิด × times      แสดง start.image
//    เงียบ wait_sec         ให้ผู้ใช้วางเครื่องและนั่งให้เข้าที่
//    วนลูป steps[]          ตีเสียงตอนเริ่มช่วง
//    ครบเวลา → หยุดทันที    ไม่เล่นช่วงที่ค้างให้จบก่อน
//    เงียบ 2–3 วินาที       ความเงียบเป็นสัญญาณด้วยตัวมันเอง
//    เสียงจบ × times        ห่างกัน gap_sec
//    หน้าจบ
// ═══════════════════════════════════════════════════════════════

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../back_bar.dart';
import '../models.dart';
import '../prefs.dart';
import '../scripture_paper.dart';
import '../save_button.dart';
import '../sync.dart';
import '../theme.dart';
import '../vipassana.dart';

/// ระยะของการปฏิบัติ
enum _Phase { setup, opening, waiting, running, gap, closingBell, done }

class VipassanaScreen extends StatefulWidget {
  final SyncEngine engine;
  final CatalogItem item;

  /// ใช้กับปุ่มบันทึก — เนื้อหาทุกชนิดบันทึกได้เหมือนกันหมด
  final Prefs prefs;

  const VipassanaScreen({
    super.key,
    required this.engine,
    required this.item,
    required this.prefs,
  });

  @override
  State<VipassanaScreen> createState() => _VipassanaScreenState();
}

class _VipassanaScreenState extends State<VipassanaScreen>
    with TickerProviderStateMixin {
  /// ตัวเล่นเสียงแยกจากตัวหลัก เพราะเสียงจังหวะสั้นมากและต้องตีซ้ำถี่
  final _bell = AudioPlayer();

  VipassanaDoc? _doc;
  String? _error;

  _Phase _phase = _Phase.setup;

  /// นาทีที่ผู้ใช้สะสมไว้ — กดปุ่มบวกเพิ่มได้เรื่อย ๆ
  int _minutes = 0;

  /// ความเร็ว คูณกับ sec ของทุกช่วง
  double _tempo = 1.0;

  /// ช่วงที่กำลังเล่น
  int _stepIndex = 0;

  /// เวลาที่ผ่านไปแล้วของการปฏิบัติ
  Duration _elapsed = Duration.zero;

  Timer? _stepTimer;
  Timer? _tick;

  /// ── ตัวบอกความคืบหน้าของระยะพิเศษ ──
  ///
  /// ระฆังมีหางเสียงยาวหลายวินาที ช่วงที่หางเสียงกำลังจางลง
  /// ผู้ใช้แทบไม่ได้ยินอะไร ถ้าวงแหวนนิ่งด้วยจะคิดว่าเครื่องค้าง
  ///
  /// ใช้กับตอนตีเสียงเปิด รอหลังเสียงเปิด เงียบก่อนเสียงจบ และตอนตีเสียงจบ
  DateTime? _phaseStart;
  Duration _phaseTotal = Duration.zero;
  Timer? _phaseTick;

  /// เปิดแผงทดสอบเสียง — กดจากไอคอนมุมขวาบน
  bool _showSounds = false;

  /// รหัสเสียงที่เพิ่งกดเล่น ใช้ไฮไลต์แถวนั้น
  String? _testing;

  /// ผลของการกดเล่นล่าสุด
  String? _testResult;

  /// จังหวะเต้นของวงกลม รอบละหนึ่งช่วง
  ///
  /// ★ ต้องสร้างใน initState ห้ามใช้ late final ★
  ///
  /// late final จะสร้างตอนถูกใช้ครั้งแรก ซึ่งถ้าครั้งแรกคือตอน dispose
  /// (เข้าหน้าแล้วออกก่อนที่วงกลมจะเคยแสดง) มันจะไปหา ancestor
  /// ของ widget ที่ตายไปแล้ว แล้วโยน error ทันที
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this);
    _load();
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    _tick?.cancel();
    _phaseTick?.cancel();
    _pulse.dispose();
    _bell.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      // ── ตั้งช่องเสียงให้ออกทางสื่อ ──
      //
      // เหมือนหน้าสวดมนต์กับหน้าเสียงธรรม ถ้าไม่ตั้ง เสียงอาจไปออกช่องอื่น
      // แล้วผู้ใช้เร่งเสียงสื่อจนสุดก็ไม่ดังขึ้น
      await _bell.setAndroidAudioAttributes(
        const AndroidAudioAttributes(
          contentType: AndroidAudioContentType.sonification,
          usage: AndroidAudioUsage.media,
        ),
      );
      await _bell.setVolume(1.0);

      final store = widget.engine.store;
      final local = store.entries[widget.item.id];
      if (local == null) {
        setState(() => _error = 'ยังไม่ได้ดาวน์โหลดบทนี้');
        return;
      }

      final f = store.dataFile(local.dataFile);
      final raw = await f.readAsString();
      final json = VipassanaDoc.fromJson(
          (jsonDecode(raw) as Map).cast<String, dynamic>());

      if (!mounted) return;
      setState(() {
        _doc = json;
        _tempo = json.tempo.initial;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'เปิดบทนี้ไม่ได้\n$e');
    }
  }

  // ══════════════ เสียง ══════════════

  /// เริ่มนับความคืบหน้าของระยะพิเศษ
  void _beginPhase(Duration total) {
    _phaseTick?.cancel();
    if (total <= Duration.zero) {
      _phaseStart = null;
      _phaseTotal = Duration.zero;
      return;
    }

    _phaseStart = DateTime.now();
    _phaseTotal = total;

    // วาดใหม่ถี่พอให้วงแหวนดูไหล ไม่ถี่จนเปลืองแรงเครื่อง
    _phaseTick = Timer.periodic(const Duration(milliseconds: 80), (_) {
      if (!mounted) return;
      setState(() {});
    });
  }

  void _endPhase() {
    _phaseTick?.cancel();
    _phaseTick = null;
    _phaseStart = null;
    _phaseTotal = Duration.zero;
  }

  /// ระยะเวลารวมของการตีเสียงชุดหนึ่ง
  ///
  /// ตี n ครั้ง = เว้น gap ระหว่างครั้ง (n−1 ช่วง) + รอเสียงครั้งสุดท้ายจบ
  Duration _bellDuration(VipBell bell) {
    if (!bell.plays) return Duration.zero;

    final clip = widget.item.soundById(bell.sound);
    final length = (clip?.durationMs ?? 0) > 0
        ? clip!.duration
        : const Duration(milliseconds: 900);
    final gap = bell.gapSec > 0
        ? Duration(milliseconds: (bell.gapSec * 1000).round())
        : length;

    return gap * (bell.times - 1) + length;
  }

  /// ตั้งไฟล์เสียงพร้อม MediaItem
  ///
  /// ★ just_audio_background บังคับให้ทุกไฟล์มี tag ไม่มีข้อยกเว้น ★
  /// ไม่ใส่แล้วจะหยุดทำงานทันที ไม่ใช่แค่ไม่มีแถบควบคุม
  ///
  /// ★ ใช้ id เดียวกันทุกครั้ง ★
  ///
  /// เสียงจังหวะตีซ้ำถี่มาก ถ้าใส่ id ต่างกันทุกครั้ง แถบบนหน้าจอล็อก
  /// จะกระพริบเปลี่ยนชื่อทุกวินาที ซึ่งรบกวนคนที่กำลังนั่งสมาธิ
  ///
  /// ใช้ชื่อบทเป็นตัวแทน ผู้ใช้เห็นชื่อการปฏิบัติที่กำลังทำอยู่นิ่ง ๆ
  /// ไม่ใช่ชื่อไฟล์เสียงที่เปลี่ยนไปมา
  Future<void> _setSound(String path) async {
    await _bell.setAudioSource(
      AudioSource.file(
        path,
        tag: MediaItem(
          id: widget.item.id,
          title: widget.item.title,
          artist: 'วิปัสสนา',
        ),
      ),
    );
  }

  /// ตีเสียงหนึ่งครั้ง
  ///
  /// หารหัสไม่เจอ หรือไฟล์ยังไม่มีในเครื่อง = เงียบไปเฉย ๆ
  /// ไม่ขึ้นข้อความผิดพลาด ไม่หยุดการปฏิบัติ
  Future<void> _ring(String? soundId) async {
    final clip = widget.item.soundById(soundId);
    if (clip == null) return;

    try {
      final f = widget.engine.store.audioFile(clip.fileName);
      if (!await f.exists()) return;

      await _setSound(f.path);
      await _bell.play();
    } catch (_) {
      // เสียงหายไปหนึ่งครั้งดีกว่าการปฏิบัติสะดุด
    }
  }

  /// ตีเสียงซ้ำหลายครั้ง โดยเว้นระยะตามที่กำหนด
  /// ตีเสียงซ้ำหลายครั้ง แล้วรอจนเสียงครั้งสุดท้ายจบ
  ///
  /// ★ ต้องรอหลังตีครั้งสุดท้ายด้วย ★
  ///
  /// เดิมรอเฉพาะระหว่างครั้ง พอ times เป็น 1 จึงไม่รออะไรเลย
  /// ระฆังเปิดที่ยาวหลายวินาทีถูกลูปทับตั้งแต่ยังไม่ทันดังจบ
  ///
  /// เซิร์ฟส่ง duration_ms มาให้แล้วและบอกว่าเชื่อได้ ใช้ตัวนั้นรอ
  ///
  /// ── ระยะห่างระหว่างครั้ง กับ การรอให้จบ เป็นคนละเรื่อง ──
  ///
  /// gap_sec ที่สั้นกว่าความยาวไฟล์ = ตั้งใจให้เสียงซ้อนกัน
  /// เช่นระฆังยาว 2.6 วิ แต่ตั้ง gap 2 วิ เสียงจะเหลื่อมกันเป็นระลอก
  /// นั่นคือเจตนาของคนทำเนื้อหา ต้องเคารพ ไม่ใช่ยืดให้ห่างเอง
  ///
  /// แต่หลังครั้งสุดท้ายต้องรอให้จบจริง ๆ ไม่งั้นขั้นถัดไปจะทับ
  Future<void> _ringTimes(VipBell bell) async {
    if (!bell.plays) return;

    final clip = widget.item.soundById(bell.sound);

    // ไม่รู้ความยาวไฟล์ก็เดาไว้พอประมาณ ดีกว่าไม่รอเลย
    final length = (clip?.durationMs ?? 0) > 0
        ? clip!.duration
        : const Duration(milliseconds: 900);

    final gap = bell.gapSec > 0
        ? Duration(milliseconds: (bell.gapSec * 1000).round())
        : length;

    // ระยะที่กำลังตีอยู่ตอนเริ่ม ใช้เช็คว่าผู้ใช้กดหยุดกลางคันหรือยัง
    final startedIn = _phase;

    for (var i = 0; i < bell.times; i++) {
      // ผู้ใช้กดหยุดระหว่างตี = เลิกตีที่เหลือทันที
      // ไม่งั้นระฆังจะดังต่ออีกสองครั้งหลังกลับไปหน้าตั้งเวลาแล้ว
      if (!mounted || _phase != startedIn) return;

      await _ring(bell.sound);

      // ครั้งสุดท้ายรอให้เสียงจบ ครั้งอื่นรอตามที่คนทำเนื้อหาตั้งไว้
      await Future.delayed(i < bell.times - 1 ? gap : length);
    }
  }

  // ══════════════ ลำดับการเล่น ══════════════

  Future<void> _begin() async {
    final doc = _doc;
    if (doc == null || _minutes <= 0) return;

    setState(() {
      _phase = _Phase.opening;
      _elapsed = Duration.zero;
      _stepIndex = 0;
    });

    _beginPhase(_bellDuration(doc.start));
    await _ringTimes(doc.start);
    if (!mounted || _phase != _Phase.opening) {
      _endPhase();
      return;
    }

    // เงียบให้ผู้ใช้วางเครื่องและนั่งให้เข้าที่
    if (doc.start.waitSec > 0) {
      final wait = Duration(milliseconds: (doc.start.waitSec * 1000).round());
      setState(() => _phase = _Phase.waiting);
      _beginPhase(wait);
      await Future.delayed(wait);
      if (!mounted || _phase != _Phase.waiting) {
        _endPhase();
        return;
      }
    }

    _endPhase();
    setState(() => _phase = _Phase.running);
    _startClock();
    _runStep();
  }

  void _startClock() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted || _phase != _Phase.running) return;

      setState(() => _elapsed += const Duration(milliseconds: 200));

      // ครบเวลา — หยุดทันที ไม่เล่นช่วงที่ค้างให้จบก่อน
      if (_elapsed.inSeconds >= _minutes * 60) _finish();
    });
  }

  /// เล่นช่วงปัจจุบันแล้วตั้งเวลาไปช่วงถัดไป
  ///
  /// ลูปว่าง = ไม่มีอะไรต้องทำ นาฬิกาเดินอย่างเดียวจนครบเวลา
  void _runStep() {
    final doc = _doc;
    if (doc == null || doc.steps.isEmpty) return;
    if (_phase != _Phase.running) return;

    final step = doc.steps[_stepIndex % doc.steps.length];

    // เสียงดังตอนเริ่มช่วงเสมอ — กติกาข้อเดียวที่ต้องจำ
    _ring(step.sound);

    final dur = Duration(
        microseconds: (step.duration.inMicroseconds / _tempo).round());

    // วงกลมเต้นรอบละหนึ่งช่วง
    _pulse.duration = dur;
    _pulse.forward(from: 0);

    _stepTimer?.cancel();
    _stepTimer = Timer(dur, () {
      if (!mounted || _phase != _Phase.running) return;
      setState(() => _stepIndex++);
      _runStep();
    });
  }

  Future<void> _finish() async {
    final doc = _doc;
    if (doc == null) return;

    _stepTimer?.cancel();
    _tick?.cancel();
    _pulse.stop();

    // ── เงียบก่อนเสียงจบ ──
    //
    // ความเงียบทำหน้าที่เป็นสัญญาณด้วยตัวมันเอง
    // คนที่หลับตาอยู่จะรู้ว่ามีอะไรเปลี่ยนก่อนที่เสียงจบจะดัง
    // ไม่ใช่จู่ ๆ ระฆังดังขึ้นกลางจังหวะ
    const quiet = Duration(milliseconds: 2500);
    setState(() => _phase = _Phase.gap);
    _beginPhase(quiet);
    await Future.delayed(quiet);
    if (!mounted) return;

    setState(() => _phase = _Phase.closingBell);
    _beginPhase(_bellDuration(doc.end));
    await _ringTimes(doc.end);
    if (!mounted) return;

    _endPhase();
    setState(() => _phase = _Phase.done);
  }

  void _stop() {
    _stepTimer?.cancel();
    _tick?.cancel();
    _endPhase();
    _pulse.stop();
    // ตัดเสียงที่ค้างอยู่ ไม่ปล่อยให้ระฆังดังต่อหลังกลับหน้าตั้งเวลา
    _bell.stop();
    setState(() {
      _phase = _Phase.setup;
      _elapsed = Duration.zero;
      _stepIndex = 0;
    });
  }

  // ══════════════ หน้าจอ ══════════════

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // กันปัดออกกลางการปฏิบัติโดยไม่ตั้งใจ
      canPop: _phase == _Phase.setup || _phase == _Phase.done,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmStop();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF080603),
        body: Stack(
          fit: StackFit.expand,
          children: [
            _background(),
            // ชั้นทับบาง ๆ ให้ตัวหนังสือกับปุ่มอ่านออกบนพื้นใบลาน
            //
            // เบากว่าเดิมมากเพราะพื้นผิวใบลานมืดอยู่แล้ว
            // ถ้าทับหนักเหมือนเดิมจะกลบลายกนกกับกรอบทองจนไม่เหลืออะไร
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x8C080603),
                    Color(0x1F080603),
                    Color(0x99080603),
                  ],
                  stops: [0, 0.42, 1],
                ),
              ),
            ),
            // เว้นขอบให้พ้นกรอบทองของใบลาน
            // ไม่งั้นปุ่มกับตัวหนังสือจะทับเส้นกรอบจนดูรก
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: _body(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 34),
          child: Text(_error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 12.5, height: 1.6, color: T.ember)),
        ),
      );
    }

    final doc = _doc;
    if (doc == null) {
      return const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
              strokeWidth: 2, color: Color(0xFFC8A87A)),
        ),
      );
    }

    return switch (_phase) {
      _Phase.setup => _setupView(doc),
      _Phase.done => _doneView(doc),
      _ => _practiceView(doc),
    };
  }

  /// รูปปกในวงกลม สำหรับหน้าตั้งเวลา
  ///
  /// ขนาดเล็กกว่าวงกลมตอนปฏิบัติ เพราะหน้านี้มีปุ่มกับตัวเลขต้องแบ่งที่ให้
  /// และเป็นรูปประกอบ ไม่ใช่สิ่งที่ผู้ใช้ต้องจ้อง
  Widget _coverCircle() {
    final c = widget.item.cover!;
    final f = widget.engine.store.backdropFile(c.fileName);

    return LayoutBuilder(
      builder: (context, box) {
        final d = (box.maxWidth * 0.44).clamp(110.0, 190.0);

        return SizedBox(
          width: d,
          height: d,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // วงแหวนบาง ๆ ให้ขอบรูปคมขึ้นบนพื้นเข้ม
              CustomPaint(
                size: Size(d, d),
                painter: const _Ring(progress: 0, active: false),
              ),
              ClipOval(
                child: SizedBox(
                  width: d - 14,
                  height: d - 14,
                  // ครอบตรงกลางเสมอ รูปปกไม่ได้ตัดจัตุรัสมาให้
                  child: f.existsSync()
                      ? Image.file(f, fit: BoxFit.cover, cacheWidth: 540)
                      : Image.network(
                          c.url,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              const ColoredBox(color: Color(0x66140D06)),
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ── แผงทดสอบเสียง ──

  /// เสียงทั้งหมดที่บทนี้ใช้ เรียงตามลำดับการเล่นจริง
  ///
  /// เสียงเดียวกันที่ใช้หลายช่วงจะโผล่ครั้งเดียว พร้อมบอกว่าใช้ที่ไหนบ้าง
  List<_SoundRow> _soundRows(VipassanaDoc doc) {
    final rows = <_SoundRow>[];
    final seen = <String>{};

    void add(String? id, String role) {
      if (id == null || id.isEmpty) return;
      final at = rows.indexWhere((r) => r.id == id);
      if (at >= 0) {
        rows[at] = rows[at].withRole(role);
        return;
      }
      if (!seen.add(id)) return;
      rows.add(_SoundRow(id: id, roles: [role]));
    }

    add(doc.start.sound,
        'เสียงเริ่ม${doc.start.label == null ? '' : ' · ${doc.start.label}'}');
    for (var i = 0; i < doc.steps.length; i++) {
      final st = doc.steps[i];
      add(st.sound, 'ช่วง ${i + 1}${st.label == null ? '' : ' · ${st.label}'}');
    }
    add(doc.end.sound,
        'เสียงจบ${doc.end.label == null ? '' : ' · ${doc.end.label}'}');

    return rows;
  }

  Future<void> _testSound(String id) async {
    setState(() {
      _testing = id;
      _testResult = null;
    });

    final clip = widget.item.soundById(id);
    if (clip == null) {
      setState(() => _testResult = 'ไม่มีรหัสนี้ใน sounds ที่เซิร์ฟส่งมา');
      return;
    }

    final f = widget.engine.store.audioFile(clip.fileName);
    if (!f.existsSync()) {
      setState(() => _testResult = 'ยังไม่มีไฟล์ในเครื่อง — ลองซิงก์ใหม่');
      return;
    }

    try {
      await _setSound(f.path);
      await _bell.play();
      if (!mounted) return;
      setState(() => _testResult = 'เล่นแล้ว ${clip.durationMs} มิลลิวินาที');
    } catch (e) {
      if (!mounted) return;
      setState(() => _testResult = 'เล่นไม่ได้ $e');
    }
  }

  Widget _soundPanel(VipassanaDoc doc) {
    final rows = _soundRows(doc);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: const Color(0xE60A0704),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0x40C8A87A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'เสียงที่บทนี้ใช้ · ${widget.item.sounds.length} ไฟล์จากเซิร์ฟ',
            style: const TextStyle(
                fontSize: 9.5, letterSpacing: 1.2, color: Color(0x8CC8A87A)),
          ),

          // ── เวอร์ชันของบท ──
          //
          // ★ ดูตัวนี้ก่อนสรุปว่าแอปพัง ★
          //
          // ข้อมูลที่คนทำเนื้อหายังไม่กดบันทึกเวอร์ชันจะไม่มาถึงแอป
          // ถ้าไม่เจอรูปปกหรือ start.image ให้ดูเลขนี้ก่อน
          // ถ้ายังเป็นเลขเดิมแปลว่าเป็นเรื่องเนื้อหา ไม่ใช่เรื่องโค้ด
          Text(
            'บทเวอร์ชัน ${widget.item.version}'
            '${widget.item.cover == null ? ' · ยังไม่มีรูปปก' : ' · มีรูปปก'}',
            style: TextStyle(
              fontSize: 9.5,
              color: widget.item.cover == null
                  ? const Color(0xB3D9743C)
                  : const Color(0x8CC8A87A),
            ),
          ),

          const SizedBox(height: 8),

          if (rows.isEmpty)
            const Text('บทนี้ไม่มีเสียงเลย — ลูปเงียบล้วน',
                style: TextStyle(fontSize: 11, color: Color(0x99C8A87A)))
          else
            for (final r in rows) _soundRow(r),

          if (_testResult != null) ...[
            const SizedBox(height: 8),
            Text(
              _testResult!,
              style: TextStyle(
                fontSize: 10.5,
                color: _testResult!.startsWith('เล่นแล้ว')
                    ? const Color(0xFFF2E2C2)
                    : const Color(0xFFD9743C),
              ),
            ),
          ],

          const SizedBox(height: 8),
          const Text(
            'กดปุ่มเพื่อฟังทีละเสียง · ไล่จากเสียงเริ่มไปเสียงจบ',
            style: TextStyle(fontSize: 9, height: 1.5, color: Color(0x73C8A87A)),
          ),
        ],
      ),
    );
  }

  Widget _soundRow(_SoundRow r) {
    final clip = widget.item.soundById(r.id);
    final exists = clip != null &&
        widget.engine.store.audioFile(clip.fileName).existsSync();
    final active = _testing == r.id;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _testSound(r.id),
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active
                    ? const Color(0x33E8C173)
                    : const Color(0x14C8A87A),
                border: Border.all(
                  color: exists
                      ? const Color(0x8CC8A87A)
                      : const Color(0x59D9743C),
                ),
              ),
              child: Icon(
                exists ? Icons.play_arrow : Icons.close,
                size: 15,
                color: exists
                    ? const Color(0xFFE8C173)
                    : const Color(0xFFD9743C),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.roles.join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 11, color: Color(0xFFF2E2C2)),
                ),
                Text(
                  clip == null
                      ? 'รหัส ${r.id} — ไม่พบใน sounds'
                      : '${clip.title} · ${(clip.bytes / 1024).toStringAsFixed(0)} KB'
                          '${exists ? '' : ' · ยังไม่มีในเครื่อง'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    color: exists
                        ? const Color(0x8CC8A87A)
                        : const Color(0xB3D9743C),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── ตั้งเวลา ──

  Widget _setupView(VipassanaDoc doc) {
    return Column(
      children: [
        _header(),
        if (_showSounds) _soundPanel(doc),
        const Spacer(),

        // รูปปกในวงกลม เหนือตัวเลขนาที
        //
        // ให้ผู้ใช้เห็นว่าเลือกบทถูกแล้วก่อนกดเริ่ม
        // ไม่มีรูปปกก็ไม่แสดงอะไร ไม่เว้นช่องว่างไว้
        if (widget.item.cover != null) ...[
          _coverCircle(),
          const SizedBox(height: 24),
        ],

        Text(
          _minutes == 0 ? 'เลือกเวลา' : '$_minutes นาที',
          style: TextStyle(
            fontFamily: T.serif,
            fontSize: _minutes == 0 ? 22 : 46,
            color: const Color(0xFFF2E2C2),
          ),
        ),

        const SizedBox(height: 26),

        // ── ปุ่มบวกนาทีที่กดสะสมได้ ──
        //
        // กด 10 แล้ว 30 = 40 นาที ไม่ต้องมีช่องพิมพ์ตัวเลข
        // เพราะผู้ใช้สูงอายุพิมพ์บนจอสัมผัสลำบาก
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in const [10, 15, 30, 60]) _addButton(m),
          ],
        ),

        if (_minutes > 0) ...[
          const SizedBox(height: 14),
          TextButton(
            onPressed: () => setState(() => _minutes = 0),
            child: const Text('เริ่มใหม่',
                style: TextStyle(fontSize: 12, color: Color(0x99C8A87A))),
          ),
        ],

        if (doc.tempo.adjustable) ...[
          const SizedBox(height: 20),
          _tempoRow(doc.tempo),
        ],

        const Spacer(),

        Padding(
          padding: const EdgeInsets.fromLTRB(30, 0, 30, 34),
          child: GestureDetector(
            onTap: _minutes > 0 ? _begin : null,
            child: Container(
              height: 54,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(27),
                gradient: _minutes > 0
                    ? const LinearGradient(
                        colors: [Color(0xFFF3DCA4), Color(0xFFC08F35)])
                    : null,
                color: _minutes > 0 ? null : const Color(0x1FC8A87A),
              ),
              alignment: Alignment.center,
              child: Text(
                'เริ่ม',
                style: TextStyle(
                  fontSize: 16,
                  fontFamily: T.serif,
                  color: _minutes > 0
                      ? const Color(0xFF241A08)
                      : const Color(0x59F2E2C2),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _addButton(int m) {
    return GestureDetector(
      onTap: () => setState(() => _minutes += m),
      child: Container(
        // ห้าปุ่มต้องพอดีจอแคบ 360 — 58×5 + ช่องไฟ 8×4 = 322
        width: 58,
        height: 42,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(21),
          border: Border.all(color: const Color(0x59C8A87A)),
        ),
        alignment: Alignment.center,
        child: Text('+$m',
            style: const TextStyle(fontSize: 14.5, color: Color(0xFFE8C173))),
      ),
    );
  }

  Widget _tempoRow(VipTempo t) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Column(
        children: [
          Text('ความเร็ว ${_tempo.toStringAsFixed(1)}×',
              style: const TextStyle(fontSize: 11, color: Color(0x99C8A87A))),
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 2,
              activeTrackColor: T.gold,
              inactiveTrackColor: const Color(0x38C8A87A),
              thumbColor: const Color(0xFFF2E2C2),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.5),
            ),
            child: Slider(
              value: _tempo.clamp(t.min, t.max),
              min: t.min,
              max: t.max,
              divisions: ((t.max - t.min) / t.step).round().clamp(1, 100),
              onChanged: (v) => setState(() => _tempo = v),
            ),
          ),
        ],
      ),
    );
  }

  // ── กำลังปฏิบัติ ──

  Widget _practiceView(VipassanaDoc doc) {
    final remain = Duration(seconds: _minutes * 60) - _elapsed;
    final step = doc.steps.isEmpty
        ? null
        : doc.steps[_stepIndex % doc.steps.length];

    return Column(
      children: [
        _header(),
        const Spacer(),

        _medallion(doc, step),

        const SizedBox(height: 26),

        // คำประจำช่วง — ไม่มีก็ไม่แสดงอะไร ไม่ใส่ข้อความแทนเอง
        SizedBox(
          height: 40,
          child: Center(
            child: Text(
              _phaseLabel(doc, step),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: T.serif,
                fontSize: 26,
                color: Color(0xFFF2E2C2),
              ),
            ),
          ),
        ),

        const Spacer(),

        if (_phase == _Phase.running)
          Text(
            _fmt(remain.isNegative ? Duration.zero : remain),
            style: const TextStyle(fontSize: 15, color: Color(0xA6C8A87A)),
          ),

        const SizedBox(height: 22),

        TextButton(
          onPressed: _confirmStop,
          child: const Text('หยุด',
              style: TextStyle(fontSize: 13, color: Color(0x99C8A87A))),
        ),
        const SizedBox(height: 22),
      ],
    );
  }

  /// คำใต้วงกลม
  ///
  /// ระยะพิเศษบอกว่ากำลังทำอะไรอยู่ เพราะช่วงนั้นไม่มีคำจากเนื้อหา
  /// และผู้ใช้ต้องรู้ว่ายังไม่ถึงเวลาปฏิบัติ ไม่ใช่แอปค้าง
  /// คำใต้วงกลม
  ///
  /// ★ คำจากเซิร์ฟมาก่อนคำตั้งต้นของแอปเสมอ ★
  ///
  /// ถ้าเจ้าของเนื้อหาพิมพ์คำไว้ใน start.label หรือ end.label
  /// ต้องใช้ของเขา ไม่งั้นเขาจะไม่รู้ว่าทำไมคำที่พิมพ์ไม่ขึ้น
  ///
  /// ── คำตั้งต้นเมื่อเซิร์ฟไม่ได้ส่งมา ──
  ///
  /// บอกสิ่งที่ผู้ใช้ควรทำ ไม่ใช่สิ่งที่แอปกำลังทำ
  /// "เสียงเริ่ม" เป็นการรายงานกลไก ส่วน "ตั้งจิต" คือคำสั่งที่ทำตามได้
  ///
  /// ── ช่วงเงียบไม่มีคำ ──
  ///
  /// ทั้งตอนรอหลังเสียงเปิดและตอนเงียบก่อนเสียงจบ
  /// ความเงียบเป็นสัญญาณด้วยตัวมันเอง ถ้าใส่คำจะกลายเป็นการอธิบาย
  /// สิ่งที่ตั้งใจให้เงียบ
  String _phaseLabel(VipassanaDoc doc, VipStep? step) => switch (_phase) {
        _Phase.opening => doc.start.label ?? 'ตั้งจิต',
        _Phase.waiting => '',
        _Phase.gap => '',
        _Phase.closingBell => doc.end.label ?? 'อนุโมทนา',
        _ => step?.label ?? '',
      };

  /// วงกลมกลางจอ
  ///
  /// รูปมาจากรหัสที่ส่งมา ไม่มีรูปก็เป็นวงเรียบ ๆ ตามจังหวะ
  /// ★ ไม่มีที่ไหนถามว่าเป็นการเดินหรือการนั่ง ★
  Widget _medallion(VipassanaDoc doc, VipStep? step) {
    final imageId = switch (_phase) {
      _Phase.opening || _Phase.waiting => doc.start.image,
      _Phase.gap || _Phase.closingBell => doc.end.image,
      _ => step?.image,
    };

    return LayoutBuilder(
      builder: (context, box) {
        final d = (box.maxWidth * 0.62).clamp(160.0, 280.0);

        return AnimatedBuilder(
          animation: _pulse,
          builder: (context, child) {
            // เต้นรอบละหนึ่งช่วง ช่วงยาวก็เต้นช้า ช่วงสั้นก็เต้นเร็ว
            final beat = _phase == _Phase.running
                ? 1 + 0.05 * (1 - (_pulse.value * 2 - 1).abs())
                : 1.0;

            return Transform.scale(
              scale: beat,
              child: SizedBox(width: d, height: d, child: child),
            );
          },
          child: Stack(
            alignment: Alignment.center,
            children: [
              // วงแหวนบอกเวลาที่เหลือของทั้งการปฏิบัติ
              //
              // จำเป็นเพราะบทที่มีช่วงเดียวยาว 5 นาทีจะดูเหมือนแอปค้าง
              // ถ้าไม่มีอะไรขยับเลย
              CustomPaint(
                size: Size(d, d),
                painter: _Ring(
                  progress: _ringProgress(),
                  active: _phase == _Phase.running,
                ),
              ),
              ClipOval(
                child: SizedBox(
                  width: d - 26,
                  height: d - 26,
                  child: _medallionInner(imageId),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// ความคืบหน้าที่วงแหวนแสดง
  ///
  /// ★ ระยะพิเศษแสดงความคืบหน้าของระยะนั้น ไม่ใช่ของทั้งการปฏิบัติ ★
  ///
  /// ตอนตีระฆังเปิด ผู้ใช้ยังไม่ได้เริ่มปฏิบัติ วงแหวนที่นิ่งอยู่ 0
  /// จะทำให้คิดว่าเครื่องค้าง โดยเฉพาะช่วงที่หางเสียงจางลงจนแทบไม่ได้ยิน
  ///
  /// ให้วงแหวนเดินตามความยาวของเสียงแทน ผู้ใช้จะเห็นว่ายังทำงานอยู่
  /// และรู้ว่าอีกนานแค่ไหนจะได้เริ่ม
  double _ringProgress() {
    final start = _phaseStart;
    if (start != null && _phaseTotal > Duration.zero) {
      final passed = DateTime.now().difference(start).inMilliseconds;
      return (passed / _phaseTotal.inMilliseconds).clamp(0.0, 1.0);
    }

    if (_minutes == 0) return 0;
    return (_elapsed.inMilliseconds / (_minutes * 60000)).clamp(0.0, 1.0);
  }

  Widget _medallionInner(String? imageId) {
    final catalog = widget.engine.catalog;
    final b = imageId == null ? null : catalog?.backdropById(imageId);

    if (b == null) {
      return const ColoredBox(color: Color(0x66140D06));
    }

    final f = widget.engine.store.backdropFile(b.fileName);

    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0x66140D06)),

        // ครอบตรงกลางแล้วแสดงไปเลย ไม่ปฏิเสธภาพที่ไม่ใช่จัตุรัส
        //
        // ภาพที่เพี้ยนสัดส่วนยังดีกว่าวงกลมว่างเปล่า
        // โดยที่คนทำเนื้อหาไม่รู้ว่าทำไม
        if (f.existsSync())
          Image.file(f, fit: BoxFit.cover)
        else
          Image.network(
            b.url,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
      ],
    );
  }

  // ── หน้าจบ ──

  Widget _doneView(VipassanaDoc doc) {
    final body = _closingBody(doc.closing.text);

    // ขนาดตัวอักษรลดตามจำนวนวรรค วรรคเยอะก็ตัวเล็กลง
    final size = switch (body.length) {
      0 || 1 || 2 || 3 => 15.5,
      4 || 5 => 14.5,
      6 || 7 => 13.5,
      _ => 12.5,
    };

    return Column(
      children: [
        _header(),
        const Spacer(),

        // ── ข้อความปิดท้าย ──
        //
        // ★ ต้องพอดีจอเสมอ ห้ามให้เลื่อน ★
        //
        // หน้าจบเป็นหน้าที่ผู้ใช้เพิ่งลืมตาขึ้นมา ถ้าต้องเลื่อนอ่าน
        // จะพลาดข้อความครึ่งหลังไปเลยเพราะไม่รู้ว่ามีต่อ
        //
        // ★ แบ่งบรรทัดตามช่องว่างที่คนเขียนใส่ไว้ ห้ามปล่อยให้ระบบตัด ★
        //
        // Flutter ตัดคำไทยไม่เก่ง ปล่อยไว้จะได้ "ทั้ง/หลาย" กับ "ธร/รม"
        // ที่แตกกลางคำจนอ่านสะดุด
        Flexible(
          child: FittedBox(
            // กันพลาดอีกชั้น จอเตี้ยผิดปกติหรือข้อความยาวเกินคาด
            // ก็ยังย่อลงให้พอดีแทนที่จะถูกตัด
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // คำนำตัวใหญ่ — ตาจับได้ทันทีว่าจบแล้วก่อนเริ่มอ่าน
                Text(
                  _closingHead(doc.closing.text),
                  style: const TextStyle(
                    fontFamily: T.serif,
                    fontSize: 42,
                    letterSpacing: 5,
                    color: Color(0xFFF8E3AE),
                    shadows: [
                      Shadow(
                          color: Color(0xB30C0600),
                          blurRadius: 12,
                          offset: Offset(0, 3)),
                    ],
                  ),
                ),

                // ข้ามเนื้อความถ้าข้อความสั้นพอที่จะเป็นคำนำอยู่แล้ว
                // ไม่งั้นจะเห็นคำเดียวกันสองที่ซ้อนกัน
                if (body.isEmpty) ...[
                  const SizedBox(height: 20),
                  _sealLine(),
                ] else ...[
                  const SizedBox(height: 16),
                  _sealLine(),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 26),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final line in body)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              line,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: size,
                                height: 1.7,
                                color: const Color(0xE0E6D6B6),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),

        const SizedBox(height: 20),
        Text('ปฏิบัติ ${_thai(_minutes)} นาที',
            style: const TextStyle(fontSize: 11.5, color: Color(0x8CC8A87A))),

        const Spacer(),

        // ── ปุ่มปิดท้าย ──
        //
        // ★ คำบนปุ่มมาจาก closing.button ไม่ใช่คำตายตัว ★
        //
        // again = กลับไปหน้าตั้งเวลา · close กับ sathu = ออกจากหน้านี้
        Padding(
          padding: const EdgeInsets.fromLTRB(30, 0, 30, 34),
          child: GestureDetector(
            onTap: () {
              if (doc.closing.button == 'again') {
                setState(() {
                  _phase = _Phase.setup;
                  _elapsed = Duration.zero;
                  _stepIndex = 0;
                });
              } else {
                Navigator.of(context).maybePop();
              }
            },
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: const Color(0x8CC8A87A)),
              ),
              alignment: Alignment.center,
              child: Text(
                doc.closing.buttonLabel,
                style:
                    const TextStyle(fontSize: 15, color: Color(0xFFE8C173)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// ความยาวที่ถือว่าสั้นพอจะเป็นคำนำได้เอง
  static const _headMax = 14;

  /// คำนำตัวใหญ่ของหน้าจบ
  ///
  /// ข้อความสั้นใช้เป็นคำนำเลย · ข้อความยาวใช้ "สาธุ" นำแล้วเนื้อความตามล่าง
  /// ไม่มีข้อความเลยก็ยังมี "สาธุ" เพราะหน้าจบต้องมีอะไรบอกว่าจบ
  String _closingHead(String? text) {
    final t = text?.trim() ?? '';
    if (t.isEmpty) return 'สาธุ';
    return t.length <= _headMax ? t : 'สาธุ';
  }

  /// เนื้อความหน้าจบ แบ่งเป็นวรรค
  ///
  /// ★ แบ่งตามช่องว่างที่คนเขียนใส่ไว้ ★
  ///
  /// Flutter ตัดคำไทยไม่เก่ง ปล่อยให้ตัดเองจะได้ "ทั้ง/หลาย" กับ "ธร/รม"
  /// ที่แตกกลางคำจนอ่านสะดุด ช่องว่างที่คนทำเนื้อหาใส่คือจุดที่เขาตั้งใจให้หยุด
  ///
  /// ว่างเมื่อข้อความสั้นพอที่จะเป็นคำนำอยู่แล้ว
  /// จะได้ไม่เห็นคำเดียวกันสองที่ซ้อนกัน
  List<String> _closingBody(String? text) {
    final t = text?.trim() ?? '';
    if (t.isEmpty || t.length <= _headMax) return const [];

    return t
        .split(RegExp(r'\s+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  /// เส้นคั่นแบบคัมภีร์ ตัวเดียวกับที่ใช้ปิดท้ายบทสวดในหน้ากิจกรรม
  Widget _sealLine() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 52,
          height: 1,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
                colors: [Color(0x00C69E56), Color(0x99C69E56)]),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 9),
          child: Text('๛',
              style: TextStyle(fontSize: 11, color: Color(0xB3C69E56))),
        ),
        Container(
          width: 52,
          height: 1,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
                colors: [Color(0x99C69E56), Color(0x00C69E56)]),
          ),
        ),
      ],
    );
  }

  /// เลขไทย — หน้านี้ใช้ธีมคัมภีร์ ตัวเลขจึงควรเป็นไทยด้วย
  String _thai(int n) {
    const d = ['๐', '๑', '๒', '๓', '๔', '๕', '๖', '๗', '๘', '๙'];
    return n.toString().split('').map((c) => d[int.parse(c)]).join();
  }

  // ── ส่วนประกอบ ──

  Widget _header() {
    return BackBar(
      title: widget.item.title,
      // กำลังปฏิบัติอยู่ต้องถามก่อน ไม่ใช่ถอยกลับเลย
      onBack: _confirmStop,
      action: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // บันทึกได้เฉพาะตอนยังไม่เริ่ม
          // ระหว่างปฏิบัติผู้ใช้ไม่ควรต้องคิดเรื่องอื่น
          if (_phase == _Phase.setup)
            SaveButton(prefs: widget.prefs, itemId: widget.item.id),
          if (kDebugMode && _phase == _Phase.setup)
            IconButton(
              tooltip: 'ทดสอบเสียง',
              onPressed: () => setState(() => _showSounds = !_showSounds),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              icon: Icon(
                _showSounds ? Icons.graphic_eq : Icons.volume_up_outlined,
                size: 19,
                color: _showSounds
                    ? const Color(0xFFE8C173)
                    : const Color(0x8CC8A87A),
              ),
            ),
        ],
      ),
    );
  }

  Widget _background() {
    // ── พื้นผิวใบลานเดียวกับหน้ากิจกรรมทางศาสนา ──
    //
    // ทั้งสองหมวดเป็นการปฏิบัติที่ทำตามลำดับ จึงควรรู้สึกเป็นชุดเดียวกัน
    // ใช้ตัววาดตัวเดียวกัน ไม่ได้ทำพื้นผิวใหม่ให้ต่างกันโดยไม่จำเป็น
    //
    // ★ อย่าเปลี่ยนไปใช้ไล่สีธรรมดา ★
    // เจ้าของโปรเจกต์สั่งให้ทั้งสองหมวดใช้ธีมเดียวกัน
    //
    // เมล็ดสุ่มมาจากรหัสบท แต่ละบทจึงได้คราบไม่ซ้ำกัน
    // และบทเดิมได้คราบเดิมทุกครั้งที่เปิด ไม่กระพริบเปลี่ยนลาย
    return CustomPaint(
      painter: ScripturePaper(seed: widget.item.id.hashCode & 0xFF, age: 1.0),
      size: Size.infinite,
    );
  }

  void _confirmStop() {
    if (_phase == _Phase.setup || _phase == _Phase.done) {
      Navigator.of(context).maybePop();
      return;
    }

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF14100A),
        title: const Text('หยุดการปฏิบัติ',
            style: TextStyle(fontSize: 16, color: Color(0xFFF2E2C2))),
        content: const Text('ยังไม่ครบเวลาที่ตั้งไว้',
            style: TextStyle(fontSize: 13, color: Color(0x99C8A87A))),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('ทำต่อ',
                style: TextStyle(color: Color(0xFFE8C173))),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _stop();
            },
            child: const Text('หยุด', style: TextStyle(color: T.ember)),
          ),
        ],
      ),
    );
  }

  String _fmt(Duration d) {
    final t = d.inSeconds;
    final h = t ~/ 3600;
    final m = (t % 3600) ~/ 60;
    final s = (t % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
  }
}

/// วงแหวนบอกเวลาที่เหลือ
class _Ring extends CustomPainter {
  final double progress;
  final bool active;

  const _Ring({required this.progress, required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;

    canvas.drawCircle(
        c,
        r - 6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0x33D6B474));

    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r - 6),
        -1.5707963,
        6.2831853 * progress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFE8C173),
      );
    }

    canvas.drawCircle(
        c,
        r - 1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x40C69E56));
  }

  @override
  bool shouldRepaint(_Ring old) =>
      old.progress != progress || old.active != active;
}

/// หนึ่งแถวในแผงทดสอบเสียง
class _SoundRow {
  final String id;

  /// ใช้ที่ไหนบ้าง — เสียงเดียวกันอาจใช้หลายช่วง
  final List<String> roles;

  const _SoundRow({required this.id, required this.roles});

  _SoundRow withRole(String r) =>
      _SoundRow(id: id, roles: [...roles, r]);
}
