// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/scripture.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  หน้าอ่านคาถา — ตัวหนังสือล้วน ไม่มีเสียง ไม่มีคาราโอเกะ
//
//  ★ ทำไมต้องมีหน้านี้ ★
//
//  เดิมบทในหมวดคลังบทสวดและคาถาถูกส่งเข้า PlayerScreen ซึ่งอ่านไฟล์
//  ด้วย KaraokeDoc อย่างเดียว ไฟล์ของคาถาเป็นข้อความล้วนไม่มี lines
//  ผู้ใช้จึงเห็นข้อความว่า "บทนี้ยังไม่มีคาราโอเกะ" แทนเนื้อบท
//
//  ★ โครงหน้ายืมมาจากหมวดกิจกรรมทั้งดุ้น ★
//  กระดาษใบลาน การม้วนหน้า แถบล่าง แผ่นปิดท้าย เหมือนกันหมด
//  ตัดออกเฉพาะของที่คาถาไม่มี — จังหวะพิธี ดวงตรานับถอยหลัง ตัวจับเวลา
//  เหลือการพลิกหน้าอย่างเดียว ไม่มีอะไรไล่หลังผู้ใช้
//
//  ★ ห้ามแตะ scripture_paper.dart และ scripture_roll.dart ★
//  ไฟล์นี้แค่ import แล้วเรียกใช้ เหมือนที่ routine.dart ทำ
//
//  ── กติกาการแบ่งหน้า (สัญญากับฝั่งเซิร์ฟ) ──
//    \n\n  ขึ้นแผ่นใหม่
//    \n    ขึ้นบรรทัดใหม่ในแผ่นเดิม
//    text กับ translation มีจำนวนบรรทัดเท่ากันเสมอ
//    บรรทัดที่ n ของ translation คือคำแปลของบรรทัดที่ n ของ text
//    romanization เป็นก้อนเดียวของทั้งบท ★ ห้ามจับคู่รายบรรทัด ★
// ═══════════════════════════════════════════════════════════════

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';

import '../models.dart';
import '../prefs.dart';
import '../save_button.dart';
import '../scripture_paper.dart';
import '../scripture_roll.dart';
import '../sync.dart';
import '../theme.dart';

/// หนึ่งบรรทัดพร้อมคำแปลของบรรทัดนั้น
class _Line {
  final String text;
  final String? tr;
  const _Line(this.text, this.tr);
}

/// เนื้อหาทั้งบทที่แบ่งเป็นแผ่นแล้ว
class _Doc {
  final List<List<_Line>> sheets;
  final String? romanization;

  const _Doc(this.sheets, this.romanization);

  int get length => sheets.length;

  bool get hasTranslation =>
      sheets.any((s) => s.any((l) => l.tr != null));

  bool get hasRomanization =>
      romanization != null && romanization!.trim().isNotEmpty;
}

class ScriptureScreen extends StatefulWidget {
  final SyncEngine engine;
  final CatalogItem item;
  final Prefs prefs;

  const ScriptureScreen({
    super.key,
    required this.engine,
    required this.item,
    required this.prefs,
  });

  @override
  State<ScriptureScreen> createState() => _ScriptureScreenState();
}

