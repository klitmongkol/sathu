// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/mine_chants.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  บทสวดของฉัน — แท็บย่อย · รายการ · หมวดของผู้ใช้ · หน้าเขียน · หน้าอ่าน
//
//  ทุกอย่างในไฟล์นี้อยู่ในเครื่องล้วน ไม่มีการเรียกเซิร์ฟเวอร์
//  จึงไม่มีสถานะกำลังโหลด ไม่มีแถบความคืบหน้า และไม่มีทางโหลดไม่สำเร็จ
//
//  ★ หมวดของผู้ใช้ไม่เกี่ยวกับหมวดย่อยของเซิร์ฟเลย ★
//  คนละที่เก็บ คนละโครงสร้าง คนละโค้ด ไม่มีจุดไหนแตะกัน
//
//  ★ ห้ามแตะ scripture_paper.dart และ scripture_roll.dart ★
//  หน้าอ่านที่นี่เป็นของเรียบ ๆ ของตัวเอง ไม่ได้ยืมตัวพื้นกระดาษมา
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

import '../mine.dart';
import '../models.dart';
import '../prefs.dart';
import '../sync.dart';
import '../theme.dart';
import 'mine_editor.dart';

// ══════════════ แท็บย่อยของหมวดคลังบทสวด ══════════════

/// ครอบสองฝั่งไว้ด้วยกัน — ของแอป กับ ของผู้ใช้
///
/// ★ ฝั่งแอปส่งเข้ามาเป็นฟังก์ชัน ไม่ได้เขียนซ้ำที่นี่ ★
/// ตรรกะเดิมทั้งหมดยังอยู่ใน CategoryScreen ที่เดียว
/// ไฟล์นี้แค่เลือกว่าจะวาดอันไหน ไม่ได้ไปแก้ของเดิม
class MantraTabs extends StatefulWidget {
  final SyncEngine engine;
  final Prefs prefs;
  final MineStore mine;
  final Widget Function(BuildContext) appSide;

  const MantraTabs({
    super.key,
    required this.engine,
    required this.prefs,
    required this.mine,
    required this.appSide,
  });

  @override
  State<MantraTabs> createState() => _MantraTabsState();
}

class _MantraTabsState extends State<MantraTabs> {
  late int _tab;

  @override
  void initState() {
    super.initState();
    // ค่าที่เก็บไว้อาจเพี้ยนถ้าวันหลังเพิ่มหรือลดแท็บ จึงหนีบไว้เสมอ
    _tab = widget.prefs.mantraTab.clamp(0, 1);
  }

