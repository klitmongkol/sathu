// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/home.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  หน้าหลัก = ประตูเข้าหมวดเนื้อหา
//
//  เป็นตะแกรงเพราะเพิ่มหมวดใหม่ได้ไม่จำกัด
//  ถ้าเอาหมวดไปไว้ที่ footer วันที่มี 9 หมวดจะยัดไม่ลง
//  และต้องรื้อโครงทั้งแอป
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

import '../models.dart';
import '../prefs.dart';
import '../sync.dart';
import '../theme.dart';
import 'player.dart';
import 'scripture.dart';

class KindTile {
  final String kind;
  final String glyph;
  final String label;
  final String note;

  /// รูปประจำหมวดจากเซิร์ฟ — ไม่มีก็ใช้สัญลักษณ์แทน
  final CoverImage? image;

  const KindTile(this.kind, this.glyph, this.label, this.note, {this.image});
}

/// หมวดทั้งหกในหน้าหลัก
///
/// ═══ นิยามที่ตกลงกันแล้ว ห้ามสับสน ═══
///
/// **บทสวดมนต์** (`chant`) — บทที่มีเสียงและคาราโอเกะไล่สีทีละพยางค์
/// แอดมินต้องนั่งตัดจังหวะเองทีละคำ จึงมีจำนวนจำกัดและโตช้า
///
/// **คลังบทสวดและคาถา** (`mantra`) — ทุกอย่างที่เป็นตัวหนังสือล้วน
/// บทสวด คาถา คำอธิษฐาน อะไรก็ได้ที่อ่านได้โดยไม่ต้องมีเสียง
///
/// ★ สองหมวดนี้ไม่เกี่ยวกัน ★
/// บทเดียวกันอาจอยู่ในคลังในฐานะตัวหนังสือ โดยที่ยังไม่มีคาราโอเกะ
/// การมีอยู่ในคลังไม่ได้แปลว่าจะมีเสียงตามมา และการมีคาราโอเกะ
/// ก็ไม่ได้แปลว่าต้องอยู่ในคลังด้วย
///
/// **วิปัสสนา** (`meditation`) — "ทำสิ่งนี้ นานเท่านี้ แล้ววนกลับ"
/// ครอบคลุมทั้งเดินจงกรม นั่งสมาธิ กำหนดลมหายใจ และอย่างอื่นที่คิดขึ้นใหม่
/// รหัสยังเป็น meditation ตามที่ตกลงกับเซิร์ฟ เปลี่ยนแค่ชื่อที่แสดง
///
/// **กิจกรรมทางศาสนา** (`routine`) — ชุดขั้นตอนที่ทำตามลำดับ
/// อ่านเป็นคัมภีร์ อ้างถึงได้เฉพาะเนื้อหาที่เป็นตัวหนังสือ ไม่มีเสียงและคาราโอเกะ
/// รหัสพิเศษของหมวดปฏิทิน
///
/// ★ ไม่ใช่ kind ที่เซิร์ฟส่งมา ★
///
/// ปฏิทินไม่มีบทให้แสดง แต่ให้เข้าถึงแบบเดียวกับหมวดอื่น
/// ผู้ใช้จะได้ไม่ต้องเรียนรู้สองแบบ
const kCalendarKind = '_calendar';

/// รหัสพิเศษของหมวดสนทนากับ AI
///
/// ★ แสดงเฉพาะเมื่อ features.ai.on เป็นจริง ★
///
/// เจ้าของกดปิดได้ทุกเมื่อจากหลังบ้าน มีผลทันทีไม่ต้องออกแอปใหม่
/// เช่นตอนงบหมดหรือเจอปัญหาแล้วอยากปิดชั่วคราว
const kAskKind = '_ask';


