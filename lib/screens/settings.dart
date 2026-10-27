// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/settings.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
// ═══════════════════════════════════════════════════════════════

import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../background.dart';
import '../config.dart';
import '../models.dart';
import '../notify.dart';
import '../prefs.dart';
import '../sync.dart';
import '../theme.dart';
import 'pages.dart';

class SettingsScreen extends StatelessWidget {
  final Prefs prefs;
  final SyncEngine engine;
  final Notifier notifier;
  final VoidCallback onOpenDownloads;

  const SettingsScreen({
    super.key,
    required this.prefs,
    required this.engine,
    required this.notifier,
    required this.onOpenDownloads,
  });

  /// เปิดสวิตช์แจ้งเตือน — ขอสิทธิ์ก่อนถ้ายังไม่เคยเปิดเลย
  ///
  /// ★ ปฏิเสธสิทธิ์แล้วสวิตช์ต้องไม่ติด ★
  ///
  /// การแสดงว่าเปิดอยู่ทั้งที่ระบบไม่ยอมส่ง ทำให้ผู้ใช้รอเตือนที่ไม่มีวันมา
  /// แล้วคิดว่าแอปพัง
  Future<void> _toggleNotify(
    BuildContext context, {
    bool? uposatha,
    bool? buddhist,
    bool? state,
    bool? chinese,
    bool? christian,
  }) async {
    final turningOn = (uposatha ?? false) ||
        (buddhist ?? false) ||
        (state ?? false) ||
        (chinese ?? false) ||
        (christian ?? false);

    if (turningOn && !prefs.anyNotifyOn) {
      final ok = await notifier.requestPermission();
      if (!ok) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('ต้องอนุญาตแจ้งเตือนในหน้าตั้งค่าของเครื่องก่อน',
                  style: TextStyle(fontSize: 12.5, color: T.ivory)),
              backgroundColor: T.shrine,
            ),
          );
        }
        return;
      }
    }

    prefs.setNotify(
      uposatha: uposatha,
      buddhist: buddhist,
      state: state,
      chinese: chinese,
      christian: christian,
    );
  }

  /// เลือกเวลาเตือน
  Future<void> _pickTime(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: prefs.notifyMinute ~/ 60,
        minute: prefs.notifyMinute % 60,
      ),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.dark(
            primary: T.gold,
            surface: T.panel,
            onPrimary: Color(0xFF241A08),
          ),
        ),
        child: child!,
      ),
    );

    if (picked != null) {
      prefs.setNotify(minute: picked.hour * 60 + picked.minute);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([prefs, engine]),
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
          children: [
            const SectionLabel('การแสดงผล'),
            _nav(
              'ฉากหลังและเอฟเฟกต์',
              prefs.fxOff
                  ? '${sceneNames[prefs.scene]} · ปิดเอฟเฟกต์'
                  : '${sceneNames[prefs.scene]} · ${fxNames[prefs.fx]}',
              () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => BackgroundSettingsScreen(prefs: prefs),
              )),
            ),

            // ── แจ้งเตือน ──
            //
            // แยกสามสวิตช์เพราะคนละความสนใจ
            // บางคนอยากรู้แค่วันพระ ไม่อยากถูกเตือนเรื่องวันหยุดราชการ
            const SectionLabel('แจ้งเตือน'),
            _toggle(
              'วันพระ',
              prefs.notifyUposatha,
              () => _toggleNotify(context, uposatha: !prefs.notifyUposatha),
            ),
            _toggle(
              'วันสำคัญทางพุทธ',
              prefs.notifyBuddhist,
              () => _toggleNotify(context, buddhist: !prefs.notifyBuddhist),
            ),
            _toggle(
              'วันหยุดราชการ',
              prefs.notifyState,
              () => _toggleNotify(context, state: !prefs.notifyState),
            ),
            _toggle(
              'วันไหว้จีน',
              prefs.notifyChinese,
              () => _toggleNotify(context, chinese: !prefs.notifyChinese),
            ),
            _toggle(
              'วันคริสต์มาส',
              prefs.notifyChristian,
              () => _toggleNotify(context, christian: !prefs.notifyChristian),
            ),
            if (prefs.anyNotifyOn)
              _nav(
                'เวลาเตือน',
                _timeText(prefs.notifyMinute),
                () => _pickTime(context),
              ),
            const _Hint('เตือนจากปฏิทินที่เก็บไว้ในเครื่อง ไม่ต้องใช้เน็ต\n'
                'เทศกาลที่ยาวหลายวัน เช่นกินเจ จะเตือนเฉพาะวันแรก'),

            const SectionLabel('เนื้อหา'),
            _toggle('โหลดเฉพาะตอนต่อ WiFi', prefs.wifiOnly, prefs.toggleWifi),
            const _Hint('ไม่แอบใช้เน็ตมือถือของผู้ใช้'),
            _nav('กำลังโหลด', '${engine.pending.length} รายการ',
                onOpenDownloads),
            _info('พื้นที่ที่ใช้', fmtSize(engine.usedBytes)),

            const SectionLabel('เกี่ยวกับ'),
            _info('เวอร์ชันแอป', Config.appVersion),
            _info('เวอร์ชันข้อมูล',
                '${engine.catalog?.catalogRevision ?? engine.store.lastRevision}'),
            _info('เซิร์ฟเวอร์', Uri.parse(Config.baseUrl).host),

            // ── รหัสเครื่อง ──
            //
            // ★ ต้องให้ผู้ใช้ดูและคัดลอกได้ ★
            //
            // รหัสนี้เป็นสิ่งเดียวที่ผูกผู้ใช้กับบันทึกการใช้งานฝั่งเซิร์ฟ
            // ถ้าเขาดูของตัวเองไม่ได้ ก็บอกไม่ได้ว่าให้ลบแถวไหน
            // สิทธิ์ขอลบข้อมูลตามกฎหมายจะกลายเป็นสิทธิ์บนกระดาษ
            _DeviceCode(engine: engine),
            const _Hint('ใช้แจ้งเมื่อขอให้ลบข้อมูลของคุณ\n'
                'รหัสนี้สุ่มขึ้นในเครื่อง ไม่ผูกกับชื่อหรือเบอร์ของคุณ'),

            // ── แผงตรวจสิ่งที่ได้รับจากเซิร์ฟ ──
            //
            // ★ มีเฉพาะตอนพัฒนา ★
            //
            // เคยเสียเวลาเดาว่าทำไมหมวดไม่โผล่ ทั้งที่คำตอบอยู่ในข้อมูล
            // ที่แอปได้รับมาแล้ว แค่ไม่มีทางดู
            if (kDebugMode) ...[
              const SectionLabel('ตรวจข้อมูลจากเซิร์ฟ'),
              _info('รุ่นลิสต์', '${engine.catalog?.listVersion ?? 0}'),
              _info('หมวดหลักที่ได้รับ',
                  _sectionsText(engine.catalog?.sections)),
              _info('สวิตช์ฟีเจอร์', _featuresText()),
              _info('สนทนาธรรม',
                  engine.featureOn('ai') ? 'เปิด' : 'ปิดหรือไม่มีคีย์'),

              // ── ต้องได้แปดคีย์ ──
              //
              // เซิร์ฟเคยมีบั๊กที่ส่งมาแค่สองคีย์
              // อาการคือข้อความทักทายไม่ขึ้น ปุ่มเริ่มใหม่เงียบ ตอนถูกดักก็เงียบ
              // โดยที่โค้ดฝั่งแอปถูกหมด — แยกจากบั๊กของแอปไม่ออกเลย
              _info('ข้อความ AI', _aiConfigText()),
              _info('ปฏิทิน',
                  '${engine.calendar?.days.length ?? 0} วัน · รุ่น '
                  '${engine.calendar?.revision ?? 0}'),
              _info('รุ่นโค้ด', Config.buildTag),
            ],
          ],
        );
      },
    );
  }

  /// คีย์ข้อความของหมวด AI ที่ได้รับมา
  ///
  /// ต้องได้แปดคีย์ — น้อยกว่านั้นคือปัญหาฝั่งเซิร์ฟ ไม่ใช่ฝั่งแอป
  ///
  /// ขาด examples = ชิปคำถามไม่โผล่ ซึ่งดูเหมือนแอปพังทั้งที่โค้ดถูก
  String _aiConfigText() {
    final f = engine.features.toJson()['ai'];
    if (f is! Map) return 'ไม่มีหมวด ai';

    final cfg = f['config'];
    if (cfg is! Map || cfg.isEmpty) return 'ไม่มี config';

    final keys = cfg.keys.map((k) => '$k').toList()..sort();
    // แปดคีย์ตั้งแต่เซิร์ฟ v1.73.0 — examples เป็นตัวที่แปด
    return '${keys.length}/8 · ${keys.join(" ")}';
  }

  /// รายชื่อหมวดหลักที่เซิร์ฟส่งมา
  ///
  /// บอกด้วยว่าอันไหนมีรูปแล้ว จะได้รู้ว่าที่ไม่เห็นรูปเป็นเพราะยังไม่ได้ตั้ง
  /// หรือเพราะโหลดไม่สำเร็จ
  String _sectionsText(List<Section>? sections) {
    if (sections == null || sections.isEmpty) {
      return 'ไม่มี — ใช้รายชื่อในแอปแทน';
    }
    return sections
        .map((s) => '${s.key}${s.image == null ? '' : '·รูป'}')
        .join('  ');
  }

  /// สวิตช์ที่เซิร์ฟส่งมาทั้งหมด
  String _featuresText() {
    final f = engine.features;
    if (f.isEmpty) return 'ไม่มีเลย';
    return f.toJson().keys.join('  ');
  }

  /// เวลาแบบ ๐๗:๐๐
  String _timeText(int minuteOfDay) {
    final h = (minuteOfDay ~/ 60).toString().padLeft(2, '0');
    final m = (minuteOfDay % 60).toString().padLeft(2, '0');
    return '$h:$m น.';
  }

  Widget _row(Widget child) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0x12DCAE4E))),
        ),
        child: child,
      );

  Widget _nav(String label, String value, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: _row(Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 14.5))),
          Text(value, style: const TextStyle(fontSize: 11.5, color: T.ash)),
          const SizedBox(width: 5),
          const Text('›', style: TextStyle(color: T.ash)),
        ])),
      );

  /// แถวบอกค่า — ป้ายซ้าย ค่าขวา
  ///
  /// ★ ค่าฝั่งขวาต้องมีที่ของตัวเอง ★
  ///
  /// เดิมป้ายซ้ายกิน Expanded ไปทั้งแถว แล้วค่าฝั่งขวาไม่ถูกจำกัดความกว้าง
  /// ค่ายาว ๆ ในแผงตรวจจึงดันจนล้นขอบจอ ป้ายซ้ายถูกบีบเหลือตัวอักษรเดียว
  /// เรียงลงมาแนวตั้ง พร้อมแถบเหลืองดำ RIGHT OVERFLOWED
  ///
  /// แบ่ง 4 ต่อ 6 แทน — ป้ายที่ยาวสุดในหน้านี้ยังพอดีในสี่ส่วน
  /// และค่ายาวจะตัดขึ้นบรรทัดใหม่ในหกส่วนของตัวเองแทนที่จะล้น
  Widget _info(String label, String value) => _row(Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(label, style: const TextStyle(fontSize: 14.5)),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 11.5, color: T.ash),
            ),
          ),
        ],
      ));

  Widget _toggle(String label, bool on, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: _row(Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 14.5))),
          GoldSwitch(on: on),
        ])),
      );
}