  void _go(int i) {
    if (_tab == i) return;
    setState(() => _tab = i);
    widget.prefs.setMantraTab(i);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      // ต้องฟังทั้งสองฝั่ง — ป้ายจำนวนบนแท็บเปลี่ยนได้จากทั้งคู่
      listenable: Listenable.merge([widget.engine, widget.mine]),
      builder: (context, _) {
        final appCount = (widget.engine.catalog?.items ?? const <CatalogItem>[])
            .where((i) => !widget.engine.isHidden(i) && i.kind == 'mantra')
            .length;
        final mineCount = widget.mine.chants.length;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 4, 0, 11),
              child: Row(
                children: [
                  _tabItem(0, 'จากแอป', appCount),
                  _tabItem(1, 'ของฉัน', mineCount),
                ],
              ),
            ),
            Expanded(
              child: _tab == 0
                  ? widget.appSide(context)
                  : MineChantsScreen(store: widget.mine),
            ),
          ],
        );
      },
    );
  }

  /// หน้าตาแท็บ — ยืมภาษาเดียวกับแถบล่างของแอป
  ///
  /// ขีดทองสั้นเรืองแสงอยู่เหนือข้อความ ไม่ใช่เส้นหนาใต้ข้อความแบบ Material
  /// แอปนี้ไม่มี TabBar อยู่ที่ไหนเลย จะเอาของนอกบ้านมาใส่ไม่ได้
  Widget _tabItem(int index, String label, int count) {
    final on = _tab == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _go(index),
        child: Column(
          children: [
            Container(
              width: 22,
              height: 1,
              margin: const EdgeInsets.only(bottom: 6),
              decoration: on
                  ? BoxDecoration(
                      color: T.gold,
                      boxShadow: [
                        BoxShadow(
                            color: T.gold.withValues(alpha: 0.7),
                            blurRadius: 8),
                      ],
                    )
                  : null,
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 12.5, color: on ? T.goldLit : T.ash)),
                // ป้ายเลข 0 ดูเหมือนแอปพัง ไม่มีของก็ไม่ต้องมีป้าย
                if (count > 0) ...[
                  const SizedBox(width: 6),
                  Gilt(
                    radius: 3,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    child: Text('$count',
                        style: const TextStyle(
                            fontSize: 8,
                            color: Color(0xFF241A08),
                            fontWeight: FontWeight.w600)),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════ ฝั่งของฉัน ══════════════

/// เนื้อของแท็บ "ของฉัน"
///
/// ★ เป็นเนื้อหน้า ไม่ใช่ Scaffold ★
/// ถูกวางอยู่ในโครงหลักที่มีแถบหัวและปุ่มย้อนกลับของตัวเองแล้ว
///
/// ยังไม่เคยจัดหมวดเลย → รายการบทตรง ๆ ไม่มีชั้นกลางให้กดเกินจำเป็น
/// มีหมวดแล้ว        → การ์ดหมวด แล้วกดเข้าไปดูบทข้างใน
class MineChantsScreen extends StatelessWidget {
  final MineStore store;

  const MineChantsScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        if (store.chants.isEmpty) return _empty(context);

        final cats = store.chantCategories;
        if (cats.isEmpty) return _flat(context);
        return _byCategory(context, cats);
      },
    );
  }

  // ── ยังไม่มีบทสักบท ──
  //
  // คำเตือนเรื่องข้อมูลหายอยู่ตรงนี้ที่เดียว และตั้งใจให้อยู่ตรงนี้
  // คนที่มีบทแล้วไม่ต้องเห็นซ้ำทุกครั้งที่เปิดเข้ามา
  Widget _empty(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(30, 18, 30, 30),
      child: Column(
        children: [
          const SizedBox(height: 14),
          const Icon(Icons.edit_note, size: 54, color: T.goldDim),
          const SizedBox(height: 16),
          const Text('ยังไม่มีบทสวดของคุณ',
              style: TextStyle(
                  color: T.ivory, fontSize: 16, fontFamily: T.serif)),
          const SizedBox(height: 12),
          const Text(
            'เก็บบทที่ชอบไว้ในเครื่องได้\n'
            'พิมพ์เอง วางจากที่อื่น\n'
            'หรือคัดลอกบทที่มีอยู่มาแก้',
            textAlign: TextAlign.center,
            style: TextStyle(color: T.ash, fontSize: 13.5, height: 1.95),
          ),
          const SizedBox(height: 24),
          _newButton(context),
          const SizedBox(height: 34),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              border: Border.all(color: T.hair),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 15, color: T.ash),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'บทสวดของคุณเก็บไว้ในเครื่องนี้เท่านั้น '
                    'ถ้าลบแอปหรือเปลี่ยนเครื่อง บทเหล่านี้จะหายไปด้วย',
                    style: TextStyle(color: T.ash, fontSize: 11.5, height: 1.75),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// ไม่มีหมวดเลย — รายการบทล้วน
  Widget _flat(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 28),
      children: [
        Align(alignment: Alignment.centerRight, child: _newButton(context)),
        const SectionLabel('บทที่คุณเขียนเอง'),
        for (final c in store.chants) ...[
          _chantRow(context, c),
          if (c != store.chants.last) const Divider(color: T.hair, height: 1),
        ],
      ],
    );
  }

  /// มีหมวดแล้ว — การ์ดหมวด แล้วค่อยเข้าไปดูบท
  ///
  /// ★ กลุ่มที่ยังไม่ได้จัดหมวดอยู่ล่างสุดเสมอ ★
  /// ไม่เรียงปนกับหมวดที่ผู้ใช้ตั้งชื่อเอง เพราะมันไม่ใช่หมวด
  /// เป็นที่พักของบทที่ยังไม่ได้จัดเข้าหมวดไหน
  Widget _byCategory(BuildContext context, List<String> cats) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 28),
      children: [
        Align(alignment: Alignment.centerRight, child: _newButton(context)),
        const SectionLabel('หมวดของคุณ'),
        for (final name in cats)
          _categoryCard(
            context,
            name: name,
            count: store.chantsIn(name).length,
            glyph: '✎',
          ),
        if (store.hasUnfiled)
          _categoryCard(
            context,
            name: '',
            count: store.chantsIn('').length,
            glyph: '▪',
          ),
      ],
    );
  }

  /// การ์ดหมวดของผู้ใช้
  ///
  /// ★ เตี้ยกว่าการ์ดหมวดของเซิร์ฟ และไม่มีรูป ★
  /// ของผู้ใช้ไม่มีภาพประกอบ จึงไม่ต้องเผื่อที่ให้รูป
  /// ใช้กรอบทองซ้อนในสีเดียวกับหน้าคัมภีร์ เพื่อให้อยู่ในภาษาเดียวกัน
  Widget _categoryCard(
    BuildContext context, {
    required String name,
    required int count,
    required String glyph,
  }) {
    final label = name.isEmpty ? 'ไม่ได้จัดหมวด' : name;

    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => MineCategoryScreen(store: store, category: name),
        )),
        child: SizedBox(
          height: 74,
          child: Stack(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: T.shrine,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const SizedBox.expand(),
              ),
              Padding(
                padding: const EdgeInsets.all(4),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0x47C69E56)),
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Text(glyph,
                        style: const TextStyle(
                            fontSize: 17,
                            color: T.goldDim,
                            fontFamily: T.serif)),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontFamily: T.serif,
                                  fontSize: 16,
                                  color: Color(0xFFF8E3AE))),
                          const SizedBox(height: 3),
                          Text('$count บท',
                              style: const TextStyle(
                                  fontSize: 10.5, color: Color(0xA6C8A87A))),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right,
                        size: 18, color: T.goldDim),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _newButton(BuildContext context, {String? category}) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: OutlinedButton.icon(
        onPressed: () => openEditor(context, store, seedCategory: category),
        icon: const Icon(Icons.add, size: 17),
        label: const Text('เขียนบทใหม่'),
        style: OutlinedButton.styleFrom(
          foregroundColor: T.gold,
          side: const BorderSide(color: T.hairLit),
          textStyle: const TextStyle(fontSize: 13),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
      ),
    );
  }

  Widget _chantRow(BuildContext context, MineChant c) =>
      chantRow(context, store, c);
}

