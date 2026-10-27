// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/player.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  หน้าสวดมนต์
//
//  แสดงวรรคเดียว — วรรคที่กำลังสวด อยู่กลางจอ ตัวใหญ่
//  วรรคก่อนหน้าเหลือเป็นเงาจาง วรรคถัดไปแสดงเล็ก ๆ ไว้ให้เตรียมตัว
//  ถ้าไม่เห็นล่วงหน้า พอขึ้นวรรคใหม่จะสวดไม่ทัน
//
//  แถบควบคุมเป็นลิ้นชัก เลื่อนซ่อนเองหลังกดเล่น
//  ปัดขึ้นหรือแตะที่ใดก็ได้เพื่อเรียกกลับ
//  ตอนซ่อนยังเหลือแถบจับกับเส้นความคืบหน้าไว้
//  ถ้าซ่อนหายเกลี้ยงผู้ใช้จะไม่รู้ว่าเรียกกลับยังไง
//
//  ค่าจังหวะทั้งหมดมาจาก features.player_ui ของเซิร์ฟ
// ═══════════════════════════════════════════════════════════════

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../backdrop_art.dart';
import '../features.dart';
import '../karaoke.dart';
import '../models.dart';
import '../prefs.dart';
import '../save_button.dart';
import '../sync.dart';
import '../theme.dart';

class PlayerScreen extends StatefulWidget {
  final SyncEngine engine;
  final CatalogItem item;

  /// ใช้กับปุ่มบันทึก — เนื้อหาทุกชนิดบันทึกได้เหมือนกันหมด
  final Prefs prefs;

