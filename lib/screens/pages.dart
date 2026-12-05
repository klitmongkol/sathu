// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/pages.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  รวมหน้าที่โครงเหมือนกัน — รายการในหมวด · กำลังโหลด · บันทึก
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

import '../mine.dart';
import '../models.dart';
import '../prefs.dart';
import '../save_button.dart';
import '../sync.dart';
import '../theme.dart';
import 'home.dart';
import 'mine_chants.dart';
import 'player.dart';
import 'scripture.dart';
import 'routine.dart';
import 'talk.dart';
import 'vipassana.dart';

String fmtSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / 1048576).toStringAsFixed(1)} MB';
}

/// บรรทัดสถานะ + แถบความคืบหน้า ที่วางใต้ชื่อบทในทุกหน้าที่มีรายการ
///
/// ★ กฎของเจ้าของโปรเจกต์ ★
/// ทุกบทที่เผยแพร่ต้องแสดงชื่อเสมอ ไม่ว่าโหลดแล้วหรือยัง
/// ตัวนี้บอกสถานะอย่างเดียว ไม่มีทางทำให้แถวหายไปจากลิสต์
List<Widget> itemStatus(SyncEngine engine, CatalogItem item,
    {String readyText = ''}) {
  final prog = engine.progress[item.id];
  final ready = engine.store.statusOf(item) == LocalStatus.ready;
  final waiting = engine.awaitingId == item.id && !ready;
  final err = engine.failed[item.id];

  final String line;
  if (prog != null) {
    final pct = (prog * 100).toStringAsFixed(0);
    line = waiting
        ? 'แซงคิวให้แล้ว · $pct% · จะเปิดให้ทันทีที่เสร็จ'
        : 'กำลังโหลด $pct%';
  } else if (err != null) {
    // ★ ห้ามโชว์ข้อความ exception ดิบให้ผู้ใช้ ★
    // ของดิบยังดูได้ที่ ตั้งค่า → กำลังโหลด ซึ่งเป็นหน้าสำหรับตรวจ
    line = 'โหลดไม่สำเร็จ · แตะเพื่อลองใหม่';
  } else if (ready) {
    line = readyText;
  } else {
    line = waiting
        ? 'รอคิว · จะเปิดให้ทันทีที่เสร็จ'
        : 'รอโหลด · ${fmtSize(item.totalBytes)}';
  }

  return [
    if (line.isNotEmpty) ...[
      const SizedBox(height: 3),
      Text(
        line,
        style: TextStyle(
          fontSize: 10.5,
          color: err != null
              ? T.ember
              : waiting
                  ? T.goldLit
                  : T.ash,
        ),
      ),
    ],
    if (prog != null) ...[
      const SizedBox(height: 6),
      ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: LinearProgressIndicator(
          value: prog,
          minHeight: 3,
          backgroundColor: Colors.black.withValues(alpha: 0.4),
          valueColor: const AlwaysStoppedAnimation(T.gold),
        ),
      ),
    ],
  ];
}

/// เปิดบทที่ผู้ใช้แตะรอไว้ให้เอง เมื่อโหลดเสร็จ
///
/// เปิดต่อเมื่อครบสามข้อเท่านั้น ตามที่เจ้าของโปรเจกต์กำหนด
///   ๑ ผู้ใช้ยังอยู่หน้าลิสต์นั้น ไม่ได้เดินไปหน้าอื่น
///   ๒ ยังไม่ได้แตะบทอื่นทับ — แตะทับ = เปลี่ยนเป้าหมายแล้ว
///   ๓ บทนั้นโหลดเสร็จจริง
void autoOpenWhenReady(
  BuildContext context,
  SyncEngine engine,
  List<CatalogItem> items,
  void Function(BuildContext, CatalogItem) open,
) {
  final id = engine.awaitingId;
  if (id == null) return;

  final match = items.where((i) => i.id == id);
  if (match.isEmpty) return;

  final item = match.first;
  if (engine.store.statusOf(item) != LocalStatus.ready) return;

  // เปิดหลังวาดเฟรมนี้เสร็จ จะสั่ง Navigator ระหว่าง build ไม่ได้
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    if (engine.awaitingId != id) return;
    engine.awaitingId = null;
    open(context, item);
  });
}