// ══════════════ บทในหมวดหนึ่ง ══════════════

class MineCategoryScreen extends StatelessWidget {
  final MineStore store;

  /// ค่าว่าง = กลุ่มที่ยังไม่ได้จัดหมวด
  final String category;

  const MineCategoryScreen({
    super.key,
    required this.store,
    required this.category,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final items = store.chantsIn(category);
        final label = category.isEmpty ? 'ไม่ได้จัดหมวด' : category;

        // ── หมวดว่างแล้วถอยออกเอง ──
        //
        // ผู้ใช้ย้ายบทสุดท้ายออกจากหมวดนี้ หมวดก็ไม่มีอยู่แล้ว
        // ปล่อยให้ค้างอยู่หน้าว่างจะดูเหมือนแอปค้าง
        if (items.isEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted && Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }
          });
        }

        return Scaffold(
          backgroundColor: T.voidBg,
          appBar: _bar(
            context,
            label,
            actions: [
              TextButton.icon(
                onPressed: () => openEditor(context, store,
                    seedCategory: category.isEmpty ? null : category),
                icon: const Icon(Icons.add, size: 17, color: T.gold),
                label: const Text('ใหม่',
                    style: TextStyle(color: T.gold, fontSize: 13.5)),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
            children: [
              SectionLabel('${items.length} บทในหมวดนี้'),
              for (final c in items) ...[
                chantRow(context, store, c),
                if (c != items.last) const Divider(color: T.hair, height: 1),
              ],
            ],
          ),
        );
      },
    );
  }
}

// ══════════════ แถวบทหนึ่งบท ══════════════

/// ใช้ร่วมกันทั้งรายการรวมและรายการในหมวด
Widget chantRow(BuildContext context, MineStore store, MineChant c) {
  return InkWell(
    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MineChantReader(store: store, id: c.id),
    )),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.title,
                    style: const TextStyle(
                        color: T.ivory, fontSize: 15, fontFamily: T.serif)),
                const SizedBox(height: 5),
                Text(
                  '${_when(c)} · ${c.verses} วรรค'
                  '${c.fromRef != null ? " · คัดจากบทในแอป" : ""}',
                  style: const TextStyle(color: T.ash, fontSize: 11),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert, color: T.goldDim, size: 20),
            onPressed: () => _menu(context, store, c),
          ),
        ],
      ),
    ),
  );
}

/// วันที่แบบคนอ่าน — วันนี้บอกว่าวันนี้ ไม่ต้องให้ไปคิดเอง
String _when(MineChant c) {
  final d = c.updatedAt;
  final now = DateTime.now();
  final same = d.year == now.year && d.month == now.month && d.day == now.day;
  if (same) return 'แก้ไขวันนี้';
  const months = [
    'ม.ค.', 'ก.พ.', 'มี.ค.', 'เม.ย.', 'พ.ค.', 'มิ.ย.',
    'ก.ค.', 'ส.ค.', 'ก.ย.', 'ต.ค.', 'พ.ย.', 'ธ.ค.',
  ];
  return '${d.day} ${months[d.month - 1]} ${(d.year + 543) % 100}';
}