class _Hint extends StatelessWidget {
  final String text;
  const _Hint(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 5, bottom: 2),
        child: Text(text,
            style: const TextStyle(fontSize: 10.5, color: T.ash, height: 1.7)),
      );
}

/// ── รหัสเครื่องพร้อมปุ่มคัดลอก ──
///
/// รหัสสุ่ม 32 ตัวที่แอปสร้างเอง ส่งไปกับ header X-Device-Id ตอนถามสนทนาธรรม
/// ไม่ผูกกับชื่อ เบอร์ อีเมล และไม่ใช่รหัสเครื่องของ Android
///
/// ★ แสดงเป็นกลุ่มละ 8 ตัว แต่คัดลอกรหัสดิบ ★
///
/// ช่องว่างมีไว้ให้คนอ่านทวนทีละกลุ่ม ถ้าติดไปกับคลิปบอร์ดด้วย
/// เซิร์ฟจะหาแถวไม่เจอ แล้วผู้ใช้จะไม่รู้เลยว่าทำไมขอลบไม่สำเร็จ
class _DeviceCode extends StatefulWidget {
  final SyncEngine engine;

  const _DeviceCode({required this.engine});

  @override
  State<_DeviceCode> createState() => _DeviceCodeState();
}

class _DeviceCodeState extends State<_DeviceCode> {
  String? _id;
  bool _copied = false;
  Timer? _revert;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _revert?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    // อ่านไฟล์ ถ้ายังไม่มีจะถูกสุ่มและเขียนให้เองในนี้
    final id = await widget.engine.store.deviceId();
    if (mounted) setState(() => _id = id);
  }

  /// ตัดเป็นกลุ่มละ 8 คั่นด้วยช่องว่างคู่
  ///
  /// ไม่ยึดว่ารหัสต้องยาว 32 เสมอ เพราะไฟล์เก่ายอมรับตั้งแต่ 8 ถึง 64 ตัว
  String _grouped(String id) {
    final parts = <String>[];
    for (var i = 0; i < id.length; i += 8) {
      final end = i + 8 < id.length ? i + 8 : id.length;
      parts.add(id.substring(i, end));
    }
    return parts.join('  ');
  }

  Future<void> _copy() async {
    final id = _id;
    if (id == null) return;

    await Clipboard.setData(ClipboardData(text: id));
    if (!mounted) return;

    // ปุ่มเปลี่ยนสถานะไว้ 3 วินาที เผื่อคนที่ไม่ทันเห็นแถบข้อความ
    setState(() => _copied = true);
    _revert?.cancel();
    _revert = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _copied = false);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('คัดลอกรหัสเครื่องแล้ว')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final id = _id;
    final ready = id != null;

    return Container(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0x12DCAE4E))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('รหัสเครื่อง', style: TextStyle(fontSize: 14.5)),
          const SizedBox(height: 10),

          // กล่องรหัส — ตัวใหญ่กว่าค่าอื่นในหน้านี้เพราะต้องอ่านทวนทีละตัว
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: const Color(0xB81C1710),
              border: Border.all(color: T.hair),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              ready ? _grouped(id) : 'กำลังอ่าน…',
              style: TextStyle(
                fontFamily: 'monospace',
                fontFamilyFallback: const ['Menlo', 'Courier New'],
                fontSize: 15,
                height: 1.85,
                letterSpacing: 1.2,
                color: ready ? T.ivory : T.ash,
              ),
            ),
          ),
          const SizedBox(height: 10),

          // ปุ่มสูง 46 — ผู้ใช้แอปนี้อายุเยอะ ปุ่มเล็กกว่านี้กดพลาด
          InkWell(
            onTap: ready ? _copy : null,
            borderRadius: BorderRadius.circular(6),
            child: Container(
              height: 46,
              decoration: BoxDecoration(
                color: _copied
                    ? const Color(0x1A6D9C7E)
                    : const Color(0x0FDCAE4E),
                border: Border.all(
                    color: _copied ? const Color(0x8C6D9C7E) : T.hairLit),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _copied ? Icons.check_rounded : Icons.content_copy_outlined,
                    size: 17,
                    color: _copied ? T.jade : T.gold,
                  ),
                  const SizedBox(width: 9),
                  Text(
                    _copied ? 'คัดลอกแล้ว' : 'คัดลอกรหัส',
                    style: TextStyle(
                      fontSize: 14.5,
                      color: _copied ? T.jade : T.gold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// สวิตช์ทอง
class GoldSwitch extends StatelessWidget {
  final bool on;
  const GoldSwitch({super.key, required this.on});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: 34,
      height: 19,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: T.hairLit),
        color: on ? T.gold.withValues(alpha: 0.2) : Colors.transparent,
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 180),
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 13,
          height: 13,
          margin: const EdgeInsets.symmetric(horizontal: 2.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: on ? T.giltGradient : null,
            color: on ? null : T.ash,
          ),
        ),
      ),
    );
  }
}

