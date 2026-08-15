// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/settings.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

import '../background.dart';
import '../config.dart';
import '../prefs.dart';
import '../sync.dart';
import '../theme.dart';
import 'pages.dart';

class SettingsScreen extends StatelessWidget {
  final Prefs prefs;
  final SyncEngine engine;
  final VoidCallback onOpenDownloads;

  const SettingsScreen({
    super.key,
    required this.prefs,
    required this.engine,
    required this.onOpenDownloads,
  });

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
          ],
        );
      },
    );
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

  Widget _info(String label, String value) => _row(Row(children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 14.5))),
        Text(value, style: const TextStyle(fontSize: 11.5, color: T.ash)),
      ]));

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
        title: const Text('ฉากหลังและเอฟเฟกต์',
            style: TextStyle(fontFamily: T.serif, fontSize: 17)),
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
              const _Hint('เอฟเฟกต์แรงเฉพาะหน้าเปิดแอปกับหน้านั่งสมาธิ\n'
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