void _menu(BuildContext context, MineStore store, MineChant c) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: T.panel,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.edit_outlined, color: T.gold),
            title: const Text('แก้ไข', style: TextStyle(color: T.ivory)),
            subtitle: Text(
              c.category.isEmpty
                  ? 'เปลี่ยนเนื้อหา หรือจัดเข้าหมวด'
                  : 'อยู่ในหมวด "${c.category}"',
              style: const TextStyle(color: T.ash, fontSize: 11.5),
            ),
            onTap: () {
              Navigator.of(sheet).pop();
              openEditor(context, store, id: c.id);
            },
          ),
          ListTile(
            leading: const Icon(Icons.copy_outlined, color: T.gold),
            title: const Text('ทำซ้ำ', style: TextStyle(color: T.ivory)),
            onTap: () async {
              Navigator.of(sheet).pop();
              await store.duplicateChant(c.id);
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: T.ember),
            title: const Text('ลบ', style: TextStyle(color: T.ember)),
            onTap: () {
              Navigator.of(sheet).pop();
              _confirmDelete(context, store, c);
            },
          ),
        ],
      ),
    ),
  );
}

/// ถามก่อนลบเสมอ — ลบแล้วเอาคืนไม่ได้
void _confirmDelete(BuildContext context, MineStore store, MineChant c) {
  showDialog<void>(
    context: context,
    builder: (dlg) => AlertDialog(
      backgroundColor: T.panel,
      title: const Text('ลบบทนี้', style: TextStyle(color: T.ivory)),
      content: Text(
        '"${c.title}" จะถูกลบออกจากเครื่อง และเอากลับคืนไม่ได้\n\n'
        'ถ้ากิจกรรมของคุณอ้างถึงบทนี้อยู่ ขั้นตอนนั้นจะถูกตัดออกด้วย',
        style: const TextStyle(color: T.ash, height: 1.8),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dlg).pop(),
          child: const Text('ยกเลิก', style: TextStyle(color: T.ash)),
        ),
        TextButton(
          onPressed: () async {
            Navigator.of(dlg).pop();
            await store.deleteChant(c.id);
          },
          child: const Text('ลบ', style: TextStyle(color: T.ember)),
        ),
      ],
    ),
  );
}

void openEditor(
  BuildContext context,
  MineStore store, {
  String? id,
  String? seedCategory,
}) {
  Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => MineChantEditor(
      store: store,
      id: id,
      seedCategory: seedCategory,
    ),
  ));
}

// ══════════════ หน้าอ่าน ══════════════

/// อ่านบทของตัวเอง
///
/// เรียบกว่าหน้าอ่านของเซิร์ฟโดยตั้งใจ — ไม่มีพื้นกระดาษใบลาน
/// เพราะหน้าพวกนั้นอยู่ใน scripture_paper.dart ซึ่งห้ามแตะ
class MineChantReader extends StatefulWidget {
  final MineStore store;
  final String id;

  const MineChantReader({super.key, required this.store, required this.id});

  @override
  State<MineChantReader> createState() => _MineChantReaderState();
}

class _MineChantReaderState extends State<MineChantReader> {
  List<String> _verses = const [];
  String? _tr;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final body = await widget.store.readChant(widget.id);
    if (!mounted) return;
    setState(() {
      _verses = body.text
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      _tr = body.translation;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.store.chantById(widget.id);
    return Scaffold(
      backgroundColor: T.voidBg,
      appBar: _bar(
        context,
        c?.title ?? 'บทของฉัน',
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined, color: T.gold, size: 20),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) =>
                    MineChantEditor(store: widget.store, id: widget.id),
              ));
              await _load();
            },
          ),
        ],
      ),
      body: _loading
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 60),
              children: [
                if (c != null && c.category.isNotEmpty) ...[
                  Text('หมวด ${c.category}',
                      style: const TextStyle(color: T.goldDim, fontSize: 12)),
                  const SizedBox(height: 16),
                ],
                for (final v in _verses)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Text(v,
                        style: const TextStyle(
                            color: T.ivory,
                            fontSize: 21,
                            height: 1.95,
                            fontFamily: T.serif)),
                  ),
                if (_tr != null) ...[
                  const Divider(color: T.hair, height: 44),
                  const Text('คำแปล',
                      style: TextStyle(color: T.goldDim, fontSize: 13)),
                  const SizedBox(height: 12),
                  Text(_tr!,
                      style: const TextStyle(
                          color: T.ash, fontSize: 16, height: 1.95)),
                ],
              ],
            ),
    );
  }
}

// ══════════════ ส่วนที่ใช้ร่วมกัน ══════════════

PreferredSizeWidget _bar(BuildContext context, String title,
    {List<Widget>? actions}) {
  return AppBar(
    backgroundColor: T.voidBg,
    elevation: 0,
    iconTheme: const IconThemeData(color: T.gold),
    title: Text(title,
        style: const TextStyle(
            color: T.ivory, fontSize: 17, fontFamily: T.serif)),
    actions: actions,
  );
}