// ══════════════ รายการในหมวด ══════════════

class CategoryScreen extends StatelessWidget {
  final Prefs prefs;
  final SyncEngine engine;
  final KindTile tile;

  /// คลังของผู้ใช้ — ใช้เฉพาะหมวดคลังบทสวดที่มีแท็บย่อย
  final MineStore mine;

  const CategoryScreen({
    super.key,
    required this.engine,
    required this.tile,
    required this.prefs,
    required this.mine,
  });

  /// พร้อมใช้ = เปิดหน้าสวด · ยังไม่มี = ดันขึ้นหัวคิวโหลด
  void _open(BuildContext context, CatalogItem item) async {
    await Navigator.of(context).push(MaterialPageRoute(
      // กิจกรรมเปิดเป็นหนังสือ ส่วนบทเดี่ยวเปิดหน้าสวดตามปกติ
      builder: (_) => switch (item.kind) {
        'routine' =>
          RoutineScreen(engine: engine, item: item, prefs: prefs),
        'talk' => TalkScreen(engine: engine, item: item, prefs: prefs),
        'meditation' =>
          VipassanaScreen(engine: engine, item: item, prefs: prefs),
        // คาถาคือตัวหนังสือล้วน ไม่มีเสียง ไม่มีคาราโอเกะ
        // ส่งเข้า PlayerScreen จะได้หน้าว่างกับคำว่า "บทนี้ยังไม่มีคาราโอเกะ"
        'mantra' =>
          ScriptureScreen(engine: engine, item: item, prefs: prefs),
        _ => PlayerScreen(engine: engine, item: item, prefs: prefs),
      },
    ));
    // กลับมาแล้วให้การ์ด "สวดต่อจากเดิม" ตรงกับความจริง
    engine.refreshLastPlayed();
  }

  @override
  Widget build(BuildContext context) {
    // ── หมวดคลังบทสวดและคาถามีแท็บย่อย ──
    //
    // ฝั่งแอปคือของเดิมทุกบรรทัด ฝั่งของฉันคือบทที่ผู้ใช้เขียนเอง
    // ★ สองฝั่งไม่ยุ่งกันเลย ★ คนละที่เก็บ คนละหมวด คนละโค้ด
    //
    // หมวดอื่นไม่มีแท็บ เพราะไม่มีของฝั่งผู้ใช้ให้แสดง
    if (tile.kind == 'mantra') {
      return MantraTabs(
        engine: engine,
        prefs: prefs,
        mine: mine,
        appSide: _appSide,
      );
    }
    return _appSide(context);
  }

