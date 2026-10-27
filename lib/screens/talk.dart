// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/talk.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  หน้าฟังธรรมเทศนา
//
//  ═══ สิ่งที่หน้านี้เป็นและไม่เป็น ═══
//
//  เสียงยาว 30 นาทีถึง 12 ชั่วโมง เล่นทั้งไฟล์ ไม่ตัดเป็นบท
//  สตรีมอย่างเดียว ไม่โหลดเก็บ เพราะกัณฑ์เดียว 88 MB
//
//    ภาพเต็มจอ เปลี่ยนตามเวลาที่คนทำเนื้อหากำหนด
//    เส้นเสียงกลางจอ (ระยะถัดไป — อ่านจากไฟล์ viz)
//    ไม่มีข้อความใด ๆ เป็นค่าตั้งต้น
//
//  กัณฑ์ส่วนใหญ่ไม่มี blocks ไม่มี chapters และนั่นคือกรณีปกติ
//  ห้ามสมมติว่าต้องมี ไม่งั้นจะพังกับข้อมูลจริงเกือบทั้งหมด
//
//  ★ ห้ามสับสนกับหน้าสวดมนต์ ★
//  หน้านี้ไม่มีคาราโอเกะ ไม่ไล่สีทีละพยางค์ ไม่มีคำแปลรายวรรค
//  บทสวดมนต์กับคาราโอเกะเป็นของคู่กันที่หน้าอื่น
// ═══════════════════════════════════════════════════════════════

import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../back_bar.dart';
import '../config.dart';
import '../models.dart';
import '../prefs.dart';
import '../save_button.dart';
import '../sync.dart';
import '../theme.dart';
import '../viz_reader.dart';

class TalkScreen extends StatefulWidget {
  final SyncEngine engine;
  final CatalogItem item;

  /// ใช้กับปุ่มบันทึก — เนื้อหาทุกชนิดบันทึกได้เหมือนกันหมด
  final Prefs prefs;

  const TalkScreen({
    super.key,
    required this.engine,
    required this.item,
    required this.prefs,
  });

  @override
  State<TalkScreen> createState() => _TalkScreenState();
}