const kindTiles = [
  KindTile('chant', '☸', 'บทสวดมนต์', 'มีคาราโอเกะ'),
  KindTile('mantra', '✦', 'คลังบทสวดและคาถา', 'ตัวหนังสือล้วน'),
  KindTile('talk', '▤', 'เสียงธรรม', 'ฟังเสียงยาว'),
  KindTile('meditation', '◯', 'วิปัสสนา', 'ตั้งเวลาได้'),

  // ── ไม่มีหมวดคำภาวนา (recitation) ──
  //
  // ★ เจ้าของโปรเจกต์สั่งเอาออก อย่าเพิ่มกลับ ★
  //
  // เซิร์ฟยังส่งเนื้อหาชนิดนี้มาในลิสต์ และวิปัสสนาก็ไม่ได้อ้างถึงมันแล้ว
  // การไม่มีชื่อในรายการนี้ทำให้หมวดนั้นเข้าไม่ถึงจากหน้าหลัก
  // ซึ่งเป็นสิ่งที่ตั้งใจ ไม่ใช่ของที่ลืมใส่
  KindTile('routine', '≡', 'กิจกรรมทางศาสนา', 'ทำตามลำดับ'),
  KindTile(kCalendarKind, '☾', 'ปฏิทิน', 'วันพระ วันสำคัญ'),
  KindTile(kAskKind, '✽', 'สนทนาธรรม', 'ถาม AI ได้'),
];

class HomeScreen extends StatelessWidget {
  final Prefs prefs;
  final SyncEngine engine;
  final void Function(KindTile tile) onOpenKind;