  /// ฝั่งแอป — เนื้อหาจากเซิร์ฟ ไม่เปลี่ยนจากเดิมสักบรรทัด
  Widget _appSide(BuildContext context) {
    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) {
        final catalog = engine.catalog;

        // ── หมวดย่อย ──
        //
        // ★ แสดงทุกหมวดที่เซิร์ฟส่งมา รวมหมวดที่ยังไม่มีบท ★
        //
        // เจ้าของโปรเจกต์สั่งว่าเมนูต้องครบตั้งแต่แรก หมวดที่สร้างไว้แล้ว
        // แต่ยังไม่ได้ใส่บทต้องเห็นในแอปด้วย ไม่ใช่โผล่มาทีหลัง
        //
        // ★ ห้ามเขียนรายการหมวดตายตัวในโค้ด ★
        // เจ้าของเพิ่มหมวดใหม่ได้ตลอดโดยไม่ต้องอัปแอป
        final subs = catalog?.subCategories(tile.kind) ?? const <Category>[];

        final all = (catalog?.items ?? const <CatalogItem>[])
            .where((i) => !engine.isHidden(i))
            .where((i) => i.kind == tile.kind)
            .toList()
          ..sort((a, b) => a.order.compareTo(b.order));

        autoOpenWhenReady(context, engine, all, _open);

        // ไม่มีหมวดย่อย = แสดงบททั้งหมดเลย เหมือนเดิม
        if (subs.isEmpty) return _itemList(all);

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
          itemCount: subs.length,
          itemBuilder: (context, i) {
            final c = subs[i];
            final n = all.where((x) => x.categories.contains(c.id)).length;
            return _categoryCard(context, c, n);
          },
        );
      },
    );
  }

  Widget _itemList(List<CatalogItem> items) {
    if (items.isEmpty) {
      return const Center(
        child: Text('ยังไม่มีเนื้อหาในหมวดนี้',
            style: TextStyle(color: T.ash, fontSize: 13)),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      itemCount: items.length,
      itemBuilder: (context, i) => _row(context, items[i]),
    );
  }

  /// การ์ดหมวดย่อย
  ///
  /// รูปกว้างเต็มจอ ชื่อทับส่วนล่าง มีกรอบทองซ้อนในแบบคัมภีร์
  ///
  /// หมวดว่างจางลงและบอกว่ายังไม่มีเนื้อหา แต่ยังกดเข้าไปได้
  /// เพราะการกดไม่ได้จะดูเหมือนแอปค้างมากกว่าจะสื่อว่ายังไม่พร้อม
  Widget _categoryCard(BuildContext context, Category c, int count) {
    final empty = count == 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => _SubCategoryScreen(
            engine: engine,
            tile: tile,
            category: c,
            prefs: prefs,
          ),
        )),
        child: Opacity(
          opacity: empty ? 0.62 : 1,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: 180,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _cardImage(c.image),

                  // ไล่สีมืดจากล่างขึ้นบน ให้ตัวหนังสืออ่านออกบนรูปสว่าง
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x0D080603), Color(0xE0080603)],
                        stops: [0.4, 1],
                      ),
                    ),
                  ),

                  // กรอบทองซ้อนใน — ภาษาเดียวกับหน้าคัมภีร์
                  Padding(
                    padding: const EdgeInsets.all(5),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0x47C69E56)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),

                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: T.serif,
                            fontSize: 20,
                            color: Color(0xFFF8E3AE),
                            shadows: [
                              Shadow(
                                  color: Color(0xB3000000),
                                  blurRadius: 8,
                                  offset: Offset(0, 2)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          empty ? 'ยังไม่มีเนื้อหา' : '$count รายการ',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: empty
                                ? const Color(0xB3D9743C)
                                : const Color(0xA6C8A87A),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// รูปการ์ด — ครอบตรงกลางเสมอ ไม่ปฏิเสธภาพที่ไม่ใช่สัดส่วนที่คาด
  ///
  /// ภาพที่เพี้ยนสัดส่วนยังดีกว่าการ์ดว่างเปล่าโดยที่คนทำเนื้อหาไม่รู้ว่าทำไม
  Widget _cardImage(CoverImage? img) {
    if (img == null) {
      // ไม่มีรูป — พื้นไล่สีให้การ์ดยังดูเป็นการ์ด ไม่ใช่ช่องว่าง
      return const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF3A2A17), Color(0xFF1A1209)],
          ),
        ),
      );
    }

    final f = engine.store.backdropFile(img.fileName);

    return f.existsSync()
        ? Image.file(f, fit: BoxFit.cover, cacheWidth: 960)
        : Image.network(
            img.url,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const ColoredBox(
              color: Color(0xFF241A10),
            ),
          );
  }

  Widget _row(BuildContext context, CatalogItem item) {
    final ready = engine.store.statusOf(item) == LocalStatus.ready;

    return InkWell(
      // ★ แตะได้ตลอด แม้กำลังโหลดอยู่ ★
      // แตะแล้วบทนี้ถูกดันขึ้นหัวคิว และจะเปิดให้เองเมื่อโหลดเสร็จ
      onTap: ready
          ? () => _open(context, item)
          : () => engine.requestNow(item.id),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0x12DCAE4E))),
        ),
        child: Row(children: [
          // รูปปก — มีเฉพาะบทที่คนทำเนื้อหาตั้งไว้
          //
          // ★ ไม่มีก็ไม่แสดงอะไร ★
          // ห้ามไปหยิบรูปอื่นมาใส่แทน เพราะรูปของจังหวะไม่ใช่รูปปก
          // และการเว้นช่องว่างไว้จะทำให้รายการดูเหมือนโหลดไม่เสร็จ
          if (item.cover != null) _cover(item.cover!),

          // สถานะ — เขียว = พร้อมใช้ · เทา = ยังไม่โหลด
          //
          // บทที่สตรีมใช้ไอคอนคลื่นแทนจุด เพราะมันไม่มีสถานะโหลดเสร็จ
          // การขึ้นจุดเขียวว่าพร้อมแล้วจะทำให้เข้าใจว่ามีไฟล์อยู่ในเครื่อง
          if (item.streamOnly)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Icon(Icons.wifi_tethering, size: 13, color: T.goldDim),
            )
          else
            Container(
              width: 6,
              height: 6,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ready ? T.jade : T.ash.withValues(alpha: 0.5),
                boxShadow: ready
                    ? [
                        BoxShadow(
                            color: T.jade.withValues(alpha: 0.7), blurRadius: 6)
                      ]
                    : null,
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title,
                    style: const TextStyle(fontFamily: T.serif, fontSize: 16)),
                ...itemStatus(engine, item,
                    readyText: [
                      if (item.audio != null) _dur(item.audio!.durationMs),
                      if (item.capabilities.contains('translation')) 'มีคำแปล',
                    ].join(' · ')),
              ],
            ),
          ),

          // บันทึกได้จากรายการเลย ไม่ต้องเข้าไปในบทก่อน
          SaveButton(prefs: prefs, itemId: item.id, size: 17),
        ]),
      ),
    );
  }

  /// แปลงเวลาเป็นข้อความ
  ///
  /// เกินหนึ่งชั่วโมงต้องแยกชั่วโมงออกมา ไม่งั้นกัณฑ์ 6 ชั่วโมง
  /// จะแสดงเป็น 358:52 ซึ่งอ่านไม่ออกว่านานแค่ไหน
  ///
  /// บทสวดมนต์ยาวไม่กี่นาทีจึงไม่เคยเจอปัญหานี้
  /// มาโผล่ตอนมีเสียงธรรมเข้าระบบ
  /// รูปปกในรายการ
  ///
  /// ครอบตรงกลางเสมอ เพราะรูปปกไม่ได้ตัดเป็นจัตุรัสมาให้
  /// ภาพที่เพี้ยนสัดส่วนยังดีกว่าช่องว่างที่ไม่มีใครรู้ว่าทำไม
  Widget _cover(CoverImage c) {
    final f = engine.store.backdropFile(c.fileName);

    return Container(
      width: 44,
      height: 44,
      margin: const EdgeInsets.only(right: 11),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        color: const Color(0x1FDCAE4E),
      ),
      clipBehavior: Clip.antiAlias,
      child: f.existsSync()
          ? Image.file(f, fit: BoxFit.cover, cacheWidth: 132)
          // ยังโหลดไม่เสร็จก็ดึงสดไปก่อน ดีกว่าปล่อยว่าง
          : Image.network(
              c.url,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
    );
  }

  String _dur(int ms) {
    final total = (ms / 1000).round();
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final sec = total % 60;

    final mm = m.toString().padLeft(2, '0');
    final ss = sec.toString().padLeft(2, '0');

    return h > 0 ? '$h:$mm:$ss' : '$m:$ss';
  }
}