class _TalkScreenState extends State<TalkScreen>
    with SingleTickerProviderStateMixin {
  /// ตัวเล่นเสียง
  ///
  /// ★ ต้องระบุ AudioAttributes ให้ชัด ★
  ///
  /// ค่าตั้งต้นของระบบไม่รับประกันว่าจะเป็นช่องสื่อ ถ้าไปออกทางช่องแจ้งเตือน
  /// เสียงจะเบากว่ามาก และผู้ใช้เร่งตัวเลื่อนเสียงสื่อจนสุดก็ไม่ดังขึ้น
  /// เพราะ Android คุมแต่ละช่องด้วยตัวเลื่อนคนละตัว
  ///
  /// contentType เป็น speech เพราะเป็นเสียงพูด ไม่ใช่ดนตรี
  /// ระบบจะได้ปรับการประมวลผลให้เหมาะ และผู้ช่วยเสียงจะได้ไม่ทับซ้อน
  final _player = AudioPlayer(
    audioLoadConfiguration: const AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        // กัณฑ์ยาวหลายชั่วโมง เผื่อบัฟเฟอร์ไว้มากหน่อยกันเสียงสะดุด
        minBufferDuration: Duration(seconds: 30),
        maxBufferDuration: Duration(minutes: 2),
      ),
    ),
  );
  Ticker? _ticker;

  Duration _pos = Duration.zero;
  Duration _total = Duration.zero;

  bool _loading = true;
  String? _error;

  /// ภาพที่เตรียมไว้แล้ว เรียงตามเวลา
  final List<_Shot> _shots = [];

  /// ภาพที่กำลังแสดง −1 = ยังไม่มี
  int _shot = -1;

  /// ตัวอ่านเส้นเสียง — ไม่มีไฟล์ viz ก็เป็น null แล้วเส้นจะนิ่ง
  VizReader? _viz;

  /// ค่าที่กำลังแสดงกับค่าเป้าหมาย ใช้ไล่เข้าหากันให้เส้นไหลลื่น
  ///
  /// เซิร์ฟส่งมา 12 เฟรมต่อวินาที ถ้าวาดตามตรงจะกระตุก
  /// เส้นที่ไหลช้าเหมาะกับเนื้อหาสมาธิมากกว่าเส้นที่กระตุกตามทุกพยางค์
  List<double> _level = const [];
  List<double> _levelTo = const [];

  /// ค่าสูงสุดที่เพิ่งเจอ ใช้ปรับกำลังขยาย
  /// ขึ้นทันทีเมื่อเจอค่าดังกว่า ลงช้า ๆ เมื่อเสียงเบาลง
  double _peak = 0.3;

  /// เปิดแผงตัวเลขไว้ตรวจ — แตะค้างที่ชื่อกัณฑ์เพื่อสลับ
  bool _showStats = false;

  /// ค่าเฉลี่ยของทุกย่านในเฟรมล่าสุด ใช้เทียบกับความดังที่เซิร์ฟวัดมา
  double _vizAvg = 0;

  /// ค่าสูงสุดที่เคยเจอตั้งแต่เปิดกัณฑ์
  double _vizMax = 0;

  /// จุดค้างของแต่ละย่าน — ค้างบนสุดที่เคยถึงแล้วตกช้า ๆ
  List<double> _hold = const [];

  /// นับเฟรมที่จุดค้างยังไม่ตก
  List<int> _holdAge = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      // ── ตั้งทางเดินเสียงก่อนทุกอย่าง ──
      await _player.setAndroidAudioAttributes(
        const AndroidAudioAttributes(
          contentType: AndroidAudioContentType.speech,
          usage: AndroidAudioUsage.media,
        ),
      );

      // ยืนยันว่าไม่มีเกนค้างจากที่ไหน
      await _player.setVolume(1.0);

      await _prepareShots();

      // เส้นเสียง — มีก็ดี ไม่มีก็ฟังได้ตามปกติ
      final v = widget.item.viz;
      if (v != null) {
        _viz = VizReader(v);
        // อ่านหัวไฟล์ก่อน ทุกการคำนวณตำแหน่งพึ่งค่าจากตรงนั้น
        unawaited(_viz!.readHeader().then((ok) {
          if (ok) return _viz!.seekTo(Duration.zero);
          if (_viz!.needsFreshList && mounted) {
            // ไฟล์ไม่มีแล้ว = ลิสต์ในมือเก่า ดึงใหม่แทนที่จะลองซ้ำ
            widget.engine.sync();
          }
          return Future<void>.value();
        }));
      }

      // ── เสียง ──
      //
      // สตรีมจาก url ตรง ๆ ไม่โหลดเก็บ
      // ใช้ stream_url ก่อนเสมอ วันหลังเซิร์ฟอาจแยกไฟล์คนละตัว
      final url = widget.item.playUrl;
      if (url == null || url.isEmpty) {
        setState(() {
          _error = 'กัณฑ์นี้ยังไม่มีไฟล์เสียง';
          _loading = false;
        });
        return;
      }

      // ── ตั้งไฟล์พร้อมข้อมูลสำหรับแถบควบคุม ──
      //
      // MediaItem คือสิ่งที่ทำให้เสียงเล่นต่อเมื่อออกจากแอป
      // และเป็นข้อมูลที่ไปโผล่บนหน้าจอล็อกกับแถบแจ้งเตือน
      //
      // ไม่ใส่ = เล่นได้แต่หยุดทันทีที่สลับแอป และไม่มีแถบควบคุม
      // หน้าสวดมนต์จึงไม่ใส่ เพราะบทสวดสั้นและตั้งใจให้ฟังตอนเปิดแอปอยู่
      await _player.setAudioSource(
        AudioSource.uri(
          Uri.parse(url),
          tag: MediaItem(
            // ต้องไม่ซ้ำกับกัณฑ์อื่น ระบบใช้แยกว่ากำลังเล่นอันไหน
            id: widget.item.id,
            title: widget.item.title,
            artist: widget.item.subtitle ?? 'ธรรมเทศนา',
            duration: widget.item.audio?.durationMs != null
                ? Duration(milliseconds: widget.item.audio!.durationMs)
                : null,
            // รูปปกบนหน้าจอล็อก ไม่มีก็ยังเล่นได้ตามปกติ
            artUri: _artworkUri(),
          ),
        ),
      );

      if (!mounted) return;
      setState(() {
        _total = _player.duration ??
            Duration(milliseconds: widget.item.audio?.durationMs ?? 0);
        _loading = false;
      });

      _ticker = createTicker((_) => _tick())..start();

      // ── เล่นทันทีที่พร้อม ──
      //
      // ผู้ใช้กดเข้ามาเพราะอยากฟัง การให้กดปุ่มอีกครั้งเป็นขั้นตอนที่ไม่ได้อะไร
      // และคนที่วางมือถือแล้วเตรียมนั่งฟังจะต้องหยิบขึ้นมากดใหม่
      //
      // ★ ต้องเช็ค mounted อีกครั้งก่อนเล่น ★
      //
      // ระหว่างรอ setUrl ผู้ใช้อาจกดย้อนกลับไปแล้ว
      // ถ้าเล่นเลยจะได้ยินเสียงจากหน้าที่ปิดไปแล้ว โดยไม่มีทางหยุด
      // เพราะหน้าที่ควบคุมมันหายไปแล้ว
      if (!mounted) return;
      await _player.play();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'เปิดกัณฑ์นี้ไม่ได้\n$e';
        _loading = false;
      });
    }
  }

  /// รูปปกสำหรับแถบควบคุมบนหน้าจอล็อก
  ///
  /// ใช้ไฟล์ในเครื่องถ้ามี เพราะระบบอ่านได้ทันทีไม่ต้องรอเน็ต
  /// ไม่มีก็ใช้ที่อยู่บนเซิร์ฟ ระบบจะโหลดเอง
  Uri? _artworkUri() {
    final a = widget.item.artwork;
    if (a == null) return null;

    try {
      final name = a.url.split('/').last;
      final f = widget.engine.store.backdropFile(name);
      if (f.existsSync()) return Uri.file(f.path);
      return Uri.parse(a.url);
    } catch (_) {
      return null;
    }
  }

  /// เตรียมรายการภาพ
  ///
  /// รหัสภาพชี้ไป backdrops ระดับบนสุดของลิสต์ ไม่ใช่ item.backdrops
  /// อันหลังคือภาพพื้นหลังประจำบท ซึ่งเป็นคนละเรื่องกัน
  Future<void> _prepareShots() async {
    final catalog = widget.engine.catalog;
    if (catalog == null) return;

    for (final img in widget.item.images) {
      final b = catalog.backdropById(img.id);
      if (b == null) continue;

      final f = widget.engine.store.backdropFile(b.fileName);
      _shots.add(_Shot(
        at: img.at,
        file: f,
        url: b.url,
        width: b.width,
        height: b.height,
      ));
    }

    // ไม่มีภาพเลย = ยังโหลดไม่เสร็จหรือคนทำเนื้อหายังไม่ใส่
    // สั่งโหลดเงียบ ๆ ไว้ ครั้งหน้าที่เปิดจะมี
    if (_shots.isEmpty) {
      unawaited(widget.engine.syncBackdrops());
    }
  }

  void _tick() {
    if (!mounted) return;
    final p = _player.position;

    // ── เส้นเสียง ──
    //
    // อ่านทุกเฟรมที่วาด ไม่ใช่ทุก 120 มิลลิวินาทีเหมือนตัวเลขเวลา
    // ไม่งั้นเส้นจะกระตุกเป็นขั้น ๆ
    // ── ย่านความถี่ ณ ขณะนี้ ──
    //
    // ★ เส้นอยู่กับที่ ไม่เลื่อน ขึ้นลงตามเสียงอย่างเดียว ★
    //
    // แกนนอนคือความถี่ ซ้ายต่ำขวาสูง เส้นที่ n คือย่านที่ n เสมอ
    // เซิร์ฟให้ 48 ย่านแล้ว จึงได้ 48 เส้นที่ต่างกันจริงโดยไม่ต้องยืด
    final n = _viz?.at(p);
    if (n != null) {
      // พิมพ์ครั้งแรกที่ได้ข้อมูลจริง เพื่อยืนยันว่าเส้นมาจากไฟล์ ไม่ใช่ค่าที่แต่ง
      if (_levelTo.isEmpty) {
        debugPrint('เส้นเสียง: ได้ ${n.length} ย่านจากไฟล์ viz '
            '(${widget.item.viz?.frames} เฟรม)');
      }
      // ── ขยายให้เต็มจอ ──
      //
      // ค่าในไฟล์ระหว่างพูดปกติอยู่แค่ราว 15–25% ของค่าสูงสุด
      // เพราะเซิร์ฟปรับระดับให้จุดที่ดังที่สุดของทั้งกัณฑ์อยู่ราว 235
      // ถ้าวาดตามค่าดิบ เส้นจะเตี้ยติดพื้นเกือบตลอด 6 ชั่วโมง
      //
      // จึงจำค่าสูงสุดที่เพิ่งเจอไว้ แล้วขยายทั้งชุดตามนั้น
      // สัดส่วนระหว่างเส้นยังคงเดิมทุกประการ ไม่ได้แต่งค่าใด ๆ
      // เป็นการปรับกำลังขยายแบบเดียวกับที่เครื่องเสียงจริงทำ
      var peak = 0.0;
      var sum = 0.0;
      for (final v in n) {
        if (v > peak) peak = v;
        sum += v;
      }
      _vizAvg = sum / n.length;
      if (peak > _vizMax) _vizMax = peak;
      _peak = peak > _peak ? peak : _peak + (peak - _peak) * 0.02;

      final gain = _peak < 0.08 ? 1.0 : (0.92 / _peak);
      _levelTo = [for (final v in n) (v * gain).clamp(0.0, 1.0)];
    } else if (_levelTo.isNotEmpty && !_player.playing) {
      _levelTo = List.filled(_levelTo.length, 0.03);
    }

    if (_levelTo.isNotEmpty) {
      if (_level.length != _levelTo.length) {
        _level = List.of(_levelTo);
        _hold = List.of(_levelTo);
        _holdAge = List.filled(_levelTo.length, 0);
      } else {
        for (var i = 0; i < _level.length; i++) {
          // ขึ้นเร็ว ลงช้ากว่าเล็กน้อย เลียนแบบมิเตอร์ที่มีน้ำหนักทางกล
          // แต่ไม่ช้าจนดูเหมือนพุ่งขึ้นอย่างเดียว
          final up = _levelTo[i] > _level[i];
          _level[i] += (_levelTo[i] - _level[i]) * (up ? 0.62 : 0.30);

          // จุดค้าง — ขึ้นทันที ค้างไว้ราวหนึ่งวินาที แล้วตกช้า ๆ
          if (_level[i] >= _hold[i]) {
            _hold[i] = _level[i];
            _holdAge[i] = 0;
          } else {
            _holdAge[i]++;
            if (_holdAge[i] > 16) {
              _hold[i] = (_hold[i] - 0.016).clamp(_level[i], 1.0);
            }
          }
        }
      }
      setState(() {});
    }

    if ((p - _pos).abs() < const Duration(milliseconds: 120)) return;

    // ภาพหนึ่งค้างจนถึงภาพถัดไป ภาพสุดท้ายค้างจนจบ
    var next = -1;
    for (var i = 0; i < _shots.length; i++) {
      if (p >= _shots[i].at) next = i;
    }

    setState(() {
      _pos = p;
      if (next != _shot) _shot = next;
    });
  }

  void _nudge(int seconds) {
    final t = _pos + Duration(seconds: seconds);
    final target =
        t < Duration.zero ? Duration.zero : (t > _total ? _total : t);
    _player.seek(target);
    // กระโดดไกลแล้วบัฟเฟอร์เส้นเสียงเดิมใช้ไม่ได้ ต้องขอช่วงใหม่
    unawaited(_viz?.seekTo(target) ?? Future.value());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF070503),
      body: Stack(
        fit: StackFit.expand,
        children: [
          _background(),

          // ไล่สีทับให้ตัวหนังสือหัวจอกับแถบล่างอ่านออก
          // ตรงกลางปล่อยให้เห็นภาพมากที่สุด
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xD1060402),
                  Color(0x59060402),
                  Color(0x4D060402),
                  Color(0xEB060402),
                ],
                stops: [0, 0.26, 0.58, 1],
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                _header(),
                if (_showStats) _statsPanel(),

                // ที่ว่างทั้งหมดอยู่ข้างบน เส้นเสียงจึงลงมาชิดแถบเวลา
                // ภาพพื้นหลังได้พื้นที่โล่งด้านบนให้เห็นชัด
                const Spacer(),

                if (_error != null) _errorView() else _stage(),
                const SizedBox(height: 10),
                _controls(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ══════════════ ภาพพื้นหลัง ══════════════

  Widget _background() {
    if (_shot < 0 || _shot >= _shots.length) {
      return const ColoredBox(color: Color(0xFF0F0B07));
    }

    final s = _shots[_shot];

    // จางไขว้กัน ไม่กระพริบ
    // คนกำลังนั่งฟังนิ่ง ๆ ในที่มืด ภาพที่เปลี่ยนวูบจะดึงสายตากลับมาที่จอ
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 1500),
      layoutBuilder: (current, previous) => Stack(
        fit: StackFit.expand,
        children: [...previous, if (current != null) current],
      ),
      child: SizedBox.expand(
        key: ValueKey(_shot),
        child: _shotView(s),
      ),
    );
  }

  /// ── วิธีแสดงภาพ ขึ้นกับสัดส่วนของภาพเอง ──
  ///
  /// **แนวตั้ง** เต็มจอแล้วเลื่อนช้า ๆ
  ///
  /// ภาพสูงกว่าจอเสมอเมื่อทำให้เต็มความกว้าง ส่วนเกินจึงมีอยู่แล้ว
  /// เอามาใช้ให้เป็นประโยชน์แทนที่จะตัดทิ้งเฉย ๆ
  ///
  /// **แนวนอนกับจัตุรัส** ย่อให้เห็นทั้งรูป
  ///
  /// ภาพพวกนี้ถ้าทำให้เต็มจอมือถือที่สูงกว่ากว้างมาก จะโดนตัดซ้ายขวาหายไปเกินครึ่ง
  /// ผู้ใช้จะเห็นแค่ตรงกลางของภาพที่คนทำเนื้อหาเลือกมา
  ///
  /// ไม่รู้ขนาดก็เต็มจอไว้ก่อน เพราะจอว่างแย่กว่าภาพที่ถูกตัด
  Widget _shotView(_Shot s) {
    final image = s.file.existsSync()
        ? Image.file(s.file,
            fit: s.isPortrait ? BoxFit.cover : BoxFit.contain,
            cacheWidth: 1440)
        // ยังโหลดไม่เสร็จก็ดึงสดไปก่อน ดีกว่าปล่อยจอว่าง
        : Image.network(
            s.url,
            fit: s.isPortrait ? BoxFit.cover : BoxFit.contain,
            errorBuilder: (_, __, ___) =>
                const ColoredBox(color: Color(0xFF0F0B07)),
          );

    if (!s.isPortrait) {
      // ── ภาพแนวนอนย่อแล้วเหลือขอบว่างบนล่าง ──
      //
      // ปล่อยดำสนิทจะดูเหมือนภาพโหลดไม่เต็ม
      // ใส่ภาพเดิมแบบเต็มจอเบลอ ๆ ไว้ข้างหลัง ขอบจึงกลืนไปกับภาพ
      //
      // เป็นวิธีเดียวกับที่แอปดูวิดีโอใช้กับคลิปแนวตั้ง
      return Stack(
        fit: StackFit.expand,
        children: [
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
            child: Opacity(
              opacity: 0.55,
              child: s.file.existsSync()
                  ? Image.file(s.file, fit: BoxFit.cover, cacheWidth: 480)
                  : Image.network(s.url,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            ),
          ),
          image,
        ],
      );
    }

    return _KenBurns(seed: _shot, child: image);
  }

  // ══════════════ หัวจอ ══════════════

  Widget _header() {
    return BackBar(
      title: widget.item.title,
      subtitle: widget.item.subtitle,
      action: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SaveButton(prefs: widget.prefs, itemId: widget.item.id),
          if (kDebugMode) _statsToggle(),
        ],
      ),
    );
  }

  Widget _statsToggle() => IconButton(
              tooltip: 'ข้อมูลจากเซิร์ฟ',
              onPressed: () => setState(() => _showStats = !_showStats),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              icon: Icon(
                _showStats ? Icons.info : Icons.info_outline,
                size: 19,
                color: _showStats
                    ? const Color(0xFFE8C173)
                    : const Color(0x8CC8A87A),
              ),
            );

  /// แผงตัวเลขสำหรับตรวจว่าเสียงเบาที่ไหน
  ///
  /// ★ เอาไว้ยืนยันว่าไฟล์ดังจริงตามที่เซิร์ฟวัดมา ★
  ///
  /// ถ้าไฟล์บอกว่าดังแต่เสียงจากลำโพงเบา ปัญหาอยู่ที่ทางเดินเสียงหรือเครื่อง
  /// ถ้าเส้นเสียงก็เตี้ยด้วย แปลว่าไฟล์เบาจริงและต้องกลับไปที่ฝั่งเซิร์ฟ
  /// แผงข้อมูลจากเซิร์ฟ — เปิดจากปุ่มรูปตัว i ที่หัวจอ
  ///
  /// ★ ทุกบรรทัดคือค่าจริง ไม่มีค่าที่คำนวณให้ดูดี ★
  ///
  /// มีไว้เทียบว่าสิ่งที่เซิร์ฟบอกกับสิ่งที่แอปได้รับตรงกันไหม
  /// เคยเสียเวลาไล่หาเรื่องเสียงเบาอยู่หลายชั่วโมงเพราะไม่มีตัวเลขให้ดู
  Widget _statsPanel() {
    final item = widget.item;
    final a = item.audio;
    final v = item.viz;

    String lufsText() {
      final x = a?.loudnessLufs;
      if (x == null) return 'เซิร์ฟยังไม่ได้วัด';
      final judge = x > -12
          ? 'ดังมาก'
          : x > -17
              ? 'ดังปกติ'
              : x > -24
                  ? 'พอฟังได้'
                  : 'เบาเกินไป';
      return '${x.toStringAsFixed(1)} LUFS · $judge';
    }

    String mb(int b) => '${(b / 1048576).toStringAsFixed(1)} MB';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      padding: const EdgeInsets.fromLTRB(13, 10, 13, 11),
      decoration: BoxDecoration(
        color: const Color(0xE60A0704),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0x40C8A87A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _StatHead('จากเซิร์ฟ'),
          _StatRow('ความดังไฟล์', lufsText(),
              warn: (a?.loudnessLufs ?? 0) < -24),
          _StatRow('ไฟล์เสียง',
              a == null ? 'ไม่มี' : '${mb(a.bytes)} · ${_fmt(_total)}'),
          _StatRow('วิธีเล่น', item.streamOnly ? 'สตรีม ไม่เก็บลงเครื่อง' : 'โหลดเก็บ'),
          _StatRow('เส้นเสียง',
              v == null ? 'ไม่มีไฟล์ viz' : '${mb(v.bytes)} · ลิสต์บอก ${v.bands} ย่าน'),
          _StatRow('ภาพประกอบ', '${item.images.length} ภาพ · เตรียมแล้ว ${_shots.length}'),
          _StatRow('รูปปก', item.artwork == null ? 'ไม่มี' : 'มี'),

          const SizedBox(height: 8),
          const _StatHead('ที่แอปอ่านได้จริง'),
          _StatRow('ย่านจากหัวไฟล์', '${_level.length} ย่าน',
              warn: v != null && _level.isNotEmpty && _level.length != v.bands),
          _StatRow('ระดับตอนนี้',
              '${(_vizAvg * 100).toStringAsFixed(0)}% · สูงสุดที่เจอ ${(_vizMax * 100).toStringAsFixed(0)}%'),
          _StatRow('เกนในแอป', _player.volume.toStringAsFixed(2),
              warn: _player.volume < 0.99),
          const _StatRow('ช่องเสียง', 'media · speech'),
          _StatRow('เล่นเบื้องหลัง', item.kind == 'talk' ? 'เปิด' : 'ปิด'),
          _StatRow('รุ่นโค้ด', Config.buildTag),

          const SizedBox(height: 8),
          const Text(
            'ความดังไฟล์บอกว่าดัง แต่ลำโพงเบา = ปัญหาที่เครื่อง\n'
            'ระดับตอนนี้เตี้ยตลอด = ไฟล์เบาจริง กลับไปหาฝั่งเซิร์ฟ\n'
            'ย่านไม่ตรงกับลิสต์ = ลิสต์ในมือเก่า ให้ซิงก์ใหม่',
            style: TextStyle(fontSize: 9, height: 1.55, color: Color(0x80C8A87A)),
          ),
        ],
      ),
    );
  }

  // ══════════════ กลางจอ ══════════════

  Widget _stage() {
    if (_loading) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: Color(0xFFC8A87A)),
          ),
          SizedBox(height: 14),
          Text('กำลังเชื่อมต่อ',
              style: TextStyle(fontSize: 11.5, color: Color(0x99C8A87A))),
        ],
      );
    }

    return SizedBox(
      height: 210,
      child: CustomPaint(
        size: const Size(double.infinity, 210),
        painter: _VizPainter(levels: _level, peaks: _hold),
      ),
    );
  }

  Widget _errorView() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 34),
      child: Text(
        _error!,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12.5, color: T.ember, height: 1.6),
      ),
    );
  }

  // ══════════════ แถบควบคุม ══════════════

  Widget _controls() {
    final ms = _total.inMilliseconds;
    final p = ms == 0 ? 0.0 : (_pos.inMilliseconds / ms).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 26),
      child: Column(
        children: [
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 2,
              activeTrackColor: T.gold,
              inactiveTrackColor: const Color(0x38C8A87A),
              thumbColor: const Color(0xFFF2E2C2),
              overlayColor: const Color(0x1FDCAE4E),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.5),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
            ),
            child: Slider(
              value: p.toDouble(),
              onChanged: ms == 0
                  ? null
                  : (v) => _player.seek(
                      Duration(milliseconds: (v * ms).round())),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_fmt(_pos),
                    style: const TextStyle(
                        fontSize: 10, color: Color(0xA6C8A87A))),
                Text(_fmt(_total),
                    style: const TextStyle(
                        fontSize: 10, color: Color(0xA6C8A87A))),
              ],
            ),
          ),

          const SizedBox(height: 14),

          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // ข้าม 30 วินาที ไม่ใช่ 10 แบบหน้าสวดมนต์
              // กัณฑ์ยาว 6 ชั่วโมง ข้าม 10 วินาทีแทบไม่มีความหมาย
              _skip(Icons.replay_30, -30),
              const SizedBox(width: 26),
              _playButton(),
              const SizedBox(width: 26),
              _skip(Icons.forward_30, 30),
            ],
          ),
        ],
      ),
    );
  }

  Widget _skip(IconData icon, int seconds) {
    return IconButton(
      onPressed: _loading ? null : () => _nudge(seconds),
      icon: Icon(icon, size: 26, color: const Color(0xFFC8A87A)),
    );
  }

  Widget _playButton() {
    return StreamBuilder<PlayerState>(
      stream: _player.playerStateStream,
      builder: (context, snap) {
        final st = snap.data;
        final playing = st?.playing ?? false;
        final buffering = st?.processingState == ProcessingState.buffering ||
            st?.processingState == ProcessingState.loading;

        return GestureDetector(
          onTap: _loading
              ? null
              : () => playing ? _player.pause() : _player.play(),
          child: Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: Alignment(-0.24, -0.36),
                colors: [Color(0xFFF3DCA4), Color(0xFFC08F35)],
              ),
              boxShadow: [
                BoxShadow(
                    color: Color(0x8C000000),
                    blurRadius: 18,
                    offset: Offset(0, 4)),
              ],
            ),
            child: buffering
                ? const Padding(
                    padding: EdgeInsets.all(18),
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Color(0xFF241A08)),
                  )
                : Icon(
                    playing ? Icons.pause : Icons.play_arrow,
                    size: 28,
                    color: const Color(0xFF241A08),
                  ),
          ),
        );
      },
    );
  }

  /// เวลาแบบมีชั่วโมง — กัณฑ์ยาวหลายชั่วโมงเสมอ
  String _fmt(Duration d) {
    final t = d.inSeconds;
    final h = t ~/ 3600;
    final m = (t % 3600) ~/ 60;
    final s = (t % 60).toString().padLeft(2, '0');
    return '$h:${m.toString().padLeft(2, '0')}:$s';
  }
}