// ══════════════ ฉากหลังและเอฟเฟกต์ ══════════════

class BackgroundSettingsScreen extends StatelessWidget {
  final Prefs prefs;
  const BackgroundSettingsScreen({super.key, required this.prefs});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: T.voidBg,
      appBar: AppBar(
        backgroundColor: T.panel,
        elevation: 0,
        // ชื่อกดกลับได้ด้วย ไม่ใช่แค่ลูกศร
        title: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).maybePop(),
          child: const Text('ฉากหลังและเอฟเฟกต์',
              style: TextStyle(fontFamily: T.serif, fontSize: 17)),
        ),
        iconTheme: const IconThemeData(color: T.ash),
      ),
      body: ListenableBuilder(
        listenable: prefs,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 30),
            children: [
              // ตัวอย่างสด — เห็นผลทันทีโดยไม่ต้องออกไปดูแล้วกลับมา
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 176,
                  child: AmbientBackground(
                    prefs: prefs,
                    child: Center(child: Sigil(size: 44, glow: 24)),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  prefs.fxOff
                      ? '${sceneNames[prefs.scene]} · ไม่มีเอฟเฟกต์'
                      : '${sceneNames[prefs.scene]} · ${fxNames[prefs.fx]} · '
                          '${_levelName(prefs.level)}',
                  style: const TextStyle(fontSize: 10.5, color: T.ash),
                ),
              ),

              const SectionLabel('ภาพฉากหลัง'),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.4,
                children: SceneKind.values.map((s) {
                  final on = prefs.scene == s;
                  return GestureDetector(
                    onTap: () => prefs.setScene(s),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                            color: on ? T.gold : T.hair, width: on ? 1.5 : 1),
                        boxShadow: on
                            ? [
                                BoxShadow(
                                    color: T.gold.withValues(alpha: 0.25),
                                    blurRadius: 14)
                              ]
                            : null,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(fit: StackFit.expand, children: [
                        _SceneThumb(scene: s),
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            color: Colors.black.withValues(alpha: 0.55),
                            child: Text(sceneNames[s]!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 10.5)),
                          ),
                        ),
                        if (on)
                          const Positioned(
                            top: 4,
                            right: 5,
                            child: Text('✓',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: T.goldLit,
                                    fontWeight: FontWeight.bold)),
                          ),
                      ]),
                    ),
                  );
                }).toList(),
              ),

              const SectionLabel('เอฟเฟกต์'),
              Opacity(
                opacity: prefs.fxOff ? 0.35 : 1,
                child: GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 7,
                  crossAxisSpacing: 7,
                  childAspectRatio: 4.3,
                  children: FxKind.values
                      .where((f) => f != FxKind.none)
                      .map((f) => _fxChip(f))
                      .toList(),
                ),
              ),

              const SectionLabel('ความแรง'),
              Opacity(
                opacity: prefs.fxOff ? 0.35 : 1,
                child: Row(
                  children: [
                    _segment('เบา', 0.45),
                    _segment('กลาง', 1.0),
                    _segment('แรง', 1.9),
                  ],
                ),
              ),

              const SectionLabel('ทั่วไป'),
              _toggleRow('ปิดเอฟเฟกต์ทั้งหมด', prefs.fxOff, prefs.toggleFxOff),
              const _Hint('ประหยัดแบตที่สุด · ภาพฉากหลังยังอยู่'),

              _toggleRow('ลดเอฟเฟกต์ในหน้าที่มีเนื้อหา', prefs.dimOnContent,
                  prefs.toggleDim),
              const _Hint('เอฟเฟกต์แรงเฉพาะหน้าเปิดแอปกับหน้าวิปัสสนา\n'
                  'หน้าที่มีตัวอักษรจะเบาลงอัตโนมัติเพื่อให้อ่านง่าย'),

              _toggleRow('ใช้ตามเทศกาลอัตโนมัติ', prefs.autoSeason,
                  prefs.toggleAuto),
              const _Hint('วันพระ วันวิสาขบูชา ระบบจะสลับให้เอง\n'
                  'ปิดถ้าอยากล็อกไว้แบบที่เลือกเอง'),

              const SizedBox(height: 18),
              OutlinedButton(
                onPressed: prefs.resetBackground,
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: T.hair),
                  foregroundColor: T.ash,
                  minimumSize: const Size.fromHeight(42),
                ),
                child: const Text('คืนค่าเริ่มต้น',
                    style: TextStyle(fontSize: 13)),
              ),
            ],
          );
        },
      ),
    );
  }

  String _levelName(double v) =>
      v < 0.7 ? 'เบา' : (v < 1.4 ? 'กลาง' : 'แรง');

  Widget _fxChip(FxKind f) {
    final on = prefs.fx == f && !prefs.fxOff;
    return GestureDetector(
      onTap: prefs.fxOff ? null : () => prefs.setFx(f),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: on ? T.gold : T.hair),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [T.panel, T.shrine],
          ),
          boxShadow: on
              ? [BoxShadow(color: T.gold.withValues(alpha: 0.16), blurRadius: 14)]
              : null,
        ),
        child: Row(children: [
          Container(
            width: 21,
            height: 21,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                gradient: T.giltGradient, shape: BoxShape.circle),
            child: Text(fxGlyphs[f]!,
                style: const TextStyle(
                    fontSize: 11, color: Color(0xFF2A1F0C), height: 1)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(fxNames[f]!,
                style: TextStyle(
                    fontSize: 12.5, color: on ? T.goldLit : T.ivory)),
          ),
        ]),
      ),
    );
  }

  Widget _segment(String label, double value) {
    final on = (prefs.level - value).abs() < 0.01 && !prefs.fxOff;
    return Expanded(
      child: GestureDetector(
        onTap: prefs.fxOff ? null : () => prefs.setLevel(value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            gradient: on ? T.giltGradient : null,
            border: Border.all(color: T.hair),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: on ? const Color(0xFF241A08) : T.ash,
              fontWeight: on ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }

  Widget _toggleRow(String label, bool on, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0x12DCAE4E))),
          ),
          child: Row(children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
            GoldSwitch(on: on),
          ]),
        ),
      );
}

/// ตัวอย่างย่อของแต่ละฉาก
class _SceneThumb extends StatelessWidget {
  final SceneKind scene;
  const _SceneThumb({required this.scene});

  @override
  Widget build(BuildContext context) {
    final p = Prefs()
      ..scene = scene
      ..fxOff = true;
    return AmbientBackground(prefs: p, child: const SizedBox.expand());
  }
}