class _ScriptureScreenState extends State<ScriptureScreen>
    with SingleTickerProviderStateMixin {
  final _roll = GlobalKey<ScriptureRollState>();

  _Doc? _doc;
  String? _error;
  int _page = 0;

  bool _showTranslation = true;
  bool _showRoman = false;

  /// เต้นช้า ๆ ของดวงตราปุ่มกลับในแผ่นปิดท้าย
  /// ★ เป็นอนิเมชันเดียวที่เหลือในหน้านี้ ★
  late final AnimationController _pulse;

  bool _waiting = false;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
    _start();
  }

  @override
  void dispose() {
    widget.engine.removeListener(_onEngine);
    _pulse.dispose();
    super.dispose();
  }

  // ══════════════ อ่านไฟล์ ══════════════

  /// ยังไม่ได้โหลดก็ดันขึ้นหัวคิวแล้วรอ ไม่ใช่ขึ้น error ให้ผู้ใช้ไปหาทางเอง
  void _start() {
    final store = widget.engine.store;
    if (store.entries[widget.item.id] == null) {
      setState(() => _waiting = true);
      widget.engine.requestNow(widget.item.id);
      widget.engine.addListener(_onEngine);
      return;
    }
    _load();
  }

  void _onEngine() {
    if (!mounted) return;
    if (widget.engine.store.entries[widget.item.id] == null) return;
    widget.engine.removeListener(_onEngine);
    setState(() => _waiting = false);
    _load();
  }

  Future<void> _load() async {
    try {
      final store = widget.engine.store;
      final local = store.entries[widget.item.id];
      if (local == null) {
        setState(() => _error = 'ยังไม่ได้ดาวน์โหลดบทนี้');
        return;
      }

      final f = store.dataFile(local.dataFile);
      final raw = jsonDecode(await File(f.path).readAsString());
      if (raw is! Map) {
        setState(() => _error = 'ไฟล์เนื้อหาของบทนี้อ่านไม่ได้');
        return;
      }
      final m = raw.cast<String, dynamic>();

      final doc = _parse(
        text: (m['text'] as String? ?? ''),
        translation: (m['translation'] as String? ?? ''),
        romanization: m['romanization'] as String?,
      );

      if (!mounted) return;
      if (doc.sheets.isEmpty) {
        setState(() => _error = 'บทนี้ยังไม่มีเนื้อหา');
        return;
      }
      setState(() {
        _doc = doc;
        // ไม่มีคำแปลก็ไม่ต้องเปิดค้างไว้ ปุ่มจะไม่โผล่อยู่แล้ว
        _showTranslation = doc.hasTranslation;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'เปิดบทนี้ไม่ได้\n$e');
    }
  }

  /// แบ่งข้อความเป็นแผ่น และจับคู่คำแปลรายบรรทัด
  ///
  /// ★ จับคู่ด้วยหมายเลขบรรทัดของทั้งบท ไม่ใช่ของแต่ละแผ่น ★
  /// บรรทัดว่างที่เป็นตัวแบ่งหน้าก็นับเป็นบรรทัดด้วยทั้งสองฝั่ง
  /// ตัวเลขจึงตรงกันเสมอตามที่ฝั่งเซิร์ฟรับประกันไว้
  _Doc _parse({
    required String text,
    required String translation,
    String? romanization,
  }) {
    final src = text.split('\n');
    final tr = translation.split('\n');

    final sheets = <List<_Line>>[];
    var cur = <_Line>[];

    for (var i = 0; i < src.length; i++) {
      final line = src[i].trim();

      // บรรทัดว่าง = จบแผ่น
      if (line.isEmpty) {
        if (cur.isNotEmpty) {
          sheets.add(cur);
          cur = <_Line>[];
        }
        continue;
      }

      final t = i < tr.length ? tr[i].trim() : '';
      cur.add(_Line(line, t.isEmpty ? null : t));
    }
    if (cur.isNotEmpty) sheets.add(cur);

    return _Doc(sheets, romanization);
  }

  // ══════════════ หน้าจอ ══════════════

  /// หมายเลขแผ่นสุดท้าย — รวมแผ่นปิดท้ายที่แอปสร้างเอง
  ///
  /// นับเป็นแผ่นจริงเหมือนที่หมวดกิจกรรมทำ ไม่งั้นม้วนแล้วเลขไม่ขยับ
  /// จะดูเหมือนแอปค้าง
  int get _lastIndex => _doc?.length ?? 0;

  @override
  Widget build(BuildContext context) {
    final doc = _doc;

    return Scaffold(
      backgroundColor: T.voidBg,
      appBar: AppBar(
        backgroundColor: T.shrine,
        elevation: 0,
        iconTheme: const IconThemeData(color: T.goldDim),
        title: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).maybePop(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: T.serif, fontSize: 15)),
              if (doc != null)
                Text('หน้า ${_page + 1} จาก ${doc.length + 1}',
                    style: const TextStyle(fontSize: 10, color: T.ash)),
            ],
          ),
        ),
        actions: [
          SaveButton(prefs: widget.prefs, itemId: widget.item.id, size: 18),

          // ★ ปุ่มที่กดแล้วไม่เกิดอะไรคือปุ่มเสีย ★
          // ไม่มีคำแปลก็ไม่ต้องมีปุ่ม ไม่มีคำอ่านก็ไม่ต้องมีปุ่ม
          if (doc != null && doc.hasTranslation)
            IconButton(
              tooltip: _showTranslation ? 'ซ่อนคำแปล' : 'แสดงคำแปล',
              onPressed: () =>
                  setState(() => _showTranslation = !_showTranslation),
              icon: Icon(Icons.translate,
                  size: 18, color: _showTranslation ? T.gold : T.ash),
            ),
          if (doc != null && doc.hasRomanization)
            IconButton(
              tooltip: _showRoman ? 'ซ่อนคำอ่าน' : 'แสดงคำอ่าน',
              onPressed: () => setState(() => _showRoman = !_showRoman),
              icon: Icon(Icons.record_voice_over_outlined,
                  size: 18, color: _showRoman ? T.gold : T.ash),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: _body(doc),
    );
  }

  Widget _body(_Doc? doc) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(_error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: T.ember, fontSize: 13)),
        ),
      );
    }

    if (_waiting) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: T.goldDim, strokeWidth: 2),
            SizedBox(height: 16),
            Text('กำลังโหลดบทนี้',
                style: TextStyle(color: T.ash, fontSize: 13)),
          ],
        ),
      );
    }

    if (doc == null) {
      return const Center(
        child: CircularProgressIndicator(color: T.goldDim, strokeWidth: 2),
      );
    }

    return Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ScriptureRoll(
                key: _roll,
                radius: 42,
                reduceMotion: MediaQuery.of(context).disableAnimations,
                current: _sheet(doc, _page),
                next: _page < _lastIndex
                    ? _sheet(doc, _page + 1)
                    : const ColoredBox(color: T.voidBg),
                onOpened: () {
                  if (_page < _lastIndex) setState(() => _page++);
                },
              ),
              // แผ่นสุดท้ายไม่มีหูจับ เพราะไม่มีแผ่นถัดไปให้ม้วนไปแล้ว
              if (_page < _lastIndex) _pullTab(),
            ],
          ),
        ),
        _footer(doc),
      ],
    );
  }

  // ══════════════ แผ่น ══════════════

  Widget _sheet(_Doc doc, int index) {
    if (index >= doc.length) return _finalSheet(doc, index);

    final lines = doc.sheets[index];
    final last = index == doc.length - 1;

    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: ScripturePaper(seed: index, age: 1.0),
            size: Size.infinite,
          ),
          _sheetHead(index, last ? null : null),
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 78, 34, 30),
            child: _textView(doc, lines, last),
          ),
        ],
      ),
    );
  }

  /// หัวแผ่น — เลขไทยอย่างเดียว
  ///
  /// ไม่มีแถวบอกชนิดเหมือนหมวดกิจกรรม เพราะที่นี่มีชนิดเดียว
  /// บอกไปก็ไม่ได้ช่วยให้ผู้ใช้ตัดสินใจอะไรต่าง
  Widget _sheetHead(int index, String? tag) {
    return Positioned(
      top: 24,
      left: 0,
      right: 0,
      child: Column(
        children: [
          Text('๛ แผ่น ${_thai(index + 1)} ๛',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 11, color: Color(0xB3967846), letterSpacing: 1)),
          if (tag != null) ...[
            const SizedBox(height: 5),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check, size: 11, color: Color(0x8FB08A4E)),
                const SizedBox(width: 5),
                Text(tag,
                    style: const TextStyle(
                        fontSize: 10,
                        letterSpacing: 2,
                        color: Color(0x8FB08A4E))),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _textView(_Doc doc, List<_Line> lines, bool last) {
    return RawScrollbar(
      thumbColor: const Color(0x8CC69E56),
      trackColor: const Color(0x12C69E56),
      trackVisibility: true,
      thickness: 3,
      radius: const Radius.circular(2),
      child: LayoutBuilder(
        builder: (context, box) {
          // ── หาขนาดตัวอักษรที่พอดีความกว้างแผ่น ──
          //
          // ประมาณจากบรรทัดที่ยาวที่สุด ตัวไทยกว้างราว 0.52 เท่าของขนาดฟอนต์
          // เป็นการกะ ไม่ใช่การวัดจริง แต่พอสำหรับกันบรรทัดล้นขอบ
          // หนีบไว้ไม่ให้เล็กจนอ่านไม่ออกและไม่ให้ใหญ่จนดูเป็นป้ายประกาศ
          var longest = 0;
          for (final l in lines) {
            if (l.text.length > longest) longest = l.text.length;
          }
          final fs = longest == 0
              ? 22.0
              : (box.maxWidth / (longest * 0.52)).clamp(15.0, 26.0);

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final l in lines) ...[
                  Text(
                    l.text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: T.serif,
                      fontSize: fs,
                      height: 1.55,
                      color: const Color(0xFFF4E6C4),
                      shadows: const [
                        Shadow(
                            color: Color(0x8C0C0600),
                            blurRadius: 6,
                            offset: Offset(0, 2)),
                      ],
                    ),
                  ),
                  if (_showTranslation && l.tr != null) ...[
                    const SizedBox(height: 5),
                    Text(
                      l.tr!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 11.5,
                          height: 1.5,
                          color: Color(0x9EBA9E70)),
                    ),
                  ],
                  SizedBox(height: l.tr != null && _showTranslation ? 20 : 10),
                ],

                // ── คำอ่าน ──
                //
                // ★ ก้อนเดียวของทั้งบท ห้ามจับคู่รายบรรทัด ★
                // ฝั่งเซิร์ฟย้ำไว้ว่าคีย์นี้ไม่ได้แบ่งบรรทัดคู่กับ text
                // เอาไปจับคู่จะเพี้ยนทั้งบท
                //
                // วางไว้แผ่นสุดท้ายแผ่นเดียว เพราะเป็นของทั้งบท ไม่ใช่ของแผ่นนี้
                if (last && _showRoman && doc.hasRomanization) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                        width: 30, height: 1, color: const Color(0x4D9A8B6E)),
                  ),
                  const SizedBox(height: 14),
                  const Text('คำอ่าน',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 9.5,
                          letterSpacing: 1.6,
                          color: Color(0x8FB08A4E))),
                  const SizedBox(height: 8),
                  Text(
                    doc.romanization!.trim(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 12, height: 1.7, color: Color(0xB3C8AE82)),
                  ),
                ],

                // ── เส้นปิดท้าย ── มีเฉพาะแผ่นสุดท้ายของเนื้อหา
                if (last) ...[
                  const SizedBox(height: 36),
                  _rule(),
                  const SizedBox(height: 7),
                  const Center(
                    child: Text('จบบท',
                        style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 2,
                            color: Color(0x8CB08A4E))),
                  ),
                ],
                const SizedBox(height: 10),
              ],
            ),
          );
        },
      ),
    );
  }

  /// แผ่นปิดท้าย — แอปสร้างเอง ไม่ได้มาจากเซิร์ฟ
  ///
  /// เหมือนแผ่นปิดพิธีของหมวดกิจกรรมทุกอย่าง ต่างแค่คำ
  /// ต้องมีเพราะม้วนแผ่นสุดท้ายจบแล้วถ้าไม่มีอะไรรออยู่
  /// ผู้ใช้จะค้างอยู่กับหน้าเดิมโดยไม่รู้ว่าจบแล้วหรือแอปพัง
  Widget _finalSheet(_Doc doc, int index) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: ScripturePaper(seed: index, age: 1.0),
            size: Size.infinite,
          ),
          _sheetHead(index, 'จบบท'),
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 78, 34, 30),
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'สาธุ',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: T.serif,
                        fontSize: 40,
                        height: 1.2,
                        color: Color(0xFFF8E3AE),
                        shadows: [
                          Shadow(
                              color: Color(0xD90C0600),
                              blurRadius: 12,
                              offset: Offset(0, 3)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 9),
                    const Text(
                      'ขอบุญกุศลจงสำเร็จ',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 13,
                          height: 1.7,
                          color: Color(0xD9CEB07C)),
                    ),
                    const SizedBox(height: 20),
                    _returnButton(),
                    const SizedBox(height: 26),
                    _rule(),
                    const SizedBox(height: 6),
                    const Text('จบบท',
                        style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 2,
                            color: Color(0x8CB08A4E))),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// ปุ่มกลับไปเลือกบทอื่น
  ///
  /// เต้นช้า ๆ บอกว่าแตะได้ ลายกนกสี่ทิศบอกว่านี่คือทางออก
  Widget _returnButton() {
    return GestureDetector(
      onTap: () => Navigator.of(context).maybePop(),
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) => Transform.scale(
          scale: 1 + 0.02 * sin(_pulse.value * pi),
          child: child,
        ),
        child: SizedBox(
          width: 180,
          height: 180,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                  size: const Size(180, 180), painter: const _ReturnSeal()),
              ClipOval(
                child: Container(
                  width: 136,
                  height: 136,
                  color: const Color(0x80140D06),
                  alignment: Alignment.center,
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.arrow_back_rounded,
                          size: 40, color: Color(0xFFE8C173)),
                      SizedBox(height: 8),
                      Text('เลือกบทอื่น',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 13.5,
                              height: 1.35,
                              color: Color(0xFFF0D89A))),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// เส้นไล่เฉดสองข้างคั่นด้วย ๛ — เส้นเดียวกับที่ปิดท้ายบทในหมวดกิจกรรม
  Widget _rule() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 80,
          height: 1,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
                colors: [Color(0x00C69E56), Color(0xB3C69E56)]),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 9),
          child: Text('๛',
              style: TextStyle(fontSize: 12, color: Color(0xCCC69E56))),
        ),
        Container(
          width: 80,
          height: 1,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
                colors: [Color(0xB3C69E56), Color(0x00C69E56)]),
          ),
        ),
      ],
    );
  }

  /// เลขไทย — คัมภีร์ไม่ใช้เลขอารบิก
  String _thai(int n) {
    const d = ['๐', '๑', '๒', '๓', '๔', '๕', '๖', '๗', '๘', '๙'];
    return n.toString().split('').map((c) => d[int.parse(c)]).join();
  }

  // ══════════════ หูจับและแถบล่าง ══════════════

  /// หูจับขอบขวา — แตะเพื่อม้วน หรือลากเอง
  ///
  /// ★ ไม่มีการเรืองแสง ★ เพราะหน้านี้ไม่มีตัวจับเวลา
  /// ไม่มีอะไร "พร้อมแล้ว" ให้บอก ผู้ใช้อ่านจบเมื่อไหร่ก็ม้วนเอง
  Widget _pullTab() {
    return Positioned(
      right: 0,
      top: 0,
      bottom: 0,
      width: 40,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _roll.currentState?.open(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_page == 0) ...[
              _vertical('แตะเพื่อเปิด'),
              const SizedBox(height: 12),
            ],
            Container(
              width: 24,
              height: 70,
              decoration: const BoxDecoration(
                color: Color(0xEF180F07),
                borderRadius:
                    BorderRadius.horizontal(left: Radius.circular(12)),
                border: Border(
                  top: BorderSide(color: Color(0x8CC69E56)),
                  left: BorderSide(color: Color(0x8CC69E56)),
                  bottom: BorderSide(color: Color(0x8CC69E56)),
                ),
                boxShadow: [
                  BoxShadow(
                      color: Color(0x73000000),
                      blurRadius: 10,
                      offset: Offset(-3, 0)),
                ],
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _Grip(9),
                  SizedBox(height: 5),
                  _Grip(13),
                  Icon(Icons.chevron_left, size: 16, color: Color(0xFFD8B268)),
                  _Grip(13),
                  SizedBox(height: 5),
                  _Grip(9),
                ],
              ),
            ),
            if (_page == 0) ...[
              const SizedBox(height: 12),
              _vertical('หรือลากไปทางซ้าย'),
            ],
          ],
        ),
      ),
    );
  }

  Widget _vertical(String text) {
    return RotatedBox(
      quarterTurns: 1,
      child: Text(text,
          style: const TextStyle(
              fontSize: 9, letterSpacing: 1.4, color: Color(0x8CB08A4E))),
    );
  }

  Widget _footer(_Doc doc) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
      decoration: const BoxDecoration(
        color: T.shrine,
        border: Border(top: BorderSide(color: T.hair)),
      ),
      child: Row(
        children: [
          _navButton(Icons.chevron_left, _page > 0, () => _go(_page - 1)),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // ทุกแผ่นเป็นชนิดเดียวกันหมด จึงใช้วงกลมเหมือนกันทุกอัน
                  // ไม่ต้องแยกรูปทรงเหมือนหมวดกิจกรรมที่มีสองชนิด
                  for (var i = 0; i < doc.length; i++) _mark(i),
                  _endMark(doc),
                ],
              ),
            ),
          ),
          _navButton(Icons.chevron_right, _page < _lastIndex,
              () => _roll.currentState?.open()),
        ],
      ),
    );
  }

  Widget _mark(int i) {
    final here = i == _page;
    final passed = i < _page;
    final color = here
        ? T.gold
        : (passed
            ? T.gold.withValues(alpha: 0.45)
            : T.goldDeep.withValues(alpha: 0.45));

    return GestureDetector(
      onTap: () => _go(i),
      child: Container(
        // เป้าแตะกว้างกว่าที่เห็น นิ้วไม่ต้องเล็ง
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 9),
        child: Container(
          width: here ? 9 : 7,
          height: here ? 9 : 7,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: here ? color : Colors.transparent,
            border: Border.all(color: color, width: 1.4),
          ),
        ),
      ),
    );
  }

  Widget _endMark(_Doc doc) {
    final here = _page == doc.length;
    final color = here ? T.gold : T.goldDeep.withValues(alpha: 0.45);
    return GestureDetector(
      onTap: () => _go(doc.length),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
        child: Icon(Icons.check, size: here ? 12 : 10, color: color),
      ),
    );
  }

  Widget _navButton(IconData icon, bool enabled, VoidCallback onTap) {
    return IconButton(
      onPressed: enabled ? onTap : null,
      icon: Icon(icon,
          size: 26,
          color: enabled ? T.goldDim : T.goldDeep.withValues(alpha: 0.35)),
    );
  }

  /// กระโดดข้ามแผ่น — ไม่มีอนิเมชันม้วนเพราะข้ามหลายแผ่นทีเดียว
  void _go(int i) {
    if (i == _page) return;
    setState(() => _page = i.clamp(0, _lastIndex));
  }
}