/// ภาพหนึ่งใบพร้อมเวลาที่จะโผล่
class _Shot {
  final Duration at;
  final File file;

  /// ที่อยู่บนเซิร์ฟ ใช้ตอนไฟล์ยังโหลดไม่เสร็จ
  final String url;

  /// ขนาดจริงของภาพ — เซิร์ฟส่งมาให้ ไม่ต้องถอดรหัสภาพก่อน
  final int width;
  final int height;

  const _Shot({
    required this.at,
    required this.file,
    required this.url,
    this.width = 0,
    this.height = 0,
  });

  /// ภาพแนวตั้ง — สูงกว่ากว้างพอสมควร
  ///
  /// ★ เกณฑ์นี้ตัดสินว่าจะเต็มจอหรือย่อให้เห็นทั้งรูป ★
  ///
  /// ใช้ 1.15 ไม่ใช่ 1.0 เพราะภาพที่สูงกว่ากว้างนิดเดียวเกือบเป็นจัตุรัส
  /// ถ้าเอาไปเต็มจอจะโดนตัดข้างบนล่างเยอะจนเห็นไม่ครบ
  bool get isPortrait => width > 0 && height > width * 1.15;
}

/// วาดเส้นเสียงกลางจอ
///
/// แท่งแนวตั้งสะท้อนบนล่างจากเส้นกลาง ปลายทั้งสองข้างจางลง
/// เพื่อไม่ให้ดูเป็นกราฟวิเคราะห์เสียง แต่ให้ดูเป็นคลื่นที่ไหวอยู่เฉย ๆ
/// วาดเส้นเสียง
///
/// ═══ กฎที่ห้ามละเมิด ═══
///
/// **หนึ่งค่าในไฟล์ = หนึ่งเส้นบนจอ**
///
/// ห้ามยืดจำนวนเส้นให้มากกว่าที่ไฟล์มี ห้ามคูณด้วยรูปทรงอะไรทั้งนั้น
/// ห้ามใส่ค่าสุ่มเพื่อให้ดูมีชีวิต
///
/// ถ้าเส้นดูห่างเกินไป ทางแก้คือขอให้เซิร์ฟเพิ่มจำนวนย่าน
/// ไม่ใช่ปั้นเส้นเพิ่มฝั่งแอป
///
/// สิ่งเดียวที่แต่งได้คือความเร็วในการไล่ค่า ซึ่งทำในหน้าจอไม่ใช่ที่นี่
/// เพราะมิเตอร์จริงมีน้ำหนักทางกล ขึ้นเร็วลงช้า
/// วาดเส้นเสียงแบบวินแอมป์
///
/// ═══ กฎที่ห้ามละเมิด ═══
///
/// **หนึ่งค่าในไฟล์ = หนึ่งแท่งบนจอ**
///
/// ห้ามยืดจำนวนแท่งให้มากกว่าที่ไฟล์มี ห้ามคูณด้วยรูปทรงใด ๆ
/// ห้ามใส่ค่าสุ่ม ห้ามเอาหลายเฟรมมาต่อกันเพื่อให้ดูถี่ขึ้น
///
/// เคยทำมาแล้วทั้งสี่อย่าง และถูกจับได้ทุกครั้ง
/// ถ้าแท่งดูห่างไป ทางแก้คือขอเซิร์ฟเพิ่มย่าน ไม่ใช่ปั้นเพิ่มฝั่งแอป
///
/// ═══ สามอย่างที่ทำให้เป็นวินแอมป์ ═══
///
/// **สีไล่ตามตำแหน่งความสูง ไม่ใช่ตามระดับเสียง**
/// ชั้นล่างเป็นทองเสมอ ชั้นบนเป็นแดงเสมอ ไม่ว่าเสียงจะดังแค่ไหน
///
/// **จุดค้างเป็นบล็อกเดียว** สูงหนึ่งชั้นพอดี สีขาวนวล ไม่ใช่สีเดียวกับแท่ง
/// ค้างอยู่บนสุดที่เคยถึงแล้วค่อย ๆ ตกลง
///
/// **เป็นบล็อกแยกชั้น** มีช่องว่างคั่น ไม่ใช่แท่งทึบต่อเนื่อง
/// ไม่มีขอบมน ไม่มีเรืองแสง เพราะยุคนั้นวาดทีละพิกเซล
class _VizPainter extends CustomPainter {
  /// ค่าจากไฟล์ viz ของเฟรมนี้ ค่าละหนึ่งย่าน 0–1
  final List<double> levels;