  const HomeScreen({
    super.key,
    required this.engine,
    required this.onOpenKind,
    required this.prefs,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) {
        final items = engine.catalog?.items ?? const <CatalogItem>[];

        // นับจำนวนต่อหมวด — หมวดที่ยังไม่มีเนื้อหาเลยจะซ่อนไทล์
        // ดีกว่าให้กดเข้าไปเจอหน้าว่าง
        final counts = <String, int>{};
        for (final i in items) {
          counts[i.kind] = (counts[i.kind] ?? 0) + 1;
        }
        final visible = _tiles(counts);

        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
          children: [
            if (engine.lastPlayed != null) ...[
              const SectionLabel('สวดต่อจากเดิม'),
              _continueCard(context, engine.lastPlayed!),
            ],
            const SectionLabel('หมวดเนื้อหา'),
            if (visible.isEmpty)
              _emptyState()
            else
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 9,
                crossAxisSpacing: 9,
                childAspectRatio: 0.86,
                children: visible
                    .map((t) => _tile(t, counts[t.kind] ?? 0))
                    .toList(),
              ),
          ],
        );
      },
    );
  }

  /// ── หมวดที่จะแสดง ──
  ///
  /// ★ ใช้ sections จากเซิร์ฟก่อนเสมอ ★
  ///
  /// เดิมรายชื่อหมวดฝังอยู่ในแอป เปลี่ยนชื่อทีต้องออกแอปใหม่ทั้งรอบ
  /// ตอนนี้เจ้าของแก้ชื่อ เปลี่ยนรูป สลับลำดับ และซ่อนได้จากหลังบ้าน
  ///
  /// ★ ต้องมีทางถอย ★
  ///
  /// แอปรุ่นนี้อาจเจอเซิร์ฟรุ่นเก่าที่ยังไม่ส่ง sections
  /// ถ้าไม่มีทางถอย หน้าแรกจะว่างเปล่าทั้งที่มีเนื้อหาครบ
  List<KindTile> _tiles(Map<String, int> counts) {
    final sections = engine.catalog?.sortedSections ?? const <Section>[];

    if (sections.isEmpty) return _fallbackTiles(counts);

    // ★ หมวดที่เจ้าของสั่งซ่อนไม่อยู่ในลิสต์เลย ★
    // ไม่ได้ส่งมาพร้อมธงปิด จึงไม่ต้องกรองเอง
    return sections
        // หมวดที่มีบทแต่ยังไม่มีเนื้อหาเลย ซ่อนไว้ก่อน
        // ดีกว่าให้กดเข้าไปเจอหน้าว่าง
        .where((sec) => !sec.hasItems || (counts[sec.key] ?? 0) > 0)
        .map((sec) => KindTile(
              _kindOf(sec.key),
              // ไม่มีรูปก็ใช้สัญลักษณ์ตัวอักษรแทน
              _glyphOf(sec.key),
              sec.title,
              _noteOf(sec.key),
              image: sec.image,
            ))
        .toList();
  }

  /// รายชื่อที่ฝังในแอป — ใช้เมื่อเซิร์ฟยังไม่ส่ง sections
  List<KindTile> _fallbackTiles(Map<String, int> counts) => kindTiles
      .where((t) => t.kind == kCalendarKind || (counts[t.kind] ?? 0) > 0)
      .where((t) => t.kind != kAskKind || engine.featureOn('ai'))
      .toList();

  /// แปลง key ของเซิร์ฟเป็นรหัสที่แอปใช้ภายใน
  ///
  /// ห้าตัวแรกตรงกันเป๊ะ ส่วนสองตัวหลังเป็นหน้าจอของตัวเองที่ไม่ใช่ kind
  String _kindOf(String key) => switch (key) {
        'calendar' => kCalendarKind,
        'ai' => kAskKind,
        _ => key,
      };

  /// สัญลักษณ์ประจำหมวด — ใช้เมื่อไม่มีรูป
  ///
  /// เก็บในแอปเพราะเป็นเรื่องหน้าตา ไม่ใช่เนื้อหา
  /// key ที่ไม่รู้จักได้ดอกจัน ซึ่งดีกว่าช่องว่าง
  String _glyphOf(String key) => switch (key) {
        'chant' => '☸',
        'mantra' => '✦',
        'talk' => '▤',
        'meditation' => '◯',
        'routine' => '≡',
        'calendar' => '☾',
        'ai' => '✽',
        _ => '✻',
      };

  String _noteOf(String key) => switch (key) {
        'chant' => 'มีคาราโอเกะ',
        'mantra' => 'ตัวหนังสือล้วน',
        'talk' => 'ฟังเสียงยาว',
        'meditation' => 'ตั้งเวลาได้',
        'routine' => 'ทำตามลำดับ',
        'calendar' => 'วันพระ วันสำคัญ',
        'ai' => 'ถาม AI ได้',
        _ => '',
      };

  /// รูปประจำหมวดในไทล์
  ///
  /// วงกลมขนาดเดียวกับสัญลักษณ์ที่ใช้แทน จะได้ไม่กระโดดเมื่อบางหมวดมีรูป
  /// บางหมวดไม่มี
  Widget _tileImage(CoverImage img) {
    final f = engine.store.backdropFile(img.fileName);

    return Container(
      width: 36,
      height: 36,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0x1FDCAE4E),
        boxShadow: [
          BoxShadow(color: T.gold.withValues(alpha: 0.18), blurRadius: 11),
        ],
      ),
      child: f.existsSync()
          ? Image.file(f, fit: BoxFit.cover, cacheWidth: 108)
          : Image.network(
              img.url,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Text(
                '✻',
                style: const TextStyle(fontSize: 15, color: T.gold),
              ),
            ),
    );
  }

  Widget _continueCard(BuildContext context, CatalogItem item) {
    return GestureDetector(
      onTap: () async {
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => item.kind == 'mantra'
              ? ScriptureScreen(engine: engine, item: item, prefs: prefs)
              : PlayerScreen(engine: engine, item: item, prefs: prefs),
        ));
        // กลับมาแล้วอัปเดตการ์ดให้ตรงกับตำแหน่งใหม่
        engine.refreshLastPlayed();
      },
      child: Container(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: T.hair),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            T.gold.withValues(alpha: 0.13),
            T.shrine.withValues(alpha: 0.75),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('ค้างไว้ล่าสุด',
                    style: TextStyle(
                        fontSize: 10, color: T.gold, letterSpacing: 1)),
              ),
              // ปุ่มเก็บบทถูกเอาออกจากการ์ดนี้ตามคำสั่งเจ้าของโปรเจกต์
              // คนที่อยากเก็บบทจะไปกดในหน้ารายการเอง
              _dismissButton(),
            ],
          ),
          Text(item.title,
              style: const TextStyle(fontFamily: T.serif, fontSize: 18)),
          const SizedBox(height: 3),
          Text(item.kindLabel,
              style: const TextStyle(fontSize: 10.5, color: T.ash)),
          const SizedBox(height: 10),
          Row(
            children: [
              Gilt(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                radius: 2,
                child: const Text('▸ สวดต่อ',
                    style: TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF241A08),
                        fontWeight: FontWeight.w600)),
              ),
              if (engine.history.hasResumePoint) ...[
                const SizedBox(width: 9),
                Text(
                  'ค้างที่ ${_fmt(engine.history.lastPositionMs)}',
                  style: const TextStyle(fontSize: 10.5, color: T.ash),
                ),
              ],
            ],
          ),
        ],
      ),
      ),
    );
  }

  /// เอาการ์ด "สวดต่อจากเดิม" ออก
  ///
  /// ★ ไม่ถามยืนยัน ★ เจ้าของโปรเจกต์สั่งไว้ว่ากดแล้วเอาออกเลย
  /// คนที่กดปุ่มนี้คือคนที่ไม่ต้องการสวดต่ออยู่แล้ว การถามซ้ำคือการขวางทาง
  ///
  /// clear() ล้างทั้ง id ตำแหน่ง และเวลา — ครั้งหน้าเปิดบทเดิมจะเริ่มจากต้น
  /// พื้นที่กด 34x34 กว้างกว่าตัวกากบาทเอง เพื่อให้กดติดง่ายด้วยนิ้วโป้ง
  Widget _dismissButton() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        await engine.history.clear();
        engine.refreshLastPlayed();
      },
      child: SizedBox(
        width: 34,
        height: 34,
        child: Center(
          child: Icon(Icons.close_rounded,
              size: 22, color: T.gold.withValues(alpha: 0.8)),
        ),
      ),
    );
  }

  /// แยกชั่วโมงออกมาเมื่อเกินหนึ่งชั่วโมง
  /// วันหน้าธรรมเทศนาจะโผล่ในการ์ดนี้ด้วย ซึ่งยาวหลายชั่วโมง
  String _fmt(int ms) {
    final t = ms ~/ 1000;
    final h = t ~/ 3600;
    final m = (t % 3600) ~/ 60;
    final sec = (t % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$sec' : '$m:$sec';
  }

  Widget _tile(KindTile t, int count) {
    return Panel(
      onTap: () => onOpenKind(t),
      padding: const EdgeInsets.fromLTRB(6, 13, 6, 10),
      child: Stack(children: [
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // รูปจากเซิร์ฟถ้ามี ไม่มีก็ใช้สัญลักษณ์ตัวอักษร
            //
            // ★ ครอบตรงกลาง ไม่บีบให้ผิดสัดส่วน ★
            // เซิร์ฟเรียงภาพจัตุรัสขึ้นก่อนให้เจ้าของเลือก แต่ไม่ได้บังคับ
            // เจ้าของเลือกภาพแนวนอนได้ ซึ่งต้องครอบไม่ใช่บีบ
            if (t.image != null)
              _tileImage(t.image!)
            else
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: T.giltGradient,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                        color: T.gold.withValues(alpha: 0.24),
                        blurRadius: 13),
                  ],
                ),
                child: Text(t.glyph,
                    style: const TextStyle(
                        fontSize: 16, color: Color(0xFF2A1F0C), height: 1)),
              ),
            const SizedBox(height: 8),
            Text(t.label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontFamily: T.serif, fontSize: 13.5, height: 1.3)),
            const SizedBox(height: 2),
            Text(t.note,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 8.5, color: T.ash)),
          ],
        ),
        // ป้ายจำนวนบท — ปฏิทินไม่มีบทจึงไม่มีป้าย
        // ใส่เลข 0 จะดูเหมือนหมวดว่างทั้งที่ข้างในมีของ
        if (t.kind != kCalendarKind && t.kind != kAskKind)
          Positioned(
            top: 0,
            right: 0,
            child: Gilt(
              radius: 8,
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              child: Text('$count',
                  style: const TextStyle(
                      fontSize: 8,
                      color: Color(0xFF241A08),
                      fontWeight: FontWeight.w600)),
            ),
          ),
      ]),
    );
  }

  Widget _emptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60),
      child: Column(children: [
        Text('๛',
            style: TextStyle(
                fontSize: 40,
                fontFamily: T.serif,
                color: T.ash.withValues(alpha: 0.5))),
        const SizedBox(height: 12),
        const Text('ยังไม่มีเนื้อหา',
            style: TextStyle(color: T.ash, fontSize: 13)),
        const SizedBox(height: 6),
        const Text('ลองเชื่อมต่ออินเทอร์เน็ตแล้วซิงก์ใหม่',
            style: TextStyle(color: T.ash, fontSize: 11)),
      ]),
    );
  }
}