// ══════════════ กำลังโหลด ══════════════

/// รายการบทในหมวดย่อยหนึ่ง
///
/// เปิดจากการ์ดในหน้าหมวด มีรูปหมวดเป็นหัวจอ
class _SubCategoryScreen extends StatelessWidget {
  final Prefs prefs;
  final SyncEngine engine;
  final KindTile tile;
  final Category category;

  const _SubCategoryScreen({
    required this.engine,
    required this.tile,
    required this.category,
    required this.prefs,
  });

  void _open(BuildContext context, CatalogItem item) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => switch (item.kind) {
        'routine' =>
          RoutineScreen(engine: engine, item: item, prefs: prefs),
        'talk' => TalkScreen(engine: engine, item: item, prefs: prefs),
        'meditation' =>
          VipassanaScreen(engine: engine, item: item, prefs: prefs),
        // คาถาคือตัวหนังสือล้วน ไม่มีเสียง ไม่มีคาราโอเกะ
        // ส่งเข้า PlayerScreen จะได้หน้าว่างกับคำว่า "บทนี้ยังไม่มีคาราโอเกะ"
        'mantra' =>
          ScriptureScreen(engine: engine, item: item, prefs: prefs),
        _ => PlayerScreen(engine: engine, item: item, prefs: prefs),
      },
    ));
    engine.refreshLastPlayed();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: T.voidBg,
      body: ListenableBuilder(
        listenable: engine,
        builder: (context, _) {
          final items = (engine.catalog?.items ?? const <CatalogItem>[])
              .where((i) => !engine.isHidden(i))
              .where((i) => i.kind == tile.kind)
              .where((i) => i.categories.contains(category.id))
              .toList()
            ..sort((a, b) => a.order.compareTo(b.order));

          autoOpenWhenReady(context, engine, items, _open);

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: category.image == null ? 0 : 170,
                pinned: true,
                backgroundColor: T.shrine,
                foregroundColor: T.ivory,
                // ชื่อกดกลับได้ด้วย
                title: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Text(category.title,
                      style: const TextStyle(fontSize: 15, color: T.ivory)),
                ),
                flexibleSpace: category.image == null
                    ? null
                    : FlexibleSpaceBar(
                        background: Stack(
                          fit: StackFit.expand,
                          children: [
                            _headerImage(),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0x99080603),
                                    Color(0x33080603),
                                    Color(0xE6080603),
                                  ],
                                  stops: [0, 0.45, 1],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),

              if (items.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text('หมวดนี้ยังไม่มีเนื้อหา',
                        style: TextStyle(color: T.ash, fontSize: 13)),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                  sliver: SliverList.builder(
                    itemCount: items.length,
                    itemBuilder: (context, i) => _row(context, items[i]),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _headerImage() {
    final img = category.image!;
    final f = engine.store.backdropFile(img.fileName);

    return f.existsSync()
        ? Image.file(f, fit: BoxFit.cover, cacheWidth: 960)
        : Image.network(
            img.url,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                const ColoredBox(color: Color(0xFF241A10)),
          );
  }

  /// แถวบท — โครงเดียวกับหน้าหมวดหลัก
  Widget _row(BuildContext context, CatalogItem item) {
    final ready = engine.store.statusOf(item) == LocalStatus.ready;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        onTap: () =>
            ready ? _open(context, item) : engine.requestNow(item.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          child: Row(
            children: [
              if (item.cover != null) _thumb(item.cover!),
              if (item.streamOnly)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child:
                      Icon(Icons.wifi_tethering, size: 13, color: T.goldDim),
                )
              else
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ready ? T.jade : T.ash.withValues(alpha: 0.5),
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style:
                            const TextStyle(fontSize: 13.5, color: T.ivory)),
                    ...itemStatus(engine, item,
                        readyText: item.audio == null
                            ? ''
                            : _dur(item.audio!.durationMs)),
                  ],
                ),
              ),

              // เก็บได้จากรายการเลย ไม่ต้องเข้าไปในบทก่อน
              SaveButton(prefs: prefs, itemId: item.id, size: 17),
            ],
          ),
        ),
      ),
    );
  }

  Widget _thumb(CoverImage c) {
    final f = engine.store.backdropFile(c.fileName);

    return Container(
      width: 44,
      height: 44,
      margin: const EdgeInsets.only(right: 11),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        color: const Color(0x1FDCAE4E),
      ),
      child: f.existsSync()
          ? Image.file(f, fit: BoxFit.cover, cacheWidth: 132)
          : Image.network(c.url,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink()),
    );
  }

  String _dur(int ms) {
    final t = (ms / 1000).round();
    final h = t ~/ 3600;
    final m = (t % 3600) ~/ 60;
    final s = (t % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
  }
}