  /// ค่าสูงสุดที่แต่ละย่านเคยถึง ใช้วาดจุดค้าง
  final List<double> peaks;

  const _VizPainter({required this.levels, required this.peaks});

  /// จำนวนชั้นที่แบ่งในแนวตั้ง
  static const _rows = 28;

  /// ความหนาของแท่งเทียบกับช่องที่มี
  static const _barWidth = 0.95;

  /// ช่องว่างระหว่างชั้น
  static const _gap = 2.0;

  /// สีตามตำแหน่งความสูง — คงที่ ไม่ขึ้นกับระดับเสียง
  Color _tone(double ratio) {
    if (ratio > 0.86) return const Color(0xFFD6512C);
    if (ratio > 0.68) return const Color(0xFFE08A38);
    if (ratio > 0.42) return const Color(0xFFE8B455);
    return const Color(0xFFF3DCA4);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // ยังไม่มีข้อมูล — เส้นนิ่งไว้ ไม่ปล่อยจอโล่ง
    if (levels.isEmpty) {
      canvas.drawLine(
        Offset(size.width * 0.18, size.height / 2),
        Offset(size.width * 0.82, size.height / 2),
        Paint()
          ..strokeWidth = 2
          ..color = const Color(0x29F3DCA4),
      );
      return;
    }

    final n = levels.length;
    final colWidth = size.width / n;
    final barWidth = (colWidth * _barWidth).clamp(1.0, colWidth);
    final cell = (size.height - _gap * (_rows - 1)) / _rows;

    // ช่องที่ยังไม่ติดต้องจางมาก
    //
    // วินแอมป์วางบนพื้นดำสนิท ตารางจาง ๆ จึงไม่รบกวนอะไร
    // แต่หน้านี้วางบนภาพพระพุทธรูป ถ้าตารางเข้มไปจะเห็นเป็นกริดคลุมทั้งภาพ
    // ซึ่งขัดกับเจตนาที่อยากให้ภาพเด่น
    final dim = Paint()..color = const Color(0x08D6B474);
    final peakPaint = Paint()..color = const Color(0xFFFFF6DE);

    for (var c = 0; c < n; c++) {
      final x = c * colWidth + (colWidth - barWidth) / 2;
      final lit = (levels[c] * _rows).round();

      for (var r = 0; r < _rows; r++) {
        final ratio = r / (_rows - 1);
        final y = size.height - (r + 1) * cell - r * _gap;

        canvas.drawRect(
          Rect.fromLTWH(x, y, barWidth, cell),
          r < lit ? (Paint()..color = _tone(ratio)) : dim,
        );
      }

      // จุดค้าง — บล็อกเดียวสูงหนึ่งชั้น
      if (c < peaks.length) {
        final pr = ((peaks[c] * _rows).round() - 1).clamp(-1, _rows - 1);
        if (pr >= 0) {
          final py = size.height - (pr + 1) * cell - pr * _gap;
          canvas.drawRect(
            Rect.fromLTWH(x, py, barWidth, cell),
            peakPaint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_VizPainter old) => true;
}

/// หัวข้อกลุ่มในแผง
class _StatHead extends StatelessWidget {
  final String text;
  const _StatHead(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(
          text,
          style: const TextStyle(
              fontSize: 9, letterSpacing: 1.6, color: Color(0x73C8A87A)),
        ),
      );
}

/// หนึ่งบรรทัดในแผง
class _StatRow extends StatelessWidget {
  final String label;
  final String value;

  /// ค่าที่ผิดปกติ แสดงเป็นสีส้มให้สังเกตได้
  final bool warn;

  const _StatRow(this.label, this.value, {this.warn = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 86,
            child: Text(label,
                style:
                    const TextStyle(fontSize: 10, color: Color(0x99C8A87A))),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 11,
                color: warn ? const Color(0xFFD9743C) : const Color(0xFFF2E2C2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// เลื่อนและซูมภาพช้า ๆ
///
/// ═══ ใช้กับภาพแนวตั้งเท่านั้น ═══
///
/// ภาพแนวตั้งที่ทำให้เต็มความกว้างจอจะสูงเกินจอเสมอ ส่วนเกินนั้นมีอยู่แล้ว
/// การเลื่อนไปมาจึงไม่ได้เพิ่มการตัดภาพ แค่เปลี่ยนว่าตัดตรงไหน
///
/// ★ ต้องช้ามาก ★
///
/// หนึ่งรอบ ๔๐ วินาที ผู้ใช้ที่มองอยู่จะแทบไม่รู้สึกว่าขยับ
/// แต่คนที่เหลือบมาอีกทีจะเห็นว่าภาพไม่เหมือนเดิม
///
/// เร็วกว่านี้จะดึงสายตาออกจากการฟัง ซึ่งเป็นสิ่งเดียวที่หน้านี้มีไว้ทำ
///
/// ★ ทิศทางสุ่มจากลำดับภาพ ไม่ใช่สุ่มจริง ★
///
/// ภาพเดิมได้ทิศเดิมทุกครั้งที่เปิดกัณฑ์ ไม่กระโดดเปลี่ยนกลางทาง
/// และภาพที่อยู่ติดกันได้ทิศต่างกัน จะได้ไม่รู้สึกว่าเลื่อนไปทางเดียวตลอด
class _KenBurns extends StatefulWidget {
  final Widget child;

  /// ลำดับภาพ ใช้เลือกทิศทาง
  final int seed;

  const _KenBurns({required this.child, required this.seed});

  @override
  State<_KenBurns> createState() => _KenBurnsState();
}

class _KenBurnsState extends State<_KenBurns>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl;

  @override
  void initState() {
    super.initState();
    _ctl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 40),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // สี่แบบวนไปตามลำดับภาพ — ขึ้น ลง ซ้าย ขวา
    final mode = widget.seed % 4;

    return AnimatedBuilder(
      animation: _ctl,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_ctl.value);

        // ซูมเล็กน้อยเสมอ เพื่อให้มีที่ว่างให้เลื่อนโดยไม่เห็นขอบ
        final scale = 1.06 + t * 0.06;

        // ระยะเลื่อนคิดเป็นสัดส่วนของจอ ไม่ใช่พิกเซลตายตัว
        // จอใหญ่จอเล็กจะได้รู้สึกเหมือนกัน
        final shift = (t - 0.5) * 0.06;

        final offset = switch (mode) {
          0 => Alignment(0, -shift * 2),
          1 => Alignment(0, shift * 2),
          2 => Alignment(-shift * 2, 0),
          _ => Alignment(shift * 2, 0),
        };

        return Transform.scale(
          scale: scale,
          alignment: offset,
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