// ══════════════ ชิ้นส่วนวาดเอง ══════════════

/// ขีดบนหูจับ
///
/// ของหมวดกิจกรรมเป็นคลาสส่วนตัวในไฟล์นั้น เรียกข้ามไฟล์ไม่ได้
/// จึงมีคู่แฝดอยู่ที่นี่ — ★ แก้ที่หนึ่งต้องแก้อีกที่ด้วย ★
class _Grip extends StatelessWidget {
  final double width;
  const _Grip(this.width);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 1,
      margin: const EdgeInsets.symmetric(vertical: 1.5),
      color: const Color(0x73C69E56),
    );
  }
}

/// ดวงตราปุ่มกลับ — วงสามชั้นกับลายกนกสี่ทิศ
///
/// คู่แฝดของ _ReturnSeal ในหมวดกิจกรรมด้วยเหตุผลเดียวกับ _Grip
class _ReturnSeal extends CustomPainter {
  const _ReturnSeal();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;

    canvas.drawCircle(
        c,
        r - 4,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x47C69E56));
    canvas.drawCircle(
        c,
        r - 10,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0x9ED6B474));
    canvas.drawCircle(
        c,
        r - 17,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x33C69E56));

    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x8CD6B474);

    for (var i = 0; i < 4; i++) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(i * pi / 2);
      canvas.translate(0, -(r - 6));

      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(13, 1, 20, 7, 21, 20)
          ..cubicTo(16, 10, 8, 6, 0, 5)
          ..close(),
        ink,
      );
      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(-13, 1, -20, 7, -21, 20)
          ..cubicTo(-16, 10, -8, 6, 0, 5)
          ..close(),
        ink,
      );

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ReturnSeal old) => false;
}