class DownloadsScreen extends StatelessWidget {
  final Prefs prefs;
  final SyncEngine engine;
  const DownloadsScreen({
    super.key,
    required this.engine,
    required this.prefs,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) {
        final pending = engine.pending;
        final offline = engine.message.contains('ไม่สำเร็จ');

        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
          children: [
            if (offline)
              Container(
                padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: T.ember.withValues(alpha: 0.09),
                  border: const Border(
                      left: BorderSide(color: T.ember, width: 2)),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ต่ออินเทอร์เน็ตไม่ได้',
                        style: TextStyle(fontSize: 12)),
                    SizedBox(height: 2),
                    Text('จะโหลดต่อให้เองเมื่อกลับมาออนไลน์',
                        style: TextStyle(fontSize: 10.5, color: T.ash)),
                  ],
                ),
              ),

            if (pending.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 70),
                child: Column(children: [
                  Text('✓',
                      style: TextStyle(
                          fontSize: 34,
                          color: T.jade.withValues(alpha: 0.7))),
                  const SizedBox(height: 12),
                  const Text('เนื้อหาครบแล้ว',
                      style: TextStyle(color: T.ash, fontSize: 13)),
                ]),
              )
            else ...[
              Text(
                '${offline ? "ค้างไว้" : "เหลืออีก"} ${pending.length} รายการ · '
                '${fmtSize(engine.pendingBytes)}',
                style: const TextStyle(fontSize: 11.5, color: T.ash),
              ),
              const SizedBox(height: 8),
              ...pending.map((i) => _row(i, offline)),
              // ★ ไม่มีปุ่ม "โหลดทั้งหมด" แล้ว ★
              // เจ้าของโปรเจกต์สั่งเอาออก แอปเติมเนื้อหาให้เองเมื่อเจอ WiFi
              // หน้านี้เหลือหน้าที่เดียวคือบอกว่าเหลืออะไรอยู่
            ],
          ],
        );
      },
    );
  }

  Widget _row(CatalogItem item, bool offline) {
    final prog = engine.progress[item.id];
    final err = engine.failed[item.id];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0x12DCAE4E))),
      ),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.title,
                  style: const TextStyle(fontFamily: T.serif, fontSize: 15.5)),
              const SizedBox(height: 3),
              Text(
                err ?? fmtSize(item.totalBytes),
                style: TextStyle(
                    fontSize: 10.5, color: err != null ? T.ember : T.ash),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: prog ?? 0,
                  minHeight: 3,
                  backgroundColor: Colors.black.withValues(alpha: 0.4),
                  valueColor: AlwaysStoppedAnimation(
                      offline ? T.ash.withValues(alpha: 0.5) : T.gold),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Text(
          prog != null
              ? '${(prog * 100).toStringAsFixed(0)}%'
              : offline
                  ? 'รอเน็ต'
                  : 'รอคิว',
          style: TextStyle(
            fontSize: prog != null ? 11 : 10,
            color: prog != null ? T.gold : T.ash,
          ),
        ),
      ]),
    );
  }
}