  const PlayerScreen({
    super.key,
    required this.engine,
    required this.item,
    required this.prefs,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with TickerProviderStateMixin {
  final _player = AudioPlayer();
  Ticker? _ticker;

  late final PlayerUi _ui;

  KaraokeDoc? _doc;
  String? _error;

  Duration _pos = Duration.zero;
  int _line = -1;

  bool _showTranslation = true;

  /// สวดจบแล้ว — แสดงหน้าจบแทนเนื้อบท
  bool _finished = false;

  // ── ลิ้นชัก ──
  bool _open = true;
  double _drag = 0;
  Timer? _hideTimer;
  Timer? _saveTimer;

  /// ข้อความแจ้งสั้น ๆ กลางจอ null = ไม่แสดง
  String? _flashText;
  Timer? _flashTimer;

  // ── ภาพพื้นหลัง ──
  //
  // ถ้ามีไฟล์ภาพจากเซิร์ฟจะใช้ไฟล์ ถ้าไม่มีก็ใช้ลายที่วาดด้วยโค้ด
  // จำนวนที่สลับได้ = ไฟล์ที่โหลดสำเร็จจริง หรือจำนวนลายทั้งหมด
  final _rand = Random();

  /// เก็บทั้งไฟล์และขนาดจริง เพราะต้องรู้สัดส่วนก่อนวาด
  List<_Backdrop> _backdrops = const [];
  int _bdIndex = 0;
  Duration _lastSwap = Duration.zero;

  /// รอบการเลื่อนลายช้า ๆ 0–1
  double _drift = 0;

  bool get _usingArt => _backdrops.isEmpty;

  /// บทนี้มีภาพของตัวเองไหม
  ///
  /// มี = ตั้งใจให้เห็นภาพชุดนี้ จึงกั้นฉากหลังเดิมออกไปให้หมด
  ///      ภาพจะได้แสดงเต็มที่ตามที่คนทำเนื้อหาเลือกมา
  /// ไม่มี = ใช้ของพื้นฐาน ปล่อยให้ฉากหลังเดิมของแอปทำงานตามปกติ
  bool _hasOwnScene = false;
  int get _bdCount => _usingArt ? BackdropArt.values.length : _backdrops.length;

  /// ชื่อพื้นหลังปัจจุบัน — ใช้บอกผู้ใช้ตอนกดสลับ
  ///
  /// แยกให้ชัดว่าเป็นลายวาดหรือภาพจริง
  /// เวลาทดสอบจะได้รู้ทันทีว่าภาพจากเซิร์ฟมาถึงหรือยัง
  String get _bdLabel {
    if (_usingArt) {
      final a = BackdropArt.values[_bdIndex % BackdropArt.values.length];
      return 'ลาย${a.label}';
    }
    final src = _hasOwnScene ? 'ของบทนี้' : 'ชุดพื้นฐาน';
    return 'ภาพ ${_bdIndex + 1} จาก ${_backdrops.length} · $src';
  }

  static const _drawerHeight = 178.0;
  static const _gripHeight = 34.0;

  @override
  void initState() {
    super.initState();
    _ui = PlayerUi.from(widget.engine.features);
    _load();

    // ภาพพื้นหลังอาจโหลดเสร็จหลังเปิดหน้านี้แล้ว
    // ถ้าไม่ฟังไว้ ผู้ใช้ต้องปิดเปิดหน้าใหม่ถึงจะเห็น
    widget.engine.addListener(_onEngineChanged);
  }

  Future<void> _onEngineChanged() async {
    if (!mounted) return;
    final found = await _loadBackdrops();
    if (!mounted) return;
    if (found.length != _backdrops.length) {
      setState(() {
        _backdrops = found;

        // ── ภาพเพิ่งโหลดเสร็จระหว่างที่สวดอยู่ ──
        //
        // ★ ยังต้องเปิดด้วยภาพแรกที่เจ้าของเลือก ไม่สุ่ม ★
        //
        // เดิมสุ่มตรงนี้ ทำให้ผู้ใช้ที่เปิดบทตอนภาพยังโหลดไม่เสร็จ
        // เห็นภาพรองแทนภาพเปิดบท — ซึ่งเป็นคนละพฤติกรรมกับคนที่โหลดครบแล้ว
        //
        // ปัดเข้าช่วงเผื่อไว้ เพราะจำนวนภาพอาจลดลงเมื่อเจ้าของถอดภาพออก
        if (found.isNotEmpty && _bdIndex >= found.length) _bdIndex = 0;
      });
      if (found.isNotEmpty) _flash('พื้นหลัง · $_bdLabel');
    }
  }

  @override
  void dispose() {
    widget.engine.removeListener(_onEngineChanged);
    _ticker?.dispose();
    _hideTimer?.cancel();
    _saveTimer?.cancel();
    _flashTimer?.cancel();
    _mark();
    _player.dispose();
    super.dispose();
  }

  /// จำว่าค้างไว้ตรงไหน
  ///
  /// บันทึกเป็นระยะด้วย ไม่ใช่แค่ตอนออก
  /// เพราะผู้ใช้อาจปัดปิดแอปทิ้งไปเลยโดยไม่กดย้อนกลับ
  void _mark() {
    if (_doc == null) return;
    widget.engine.history
        .mark(widget.item.id, _pos, _player.duration)
        .then((_) => widget.engine.refreshLastPlayed());
  }

  Future<void> _load() async {
    try {
      // ── ตั้งช่องเสียงให้ออกทางสื่อ ──
      //
      // ค่าตั้งต้นของระบบไม่รับประกันว่าจะเป็นช่องสื่อ ถ้าไปออกทางช่องอื่น
      // ผู้ใช้เร่งตัวเลื่อนเสียงสื่อจนสุดก็ไม่ดังขึ้น เพราะ Android
      // คุมแต่ละช่องด้วยตัวเลื่อนคนละตัว
      //
      // ตั้งเหมือนหน้าเสียงธรรม จะได้ไม่มีหน้าไหนดังกว่าหน้าไหน
      await _player.setAndroidAudioAttributes(
        const AndroidAudioAttributes(
          contentType: AndroidAudioContentType.speech,
          usage: AndroidAudioUsage.media,
        ),
      );
      await _player.setVolume(1.0);

      final store = widget.engine.store;
      final local = store.entries[widget.item.id];
      if (local == null) {
        setState(() => _error = 'ยังไม่ได้ดาวน์โหลดบทนี้');
        return;
      }

      final doc = await KaraokeDoc.fromFile(store.dataFile(local.dataFile));

      if (local.audioFile != null) {
        final f = store.audioFile(local.audioFile!);
        if (await f.exists()) {
          // ── ต้องมี MediaItem เสมอ ──
          //
          // ★ just_audio_background บังคับ ไม่มีข้อยกเว้น ★
          //
          // ถ้าตั้งไฟล์โดยไม่มี tag มันจะหยุดทำงานทันทีพร้อมข้อความ
          // "you should always set a MediaItem tag on every AudioSource"
          // ไม่ใช่แค่ไม่มีแถบควบคุมอย่างที่เข้าใจตอนแรก
          //
          // ผลพลอยได้คือบทสวดเล่นต่อได้เมื่อออกจากแอปด้วย
          // ซึ่งเหมาะกับคนที่วางมือถือแล้วสวดตามโดยปล่อยจอดับ
          await _player.setAudioSource(
            AudioSource.file(
              f.path,
              tag: MediaItem(
                id: widget.item.id,
                title: widget.item.title,
                artist: widget.item.subtitle ?? 'บทสวดมนต์',
                duration: widget.item.audio?.durationMs != null
                    ? Duration(milliseconds: widget.item.audio!.durationMs)
                    : null,
              ),
            ),
          );

          // สวดต่อจากที่ค้างไว้ ถ้าเป็นบทเดิม
          final resume = widget.engine.history.resumeFor(widget.item.id);
          if (resume > Duration.zero) await _player.seek(resume);
        }
      }

      _backdrops = await _loadBackdrops();
      if (_backdrops.isNotEmpty) {
        // เปิดบทด้วยภาพแรกที่ผูกไว้เสมอ ไม่สุ่ม
        //
        // ภาพแรกคือภาพที่คนทำเนื้อหาเลือกให้เป็นหน้าตาของบทนี้
        // ถ้าสุ่มตั้งแต่แรก ผู้ใช้อาจเปิดมาเจอภาพรองที่ไม่ได้ตั้งใจให้เห็นก่อน
        // ส่วนภาพถัดไปค่อยสุ่ม เพื่อไม่ให้ซ้ำรูปเดิมทุกครั้งที่สวด
        _bdIndex = 0;
      } else {
        // ยังไม่มีภาพในเครื่อง — ลองโหลดเงียบ ๆ ระหว่างที่สวดไปก่อน
        // ระหว่างนี้ใช้ลายวาดแทน ไม่ต้องรอ
        unawaited(widget.engine.syncBackdrops());
      }

      _ticker = createTicker((_) => _onTick(_player.position))..start();

      _player.playerStateStream.listen((st) {
        if (!mounted) return;
        final done = st.processingState == ProcessingState.completed;
        if (done != _finished) {
          setState(() => _finished = done);
          if (done) {
            // จบแล้วไม่ต้องซ่อนลิ้นชักอีก ผู้ใช้กำลังจะเลือกทำอะไรต่อ
            _hideTimer?.cancel();
            _setOpen(true);
          }
        }
      });

      // บันทึกทุก 10 วินาที เผื่อผู้ใช้ปัดปิดแอปโดยไม่กดย้อนกลับ
      _saveTimer = Timer.periodic(const Duration(seconds: 10), (_) {
        if (_player.playing) _mark();
      });

      if (!mounted) return;
      setState(() => _doc = doc);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'เปิดบทนี้ไม่ได้\n$e');
    }
  }

  /// เลือกภาพพื้นหลังของบทนี้
  ///
  /// กติกาที่ตกลงกับฝั่งเซิร์ฟ — นับจากภาพที่โหลดสำเร็จจริงในเครื่อง
  /// ไม่ใช่ที่ประกาศไว้ใน /v1/list
  ///
  ///   n = 0            → ชุดกลางล้วน
  ///   0 < n < min_own  → ภาพประจำบท + ชุดกลาง ปนกัน
  ///   n >= min_own     → ภาพประจำบทล้วน
  ///
  /// ถ้ายึดตัวเลขที่ประกาศ แล้วโหลดจริงได้แค่สองรูป
  /// ผู้ใช้จะเห็นภาพเดิมวนซ้ำสองรูปตลอดทั้งบท
  /// ── ภาพพื้นหลังของบทนี้ ──
  ///
  /// ★ อ่านจาก items[].backdrops ของบทนี้เท่านั้น ★
  ///
  /// ห้ามแตะ backdrops ก้อนบนสุดเด็ดขาด — ก้อนนั้นเป็นรายการไฟล์ที่ต้องโหลด
  /// เก็บลงเครื่อง ไม่ใช่กองภาพไว้สุ่มแสดง
  ///
  /// ── เคยผิดมาแล้ว ──
  ///
  /// โค้ดเดิมรวมสองกองเข้าด้วยกันเมื่อบทมีภาพน้อยกว่าเกณฑ์
  /// บทเจริญพระพุทธมนต์ที่เจ้าของเลือกไว้ห้ารูปจึงขึ้นภาพเจ้าแม่กวนอิม
  /// ซึ่งอยู่ในคลังกลาง ไม่ได้อยู่ในห้ารูปนั้น
  ///
  /// ★ เซิร์ฟส่งครบทุกบทเสมอแล้ว ไม่มีกรณีคีย์ว่างให้ต้องเติมอีก ★
  /// บทที่เจ้าของยังไม่เลือกภาพจะได้ชุดกลางมาในคีย์ของตัวเองอยู่แล้ว
  ///
  /// ★ ลำดับต้องคงเดิม ★
  /// ภาพแรกคือภาพเปิดบทที่เจ้าของตั้งใจเลือก การสุ่มเริ่มหลังจากนั้น
  Future<List<_Backdrop>> _loadBackdrops() async {
    final store = widget.engine.store;
    final out = <_Backdrop>[];

    for (final b in widget.item.backdrops) {
      // ภาพที่ติดป้าย cue ทำมาเพื่อใส่ในวงกลมกลางแผ่นกิจกรรม
      // ขนาด 512×512 ถ้าเอามาเป็นวอลเปเปอร์เต็มจอจะยืดจนแตก
      if (b.tags.contains('cue')) continue;

      final f = store.backdropFile(b.fileName);
      if (await f.exists()) out.add(_Backdrop(f));
    }

    _hasOwnScene = out.isNotEmpty;
    return out;
  }


  void _onTick(Duration p) {
    final doc = _doc;
    if (doc == null || !mounted) return;
    // ★ ตำแหน่งนิ่งแล้วต้องหยุดวาด ★
    //
    // just_audio คง playing เป็นจริงไว้หลังเล่นจบจนกว่าจะสั่งหยุด
    // เงื่อนไขเดิมจึงไม่คืนค่า แล้ว setState ทุกเฟรมไม่มีวันหยุด
    // ผู้ใช้วางเครื่องทิ้งไว้ที่หน้าสวดจบ เครื่องอุ่นและแบตหมดเร็ว
    if (p == _pos) return;

    final li = doc.lineAt(p);

    // สลับพื้นหลังเมื่อครบรอบ
    if (_bdCount > 1 && p - _lastSwap > _ui.rotateEvery) {
      _lastSwap = p;
      _bdIndex = _nextIndex();
    }

    // เลื่อนลายช้ามาก ครบรอบทุกสองนาที
    _drift = (p.inMilliseconds % 120000) / 120000;

    setState(() {
      _pos = p;
      _line = li;
    });
  }

  /// สุ่มพื้นหลังถัดไป โดยไม่ซ้ำอันเดิมติดกัน
  int _nextIndex() {
    if (_bdCount <= 1) return 0;
    var next = _bdIndex;
    while (next == _bdIndex) {
      next = _rand.nextInt(_bdCount);
    }
    return next;
  }

  /// กดสลับเอง — นับรอบอัตโนมัติใหม่ด้วย
  /// ไม่งั้นกดแล้วอีกสองวินาทีมันสลับเองอีก ดูเหมือนปุ่มเสีย
  void _cycleBackdrop() {
    if (_bdCount <= 1) return;
    setState(() {
      _bdIndex = _nextIndex();
      _lastSwap = _pos;
    });
    _armHide();
    _flash('พื้นหลัง · $_bdLabel');
  }

  /// ข้อความบอกสถานะสั้น ๆ กลางจอ แล้วจางหายเอง
  ///
  /// ไม่ใช้ SnackBar เพราะมันวางตัวเองไว้ล่างจอทับกับลิ้นชักพอดี
  /// และสีข้อความมาจากธีมของ Material ซึ่งเป็นสีเข้มบนพื้นเข้ม
  /// จนกลายเป็นแถบเปล่า ๆ ที่อ่านอะไรไม่ได้
  void _flash(String text) {
    _flashTimer?.cancel();
    setState(() => _flashText = text);
    _flashTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _flashText = null);
    });
  }

  // ══════════════ ลิ้นชัก ══════════════

  void _setOpen(bool v) {
    if (_open == v && _drag == 0) return;
    setState(() {
      _open = v;
      _drag = 0;
    });
    if (v) _armHide();
  }

  void _armHide() {
    _hideTimer?.cancel();
    if (!_ui.autohide || !_player.playing) return;
    _hideTimer = Timer(_ui.autohideAfter, () {
      if (mounted && _player.playing) _setOpen(false);
    });
  }

  double get _offset {
    final base = _open ? 0.0 : _drawerHeight - _gripHeight;
    return (base + _drag).clamp(0.0, _drawerHeight - _gripHeight);
  }

  @override
  Widget build(BuildContext context) {
    final doc = _doc;

    return Scaffold(
      backgroundColor: T.voidBg,
      body: Stack(
        // ต้องกางเต็มจอเสมอ
        // ค่าเริ่มต้นคือ loose ซึ่งวัดขนาดจาก child ที่ไม่ใช่ Positioned
        // ถ้าไม่มีภาพพื้นหลัง child ตัวนั้นจะเป็น SizedBox.shrink()
        // แล้ว Stack จะยุบเหลือ 0x0 — จอดำสนิททั้งที่ทุกอย่างทำงานปกติ
        fit: StackFit.expand,
        children: [
          // ฉากกั้น — ใช้เฉพาะบทที่มีภาพของตัวเอง
          //
          // ฉากหลังของแอป (AmbientBackground) วาดอยู่ชั้นล่างสุดของทั้งแอป
          // ตอนภาพครอสเฟดกัน จอจะโปร่งชั่วขณะแล้วฉากนั้นทะลุขึ้นมา
          // บทที่ตั้งใจเลือกภาพมาเองไม่ควรมีอะไรมากวน จึงกั้นทึบไว้
          //
          // บทที่ใช้ภาพชุดกลางไม่กั้น เพราะฉากหลังเดิมช่วยให้ดูมีมิติ
          if (_hasOwnScene)
            const Positioned.fill(child: ColoredBox(color: T.voidBg)),

          _backdropLayer(),

          // แสงเรืองกลางจอแบบเดิม อยู่เหนือภาพเพื่อให้กลมกลืนกัน
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.25),
                  radius: 0.9,
                  colors: [Color(0x1ADCAE4E), Color(0x00000000)],
                ),
              ),
            ),
          ),

          if (_error != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Text(_error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: T.ember, fontSize: 13)),
              ),
            )
          else if (doc == null)
            const Center(
                child:
                    CircularProgressIndicator(color: T.goldDim, strokeWidth: 2))
          else ...[
            // แตะที่ใดก็เรียกลิ้นชักกลับ — ไม่ต้องเล็งแถบจับเล็ก ๆ
            Positioned.fill(
              child: _finished
                  ? _finishedView()
                  : GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: () => _setOpen(!_open),
                      child: _stage(doc),
                    ),
            ),
            _topBar(doc),
            _drawer(),
            _flashLayer(),
          ],
        ],
      ),
    );
  }

  /// วาดภาพจริงพร้อมเอฟเฟกต์เคลื่อนไหวช้า ๆ
  ///
  /// หลักที่ยึด — ห้ามเห็นขอบภาพเด็ดขาด
  ///
  /// วิธีเดิมคำนวณส่วนเกินจาก width/height ที่เซิร์ฟส่งมา แล้วเลื่อนเท่านั้น
  /// แต่ตัวเลขนั้นเป็นขนาดก่อนเซิร์ฟย่อภาพตอนอัปโหลด จึงไม่ตรงกับไฟล์จริง
  /// พอคำนวณจากเลขที่ผิด ก็เลื่อนเกินจนเห็นแถบดำ
  ///
  /// วิธีใหม่ไม่พึ่งตัวเลขจากเซิร์ฟเลย — **ขยายภาพเผื่อไว้ก่อนเสมอ**
  /// แล้วเลื่อนอยู่ในส่วนที่ขยายเผื่อนั้นเท่านั้น
  /// ไม่ว่าไฟล์จริงจะขนาดเท่าไร ก็ไม่มีทางเห็นขอบ
  ///
  /// ได้เอฟเฟกต์สองอย่างพร้อมกัน — ขยายเข้าออกช้า ๆ และเลื่อนไปมา
  /// ตามที่คุยกันไว้ว่าถ้าไม่มีที่ให้เลื่อนก็ให้ใช้การขยายแทน
  Widget _photo(_Backdrop b) {
    // ขยายเผื่อ — ต่ำสุด 8% สูงสุด 18%
    // ส่วนที่ขยายเกินคือพื้นที่ปลอดภัยสำหรับเลื่อน
    const zoomMin = 1.08;
    const zoomMax = 1.18;

    // แกว่งช้ามาก ครบรอบทุกสองนาทีตาม _drift
    // ใช้โคไซน์กับไซน์คนละเฟส เพื่อให้ขยายกับเลื่อนไม่สวิงพร้อมกัน
    // ถ้าพร้อมกันจะดูเหมือนภาพกระตุกเป็นจังหวะ
    final t = _drift * 2 * pi;
    final zoom = zoomMin + (zoomMax - zoomMin) * (0.5 - 0.5 * cos(t));

    return LayoutBuilder(
      builder: (context, box) {
        // ระยะที่เลื่อนได้โดยไม่หลุดขอบ = ครึ่งหนึ่งของส่วนที่ขยายเกิน
        // คิดจากขนาดจอ ไม่ใช่ขนาดภาพ จึงถูกต้องเสมอ
        final roomX = box.maxWidth * (zoom - 1) / 2;
        final roomY = box.maxHeight * (zoom - 1) / 2;

        // เผื่อขอบไว้อีก 15% ของระยะที่คำนวณได้
        final dx = sin(t) * roomX * 0.85;
        final dy = sin(t + pi / 2) * roomY * 0.85;

        return ClipRect(
          child: Transform.translate(
            offset: Offset(dx, dy),
            child: Transform.scale(
              scale: zoom,
              child: SizedBox.expand(
                child: Image.file(
                  b.file,
                  fit: BoxFit.cover,
                  opacity: AlwaysStoppedAnimation(_ui.backdropOpacity),
                  // กันภาพความละเอียดสูงกินหน่วยความจำเกินจำเป็น
                  cacheWidth: 1440,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// ข้อความแจ้งลอยอยู่เหนือทุกอย่าง แตะทะลุได้
  Widget _flashLayer() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: _open ? _drawerHeight + 26 : _gripHeight + 40,
      child: IgnorePointer(
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 260),
          opacity: _flashText == null ? 0 : 1,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xE6120D08),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: T.gold.withValues(alpha: 0.35)),
              ),
              child: Text(
                _flashText ?? '',
                style: const TextStyle(
                    fontSize: 12.5, color: T.goldLit, letterSpacing: 0.3),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _backdropLayer() {
    return Positioned.fill(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 1600),

        // ค่าเริ่มต้นของ AnimatedSwitcher วางลูกใน Stack แบบ loose
        // ภาพจึงกางตามขนาดไฟล์จริงแทนที่จะเต็มจอ กลายเป็นรูปลอยกลางจอ
        // ต้องบังคับให้กางเต็มเอง
        layoutBuilder: (current, previous) => Stack(
          fit: StackFit.expand,
          children: [...previous, if (current != null) current],
        ),

        child: SizedBox.expand(
          key: ValueKey('bd-$_bdIndex-$_usingArt'),
          child: _usingArt
              // ลายวาดเป็นเส้นบาง ๆ Opacity ตรงนี้ไม่หนัก
              ? Opacity(
                  opacity: _ui.backdropOpacity,
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: BackdropPainter(
                      art: BackdropArt
                          .values[_bdIndex % BackdropArt.values.length],
                      drift: _drift,
                    ),
                  ),
                )
              // ภาพถ่ายใช้ opacity ของ Image เอง
              // Opacity widget บนภาพเต็มจอต้องทำ saveLayer ทุกเฟรม
              // ซึ่งแพงมากเมื่อวาดใหม่ 60 ครั้งต่อวินาทีจากการเลื่อนภาพ
              : _photo(_backdrops[_bdIndex % _backdrops.length]),
        ),
      ),
    );
  }

  // ══════════════ หัวจอ ══════════════

  Widget _topBar(KaraokeDoc doc) {
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      top: _open ? 0 : -70,
      left: 0,
      right: 0,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 380),
        opacity: _open ? 1 : 0,
        child: Container(
          color: T.shrine.withValues(alpha: 0.82),
          padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
          child: SizedBox(
            height: 56,
            child: Row(children: [
              IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back, color: T.goldDim, size: 20),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(widget.item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            const TextStyle(fontFamily: T.serif, fontSize: 15)),
                    Text(
                      _line >= 0
                          ? 'วรรค ${_line + 1} จาก ${doc.lines.length}'
                          : (widget.item.subtitle ?? ''),
                      style: const TextStyle(fontSize: 10, color: T.ash),
                    ),
                  ],
                ),
              ),
              SaveButton(
                  prefs: widget.prefs, itemId: widget.item.id, size: 18),
              if (doc.hasTranslation)
                IconButton(
                  tooltip: _showTranslation ? 'ซ่อนคำแปล' : 'แสดงคำแปล',
                  onPressed: () =>
                      setState(() => _showTranslation = !_showTranslation),
                  icon: Icon(Icons.translate,
                      size: 18, color: _showTranslation ? T.gold : T.ash),
                ),
              const SizedBox(width: 4),
            ]),
          ),
        ),
      ),
    );
  }

  // ══════════════ เนื้อบทสวด ══════════════

  Widget _stage(KaraokeDoc doc) {
    if (doc.isEmpty) {
      return const Center(
        child: Text('บทนี้ยังไม่มีคาราโอเกะ',
            style: TextStyle(color: T.ash, fontSize: 13)),
      );
    }

    final i = _line;
    final cur = i >= 0 ? doc.lines[i] : doc.lines.first;
    final next = i >= 0 && i < doc.lines.length - 1 ? doc.lines[i + 1] : null;

    // วรรคที่สวดผ่านไปแล้วไม่แสดง — ไม่มีใครย้อนอ่านของที่สวดจบไปแล้ว
    // เหลือไว้แค่รกจอ และเบียดที่ของวรรคปัจจุบันซึ่งเป็นพระเอก

    final hasTranslation = _showTranslation && cur.translation != null;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.only(
        top: _open ? 74 : 30,
        bottom: _open ? _drawerHeight + 8 : _gripHeight + 26,
        left: 22,
        right: 22,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // ── วรรคที่กำลังสวด ──
          _currentLine(cur, i >= 0),

          // คำแปลอยู่ชิดกับบทที่มันแปล ระยะแคบ
          // สายตาจะจับเป็นก้อนเดียวกันโดยอัตโนมัติ
          if (hasTranslation) ...[
            const SizedBox(height: 12),
            Text(
              cur.translation!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, height: 1.55, color: T.ash),
            ),
          ],

          // ── คั่นก่อนวรรคถัดไป ──
          //
          // ต้องห่างชัด ไม่งั้นคำแปลกับวรรคถัดไปจะกลืนเป็นก้อนเดียวกัน
          // เพราะขนาดตัวอักษรใกล้กันมาก แยกไม่ออกว่าอันไหนคำแปลอันไหนบทสวด
          //
          // ยิ่งมีคำแปลยิ่งต้องห่าง เพราะมีสามชั้นให้สับสน
          if (next != null) ...[
            SizedBox(height: hasTranslation ? 40 : 30),
            Container(
              width: 36,
              height: 1,
              color: T.ash.withValues(alpha: 0.22),
            ),
            const SizedBox(height: 22),

            // วรรคถัดไปจางที่สุดในจอ
            //
            // หน้าที่ของมันคือบอกว่าท่อนหน้ายาวแค่ไหน ไม่ใช่ให้อ่านล่วงหน้า
            // คนกำลังสวดตามเสียงอยู่ ไม่มีใครแบ่งสายตาไปอ่านของที่ยังไม่ถึง
            // ถ้าทำให้เด่น จะกลายเป็นตัวแย่งความสนใจจากวรรคที่กำลังสวด
            Text(
              next.text,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: T.serif,
                fontSize: 14,
                height: 1.5,
                color: T.ash.withValues(alpha: 0.42),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// หน้าที่ขึ้นแทนเนื้อบทเมื่อสวดจบ
  ///
  /// ปล่อยให้จอค้างอยู่ที่วรรคสุดท้ายจะดูเหมือนแอปแฮงก์
  /// และผู้ใช้ต้องเดาเองว่าจบแล้วหรือยัง ต้องกดอะไรต่อ
  Widget _finishedView() {
    return Padding(
      padding: EdgeInsets.only(
        top: 74,
        bottom: _drawerHeight + 8,
        left: 30,
        right: 30,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'สาธุ',
            style: TextStyle(
              fontFamily: T.serif,
              fontSize: 34,
              color: T.goldLit,
              letterSpacing: 3,
              shadows: [Shadow(color: Color(0x66DCAE4E), blurRadius: 20)],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'สวด${widget.item.title}จบแล้ว',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: T.ash, height: 1.6),
          ),

          const SizedBox(height: 40),

          // ปุ่มหลัก — กลับไปเลือกบทถัดไป
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            child: Gilt(
              radius: 24,
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 13),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.list_alt, size: 17, color: Color(0xFF241A08)),
                  SizedBox(width: 8),
                  Text(
                    'เลือกบทสวดอื่น',
                    style: TextStyle(
                      fontSize: 14,
                      color: Color(0xFF241A08),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // ปุ่มรอง — คนสวดมักสวดซ้ำหลายจบ ไม่ควรต้องย้อนออกไปเข้าใหม่
          TextButton.icon(
            onPressed: () {
              _player.seek(Duration.zero);
              _player.play();
              setState(() => _finished = false);
              _armHide();
            },
            icon: const Icon(Icons.refresh, size: 17, color: T.goldDim),
            label: const Text(
              'สวดอีกจบ',
              style: TextStyle(fontSize: 13.5, color: T.goldDim),
            ),
          ),
        ],
      ),
    );
  }

  /// วรรคปัจจุบัน — ไล่สีทีละพยางค์
  ///
  /// พยางค์ติดกันไม่เว้นช่อง แต่แยกเป็นคนละ widget
  /// เพื่อไล่สีและให้ตัดบรรทัดที่ขอบพยางค์เท่านั้น
  Widget _currentLine(KLine line, bool active) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 0,
      runSpacing: 6,
      children: [
        for (final t in line.tokens) _token(t, active),
      ],
    );
  }

  Widget _token(KToken token, bool active) {
    const size = 27.0;

    // ตัวคั่นกลุ่มคำ — กินที่จริง แต่ไม่ไล่สี
    if (token.isSpacer) return const SizedBox(width: size * 0.32);

    const base = TextStyle(
      fontFamily: T.serif,
      fontSize: size,
      height: 1.6,
      color: T.ivory,
    );

    if (!active) return Text(token.text, style: base);

    final p = token.progressAt(_pos);
    if (p <= 0) return Text(token.text, style: base);

    // ── สวดผ่านไปแล้ว ──
    //
    // ★ ใช้สีน้ำเงิน ไม่ใช่ทอง ★
    //
    // พื้นหลังเป็นภาพวัดโทนทองแทบทั้งหมด ตัวอักษรทองจึงกลืนไปกับพื้น
    // ผู้ใช้มองไม่ออกว่าสวดถึงไหนแล้ว ซึ่งเป็นสิ่งเดียวที่คาราโอเกะมีไว้ทำ
    if (p >= 1) {
      return Text(
        token.text,
        style: base.copyWith(
          color: T.chantSung,
          // ระดับแสงเรืองที่เจ้าของโปรเจกต์เลือกจากการลองจริง
          shadows: const [Shadow(color: T.chantGlow, blurRadius: 26)],
        ),
      );
    }

    // สีไหลจากซ้ายไปขวาตามสัดส่วนเวลาภายในพยางค์
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (r) => LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: const [T.chantSung, T.chantSung, T.ivory, T.ivory],
        stops: [0, (p - 0.06).clamp(0.0, 1.0), (p + 0.06).clamp(0.0, 1.0), 1],
      ).createShader(r),
      child: Text(
        token.text,
        style: base.copyWith(
          // เบากว่าตัวที่สวดจบแล้วเล็กน้อย เพราะยังไล่สีอยู่กลางพยางค์
          shadows: const [Shadow(color: T.chantGlowSoft, blurRadius: 22)],
        ),
      ),
    );
  }

  // ══════════════ ลิ้นชักควบคุม ══════════════

  Widget _drawer() {
    final total = _player.duration ??
        Duration(milliseconds: widget.item.audio?.durationMs ?? 0);
    final maxMs = total.inMilliseconds == 0 ? 1 : total.inMilliseconds;
    final progress = (_pos.inMilliseconds / maxMs).clamp(0.0, 1.0);

    return AnimatedPositioned(
      duration: _drag == 0 ? const Duration(milliseconds: 420) : Duration.zero,
      curve: Curves.easeOutCubic,
      left: 0,
      right: 0,
      bottom: -_offset,
      child: GestureDetector(
        onVerticalDragUpdate: (d) => setState(() => _drag += d.delta.dy),
        onVerticalDragEnd: (d) {
          final v = d.velocity.pixelsPerSecond.dy;
          if (v < -200) {
            _setOpen(true);
          } else if (v > 200) {
            _setOpen(false);
          } else {
            _setOpen(_offset < (_drawerHeight - _gripHeight) / 2);
          }
        },
        onTap: () => _setOpen(!_open),
        child: Container(
          decoration: BoxDecoration(
            color: T.shrine.withValues(alpha: 0.94),
            border: const Border(top: BorderSide(color: T.hair)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // แถบจับ — ต้องเหลือไว้เสมอ ไม่งั้นเรียกกลับไม่ถูก
              SizedBox(
                height: _gripHeight,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: T.gold.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 7),
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 300),
                      opacity: _open ? 0 : 1,
                      child: SizedBox(
                        width: 220,
                        height: 2,
                        child: LinearProgressIndicator(
                          value: progress,
                          backgroundColor: T.goldDeep.withValues(alpha: 0.3),
                          valueColor:
                              const AlwaysStoppedAnimation<Color>(T.gold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _controls(total, maxMs),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controls(Duration total, int maxMs) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 2,
              activeTrackColor: T.gold,
              inactiveTrackColor: T.goldDeep.withValues(alpha: 0.4),
              thumbColor: T.goldLit,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: Slider(
              value: _pos.inMilliseconds.clamp(0, maxMs).toDouble(),
              max: maxMs.toDouble(),
              onChanged: (v) {
                _player.seek(Duration(milliseconds: v.round()));
                _armHide();
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_fmt(_pos),
                  style: const TextStyle(fontSize: 10.5, color: T.ash)),
              Text(_fmt(total),
                  style: const TextStyle(fontSize: 10.5, color: T.ash)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // เปลี่ยนพื้นหลังเอง — จางลงเมื่อมีอันเดียวจนสลับไม่ได้
              Opacity(
                opacity: _bdCount > 1 ? 1 : 0.3,
                child: IconButton(
                  tooltip: 'เปลี่ยนภาพพื้นหลัง',
                  onPressed: _bdCount > 1 ? _cycleBackdrop : null,
                  icon: const Icon(Icons.filter_hdr,
                      color: T.goldDim, size: 21),
                ),
              ),
              const SizedBox(width: 6),
              _iconBtn(Icons.replay_10, () => _nudge(-10)),
              const SizedBox(width: 14),
              _playButton(),
              const SizedBox(width: 14),
              _iconBtn(Icons.forward_10, () => _nudge(10)),
              const SizedBox(width: 6),
              // ที่ว่างสมดุลกับปุ่มพื้นหลังฝั่งซ้าย
              const SizedBox(width: 48),
            ],
          ),
        ],
      ),
    );
  }

  Widget _playButton() {
    return StreamBuilder<PlayerState>(
      stream: _player.playerStateStream,
      builder: (context, snap) {
        final state = snap.data;
        final playing = state?.playing ?? false;
        final done = state?.processingState == ProcessingState.completed;

        return GestureDetector(
          onTap: () {
            if (done) {
              _player.seek(Duration.zero);
              _player.play();
              setState(() => _finished = false);
            } else if (playing) {
              _player.pause();
              _hideTimer?.cancel();
            } else {
              _player.play();
            }
            _armHide();
          },
          child: Gilt(
            radius: 40,
            padding: const EdgeInsets.all(14),
            child: Icon(
              done
                  ? Icons.replay
                  : playing
                      ? Icons.pause
                      : Icons.play_arrow,
              color: T.voidBg,
              size: 28,
            ),
          ),
        );
      },
    );
  }

  Widget _iconBtn(IconData icon, VoidCallback onTap) {
    return IconButton(
      onPressed: () {
        onTap();
        _armHide();
      },
      icon: Icon(icon, color: T.goldDim, size: 24),
    );
  }

  void _nudge(int seconds) {
    var target = _pos + Duration(seconds: seconds);
    if (target < Duration.zero) target = Duration.zero;
    final total = _player.duration;
    if (total != null && target > total) target = total;
    _player.seek(target);
  }

  /// แยกชั่วโมงออกมาเมื่อเกินหนึ่งชั่วโมง
  ///
  /// บทสวดมนต์ยาวไม่กี่นาที แต่เขียนกันไว้เผื่อบทยาวผิดปกติ
  /// จะได้ไม่เห็นเลขอย่าง 358:52 ที่อ่านไม่ออกว่านานแค่ไหน
  String _fmt(Duration d) {
    final t = d.inSeconds;
    final h = t ~/ 3600;
    final m = (t % 3600) ~/ 60;
    final sec = (t % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$sec' : '$m:$sec';
  }
}

/// ภาพพื้นหลังหนึ่งรูปในเครื่อง
///
/// ไม่เก็บ width/height อีกแล้ว เพราะเอฟเฟกต์เคลื่อนไหวคิดจากขนาดจอ
/// ไม่ใช่ขนาดภาพ ตัวเลขจากเซิร์ฟเป็นขนาดก่อนย่อ จึงเชื่อไม่ได้
/// และการอ่านขนาดจริงต้องถอดรหัสภาพก่อน ซึ่งทำให้กระตุกตอนสลับ
class _Backdrop {
  final File file;

  const _Backdrop(this.file);
}