// ══════════════ บันทึก ══════════════

/// หน้าบันทึก — บทที่ผู้ใช้เก็บไว้
///
/// ★ แสดงได้ทุกชนิด ★
///
/// เก็บเป็นรหัสอย่างเดียว จึงไม่ต้องรู้ว่าเป็นบทสวด คาถา เสียงธรรม
/// วิปัสสนา หรือกิจกรรม
///
/// บทที่ถูกลบจากเซิร์ฟจะหายเองเพราะหาไม่เจอในแคตตาล็อก
/// ไม่ต้องไล่ล้างรหัสค้าง และผู้ใช้ไม่เห็นรายการที่กดแล้วเปิดไม่ได้
class SavedScreen extends StatelessWidget {
  final SyncEngine engine;
  final Prefs prefs;

  const SavedScreen({
    super.key,
    required this.engine,
    required this.prefs,
  });

  void _open(BuildContext context, CatalogItem item) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => switch (item.kind) {
        'routine' =>
          RoutineScreen(engine: engine, item: item, prefs: prefs),
        'talk' => TalkScreen(engine: engine, item: item, prefs: prefs),
        'meditation' =>
          VipassanaScreen(engine: engine, item: item, prefs: prefs),
        // คาถาคือตัวหนังสือล้วน ไม่มีเสียง ไม่มีคาราโอเกะ
        // ส่งเข้า PlayerScreen จะได้หน้าว่างกับคำว่า "บทนี้ยังไม่มีคาราโอเกะ"
        'mantra' =>
          ScriptureScreen(engine: engine, item: item, prefs: prefs),
        _ => PlayerScreen(engine: engine, item: item, prefs: prefs),
      },
    ));
    engine.refreshLastPlayed();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([engine, prefs]),
      builder: (context, _) {
        final all = engine.catalog?.items ?? const <CatalogItem>[];

        // เรียงตามลำดับที่บันทึก ไม่ใช่ตามลำดับในแคตตาล็อก
        // อันที่เพิ่งบันทึกอยู่บนสุด เพราะคนมักหาของที่เพิ่งเจอ
        final items = <CatalogItem>[];
        for (final id in prefs.saved) {
          final found = all.where((i) => i.id == id && !engine.isHidden(i));
          if (found.isNotEmpty) items.add(found.first);
        }

        if (items.isEmpty) return _empty();

        autoOpenWhenReady(context, engine, items, _open);

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
          itemCount: items.length,
          itemBuilder: (context, i) => _row(context, items[i]),
        );
      },
    );
  }

  Widget _empty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bookmark_border,
                size: 34, color: T.ash.withValues(alpha: 0.5)),
            const SizedBox(height: 14),
            const Text('ยังไม่มีอะไรเก็บไว้',
                style: TextStyle(fontFamily: T.serif, fontSize: 16)),
            const SizedBox(height: 8),
            const Text(
              'แตะที่คั่นหนังสือในบทใดก็ได้\nแล้วบทนั้นจะมาอยู่ที่นี่',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: T.ash, height: 1.7),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, CatalogItem item) {
    final ready = engine.store.statusOf(item) == LocalStatus.ready;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        onTap: () =>
            ready ? _open(context, item) : engine.requestNow(item.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 11, 4, 11),
          child: Row(
            children: [
              if (item.cover != null) _thumb(item.cover!),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style:
                            const TextStyle(fontSize: 13.5, color: T.ivory)),
                    ...itemStatus(engine, item, readyText: item.kindLabel),
                  ],
                ),
              ),

              // เอาออกจากบันทึกได้ตรงนี้เลย ไม่ต้องเข้าไปในบท
              SaveButton(prefs: prefs, itemId: item.id, size: 17),
            ],
          ),
        ),
      ),
    );
  }

  Widget _thumb(CoverImage c) {
    final f = engine.store.backdropFile(c.fileName);

    return Container(
      width: 44,
      height: 44,
      margin: const EdgeInsets.only(right: 11),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        color: const Color(0x1FDCAE4E),
      ),
      child: f.existsSync()
          ? Image.file(f, fit: BoxFit.cover, cacheWidth: 132)
          : Image.network(c.url,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink()),
    );
  }
}
