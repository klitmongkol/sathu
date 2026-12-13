// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/routine.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  กิจกรรมทางศาสนา — อ่านเหมือนหนังสือสวดมนต์เล่มจริง
//
//    ปัดจากขวาไปซ้าย   หน้าถัดไป
//    ปัดกลับทาง        ย้อนหน้า
//    เลื่อนขึ้นลง       อ่านเนื้อบทในหน้านั้น
//
//  หลักที่ยึด
//    · ผู้ใช้คุมจังหวะเอง ไม่มีอะไรบังคับให้ทำก่อนไปต่อ
//      พิธีจริงช้าเร็วต่างกันตามแต่ละวัด แอปไม่ควรมาขวาง
//    · ไม่เล่นเสียงอัตโนมัติ เพราะพิธีจริงคนสวดพร้อมกันเป็นกลุ่ม
//      เสียงจากเครื่องเดียวจะรบกวนทุกคน
//    · หน้าจังหวะพิธีไม่มีปุ่มให้กด มีแต่ข้อความบอกว่าให้ทำอะไร
// ═══════════════════════════════════════════════════════════════

import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../karaoke.dart';
import '../models.dart';
import '../prefs.dart';
import '../routine.dart';
import '../scripture_paper.dart';
import '../scripture_roll.dart';
import '../save_button.dart';
import '../sync.dart';
import '../text_doc.dart';
import '../theme.dart';

class RoutineScreen extends StatefulWidget {
  final SyncEngine engine;
  final CatalogItem item;

  /// ใช้กับปุ่มบันทึก — เนื้อหาทุกชนิดบันทึกได้เหมือนกันหมด
  final Prefs prefs;

  const RoutineScreen({
    super.key,
    required this.engine,
    required this.item,
    required this.prefs,
  });

  @override
  State<RoutineScreen> createState() => _RoutineScreenState();
}

class _RoutineScreenState extends State<RoutineScreen>
    with TickerProviderStateMixin {
  RoutineDoc? _doc;
  String? _error;
  int _page = 0;

  /// ตัวควบคุมการม้วน — ใช้สั่งเปิดจากหูจับ
  final _roll = GlobalKey<ScriptureRollState>();

  /// จังหวะเต้นของวงกลม — บอกว่ากดได้โดยไม่ต้องมีคำว่า "กด"
  /// ช้าพอที่จะไม่รบกวนสมาธิ ราวหนึ่งรอบต่อสามวินาที
  ///
  /// ★ สร้างใน initState ห้ามใช้ late final ที่สร้างตอนถูกเรียก ★
  ///
  /// late final จะสร้างตอนใช้ครั้งแรก ถ้าครั้งแรกคือตอน dispose
  /// (เข้าหน้าแล้วออกก่อนที่วงกลมจะเคยแสดง) จะไปหา ancestor
  /// ของ widget ที่ตายไปแล้ว แล้วโยน error ทันที
  late final AnimationController _pulse;

  /// นับถอยหลังของจังหวะพิธี — สร้างใหม่ทุกครั้งที่เปลี่ยนแผ่น
  AnimationController? _countdown;

  /// หมดเวลาแล้วหรือยัง — ใช้ทำให้หูจับเรืองแสง
  bool _timeUp = false;

  /// แสดงคำแปลใต้บทสวดหรือไม่
  ///
  /// เปิดไว้เป็นค่าตั้งต้นเพราะคำแปลจางมากอยู่แล้ว ไม่รบกวนการสวด
  /// แต่บางคนอยากได้จอสะอาดล้วน ๆ จึงปิดได้
  bool _showTranslation = true;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat(reverse: true);
    _load();
  }

  /// ตั้งนาฬิกาใหม่ตามแผ่นที่เปิดอยู่
  ///
  /// แผ่นบทสวดไม่มีนาฬิกา เพราะสวดช้าเร็วต่างกันตามคน
  /// แอปไม่ควรเร่งใครระหว่างสวด
  void _resetTimer() {
    _countdown?.dispose();
    _countdown = null;
    _timeUp = false;

    final doc = _doc;
    if (doc == null || _page >= doc.length) return;
    final p = doc.pages[_page];
    if (p is! CuePage) return;

    // ★ ทุกจังหวะพิธีมีนาฬิกาเสมอ ไม่มีข้อยกเว้น ★
    //
    // ไม่ต้องเช็คว่าเซิร์ฟส่ง auto มาไหม เพราะ dwell เดาให้อยู่แล้ว
    // หน้าที่รอให้คนมากดคือหน้าบทสวดเท่านั้น ซึ่งไม่เข้าถึงจุดนี้
    // เพราะฟังก์ชันนี้คืนค่าไปตั้งแต่บรรทัดบนแล้วถ้าไม่ใช่ CuePage

    _countdown = AnimationController(vsync: this, duration: p.dwell)
      ..addStatusListener((st) {
        if (st != AnimationStatus.completed || !mounted) return;

        setState(() => _timeUp = true);

        // ครบเวลาแล้วม้วนหน้าให้เอง เหมือนผู้ใช้กดหูจับ
        //
        // เรียกหลังเฟรมนี้วาดเสร็จ เพราะ open() ต้องจับภาพแผ่นปัจจุบัน
        // ถ้าเรียกระหว่างที่ยังวาดไม่จบจะได้ภาพว่าง
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final d = _doc;
          // ต้องเทียบกับ _lastIndex ที่รวมแผ่นปิดพิธีแล้ว
          // ไม่ใช่ length - 1 ซึ่งเป็นแผ่นสุดท้ายของพิธีเฉย ๆ
          // ไม่งั้นจังหวะพิธีที่อยู่ก่อนแผ่นปิดจะครบเวลาแล้วไม่ไปไหน
          if (d == null || _page >= _lastIndex(d)) return;
          _roll.currentState?.open();
        });
      })
      ..forward();
  }

  @override
  void dispose() {
    _pulse.dispose();
    _countdown?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final store = widget.engine.store;
      final local = store.entries[widget.item.id];
      if (local == null) {
        setState(() => _error = 'ยังไม่ได้ดาวน์โหลดกิจกรรมนี้');
        return;
      }

      final doc = await RoutineDoc.fromFile(store.dataFile(local.dataFile));
      if (!mounted) return;

      if (doc.isEmpty) {
        setState(() => _error = 'กิจกรรมนี้ยังไม่มีเนื้อหา');
        return;
      }

      setState(() => _doc = doc);
      _resetTimer();

      // บทที่ยังไม่มีในเครื่อง — สั่งโหลดเงียบ ๆ ระหว่างที่ผู้ใช้อ่านหน้าแรก
      // ไม่บล็อกการเปิด เพราะหน้าจังหวะพิธีไม่ต้องใช้ไฟล์อะไรเลย
      for (final ref in doc.refs) {
        if (store.entries[ref] == null) widget.engine.requestNow(ref);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'เปิดกิจกรรมนี้ไม่ได้\n$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final doc = _doc;

    return Scaffold(
      backgroundColor: T.voidBg,
      appBar: AppBar(
        backgroundColor: T.shrine,
        elevation: 0,
        iconTheme: const IconThemeData(color: T.goldDim),
        // ชื่อกดกลับได้ด้วย ไม่ใช่แค่ลูกศร
        // ลูกศรของ AppBar กว้าง 48 อยู่แล้ว แต่ชื่อที่กดได้ทำให้พื้นที่กว้างขึ้นอีก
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

          // ปุ่มคำแปลโผล่เฉพาะแผ่นบทสวด
          // แผ่นจังหวะพิธีไม่มีอะไรให้แปล ปุ่มที่กดแล้วไม่เกิดอะไรคือปุ่มเสีย
          if (doc != null &&
              _page < doc.length &&
              doc.pages[_page] is ChantPage)
            IconButton(
              tooltip: _showTranslation ? 'ซ่อนคำแปล' : 'แสดงคำแปล',
              onPressed: () =>
                  setState(() => _showTranslation = !_showTranslation),
              icon: Icon(Icons.translate,
                  size: 18,
                  color: _showTranslation ? T.gold : T.ash),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Text(_error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: T.ember, fontSize: 13)),
              ),
            )
          : doc == null
              ? const Center(
                  child:
                      CircularProgressIndicator(color: T.goldDim, strokeWidth: 2))
              : Column(
                  children: [
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ScriptureRoll(
                            key: _roll,
                            radius: 42,
                            reduceMotion:
                                MediaQuery.of(context).disableAnimations,
                            current: _sheet(doc, _page),
                            next: _page < _lastIndex(doc)
                                ? _sheet(doc, _page + 1)
                                : const ColoredBox(color: T.voidBg),
                            onOpened: () {
                              if (_page < _lastIndex(doc)) {
                                setState(() => _page++);
                                _resetTimer();
                              }
                            },
                          ),
                          // แผ่นสุดท้ายไม่มีหูจับ เพราะไม่มีหน้าถัดไปให้ม้วนไปแล้ว
                          if (_page < _lastIndex(doc)) _pullTab(),

                        ],
                      ),
                    ),
                    _footer(doc),
                  ],
                ),
    );
  }

  /// หมายเลขแผ่นสุดท้าย — รวมแผ่นปิดพิธีที่แอปสร้างเองด้วย
  ///
  /// นับเป็นแผ่นจริงเพราะถ้าไม่นับ ผู้ใช้ม้วนจากแผ่นก่อนหน้าแล้วเห็นตัวเลขไม่ขยับ
  /// จะดูเหมือนแอปค้าง
  int _lastIndex(RoutineDoc doc) => doc.length;

  /// แผ่นปิดพิธี — แอปสร้างเอง ไม่ได้มาจากเซิร์ฟ
  ///
  /// ต้องมีเพราะพอม้วนแผ่นสุดท้ายจบแล้ว ถ้าไม่มีอะไรรออยู่
  /// ผู้ใช้จะค้างอยู่กับหน้าเดิมโดยไม่รู้ว่าพิธีจบแล้วหรือแอคพัง
  Widget _finalSheet(int index) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: ScripturePaper(seed: index, age: 1.0),
            size: Size.infinite,
          ),
          Positioned(
            top: 24,
            left: 0,
            right: 0,
            child: Column(
              children: [
                Text('๛ แผ่น ${_thai(index + 1)} ๛',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xB3967846),
                        letterSpacing: 1)),
                const SizedBox(height: 5),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check, size: 11, color: Color(0x8FB08A4E)),
                    SizedBox(width: 5),
                    Text('จบพิธี',
                        style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 2,
                            color: Color(0x8FB08A4E))),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 84, 24, 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'สาธุ',
                  style: TextStyle(
                    fontFamily: T.serif,
                    fontSize: 42,
                    letterSpacing: 6,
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

                // คำเดียวที่ใช้ได้ทุกงาน
                //
                // งานมงคลคือขอให้บุญที่ทำสำเร็จผล งานศพคือการอุทิศส่วนกุศล
                // ทั้งสองบริบทใช้คำว่าบุญกุศลอยู่แล้วโดยไม่ขัดกัน
                // จึงไม่ต้องสลับข้อความตามชนิดของพิธี
                const Text(
                  'ขอบุญกุศลจงสำเร็จ',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 13, height: 1.7, color: Color(0xD9CEB07C)),
                ),

                const SizedBox(height: 20),
                _returnButton(),
                const SizedBox(height: 26),

                // เส้นเดียวกับที่ปิดท้ายบทสวดทุกบท ต่างแค่คำ
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 80,
                      height: 1,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0x00C69E56), Color(0xB3C69E56)],
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 9),
                      child: Text('๛',
                          style: TextStyle(
                              fontSize: 12, color: Color(0xCCC69E56))),
                    ),
                    Container(
                      width: 80,
                      height: 1,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xB3C69E56), Color(0x00C69E56)],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text('จบพิธี',
                    style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 2,
                        color: Color(0x8CB08A4E))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// ปุ่มกลับไปเลือกกิจกรรมอื่น
  ///
  /// ขนาดเท่าดวงตราในหน้าจังหวะพิธี ให้เป็นภาษาเดียวกันทั้งเล่ม
  /// เห็นวงกลมกลางแผ่นเมื่อไหร่ก็รู้ว่าแตะได้
  ///
  /// ลายกนกสี่ทิศแทนขีดบอกทิศ เพื่อบอกว่านี่ไม่ใช่จังหวะที่ต้องรอเวลา
  /// แต่เป็นทางออก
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
                      Text('เลือกกิจกรรม\nอื่น',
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

  /// หนึ่งแผ่นคัมภีร์ — พื้นผิวเก่าอยู่ล่างสุด เนื้อหาวางทับ
  ///
  /// ต้องเป็น widget ที่วาดครบในตัวเอง เพราะตอนม้วนจะถูกจับเป็นภาพทั้งแผ่น
  Widget _sheet(RoutineDoc doc, int index) {
    if (index >= doc.length) return _finalSheet(index);

    final p = doc.pages[index];
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: ScripturePaper(seed: index, age: 1.0),
            size: Size.infinite,
          ),
          // หัวแผ่น — เลขหน้าและชนิด
          //
          // ชนิดสำคัญเพราะสองอย่างนี้ทำคนละหน้าที่
          // บทสวดคือสิ่งที่ต้องอ่านออกเสียง จังหวะพิธีคือสิ่งที่ต้องทำ
          // ผู้ใช้ควรรู้ตั้งแต่แรกเห็นโดยไม่ต้องอ่านเนื้อหาก่อน
          Positioned(
            top: 24,
            left: 0,
            right: 0,
            child: Column(
              children: [
                Text(
                  '๛ แผ่น ${_thai(index + 1)} ๛',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 11, color: Color(0xB3967846), letterSpacing: 1),
                ),
                const SizedBox(height: 5),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      p is ChantPage
                          ? Icons.menu_book_outlined
                          : Icons.pan_tool_outlined,
                      size: 11,
                      color: const Color(0x8FB08A4E),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      p is ChantPage ? 'บทสวด' : 'จังหวะพิธี',
                      style: const TextStyle(
                          fontSize: 10,
                          letterSpacing: 2,
                          color: Color(0x8FB08A4E)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 78, 34, 30),
            child: switch (p) {
              CuePage c => _cueView(c),
              ChantPage c => _chantView(c, index),
            },
          ),
        ],
      ),
    );
  }

  /// เลขไทย — คัมภีร์ไม่ใช้เลขอารบิก
  String _thai(int n) {
    const d = ['๐', '๑', '๒', '๓', '๔', '๕', '๖', '๗', '๘', '๙'];
    return n.toString().split('').map((c) => d[int.parse(c)]).join();
  }

  /// หูจับขอบขวา — แตะเพื่อม้วนอัตโนมัติ หรือลากเอง
  ///
  /// ข้อความบอกวิธีแสดงเฉพาะแผ่นแรก อ่านครั้งเดียวก็รู้แล้ว
  /// ถ้าค้างไว้ตลอดจะกลายเป็นป้ายที่คนอ่านซ้ำสิบครั้งโดยไม่ได้ประโยชน์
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
            // หมดเวลาแล้วเรืองแสง — ไม่เปิดหน้าเอง
            //
            // ถ้าเปิดเองตอนผู้ใช้ยังก้มกราบอยู่ เขาจะเงยหน้ามาเจอแผ่นถัดไป
            // โดยไม่รู้ว่าพลาดอะไรไป การเรืองแสงบอกว่าพร้อมแล้ว
            // แต่ให้เขาเป็นคนตัดสินใจ
            AnimatedContainer(
              duration: const Duration(milliseconds: 600),
              width: 24,
              height: 70,
              decoration: BoxDecoration(
                color: const Color(0xEF180F07),
                borderRadius:
                    const BorderRadius.horizontal(left: Radius.circular(12)),
                border: const Border(
                  top: BorderSide(color: Color(0x8CC69E56)),
                  left: BorderSide(color: Color(0x8CC69E56)),
                  bottom: BorderSide(color: Color(0x8CC69E56)),
                ),
                boxShadow: [
                  const BoxShadow(
                      color: Color(0x73000000), blurRadius: 10, offset: Offset(-3, 0)),
                  if (_timeUp)
                    const BoxShadow(
                        color: Color(0x59E8C173), blurRadius: 14, spreadRadius: 1),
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

  /// ข้อความแนวตั้ง ตะแคงคอขวาอ่าน
  Widget _vertical(String text) {
    return RotatedBox(
      quarterTurns: 1,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10,
          letterSpacing: 3,
          color: Color(0x9EC69E56),
        ),
      ),
    );
  }

  // ══════════════ หน้าจังหวะพิธี ══════════════

  Widget _cueView(CuePage p) {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _medallion(p),

            const SizedBox(height: 14),

            // คำสั่งตัวโต — รวมจำนวนครั้งไว้ในบรรทัดเดียว
            // อ่านครั้งเดียวจบ ดีกว่าอ่านชื่อแล้วต้องไปนับจุดอีกที
            // ชื่อมาพร้อมจำนวนครั้งอยู่แล้ว เช่น "กราบ 3 ครั้ง"
            // ไม่ต่อเลขเอง เพราะพิธีจริงมีทั้ง "กราบลา" "กราบพร้อมกัน"
            // ที่ไม่มีจำนวนให้นับ
            Text(
              p.label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: T.serif,
                fontSize: 28,
                height: 1.25,
                color: Color(0xFFF8E3AE),
                shadows: [
                  Shadow(
                      color: Color(0xCC0C0600),
                      blurRadius: 10,
                      offset: Offset(0, 3)),
                ],
              ),
            ),

            if (p.note != null) ...[
              const SizedBox(height: 12),
              Text(
                p.note!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 12.5, height: 1.65, color: Color(0xE0CEB07C)),
              ),
            ],

            const SizedBox(height: 16),
            _countdownLabel(),
          ],
        ),
      ),
    );
  }

  /// วงกลมกลางแผ่น — ดวงตราที่กดได้
  ///
  /// เต้นช้า ๆ ตลอดเวลาเพื่อบอกว่ากดได้
  /// วงแหวนรอบนอกเดินนับถอยหลังตามเวลาที่เซิร์ฟกำหนด
  /// กดข้างในเพื่อข้ามไปแผ่นถัดไปทันที
  Widget _medallion(CuePage p) {
    return LayoutBuilder(
      builder: (context, box) {
        // ขนาดคิดจากความกว้างแผ่น ไม่ใช่ตัวเลขตายตัว
        // จอแคบจอกว้างจะได้สัดส่วนเดียวกัน
        //
        // 0.86 คือค่าที่เว้นจากกรอบทองพอดี — อิ่มแต่ไม่อึดอัด
        // สูงกว่านี้วงจะเริ่มชนกรอบ
        final d = ((box.maxWidth / 2) - 8) * 0.86 * 2;

        return GestureDetector(
          onTap: () => _roll.currentState?.open(),
          child: AnimatedBuilder(
            animation: Listenable.merge([_pulse, _countdown]),
            builder: (context, child) {
              final beat = 1 + 0.028 * sin(_pulse.value * pi);
              return Transform.scale(
                scale: beat,
                child: SizedBox(
                  width: d,
                  height: d,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: Size(d, d),
                        painter: _Medallion(
                          progress: _countdown?.value ?? 0,
                          showTrack: true,
                        ),
                      ),

                      // ที่ว่างสำหรับรูปจากเซิร์ฟ — ตอนนี้ใส่สัญลักษณ์ไปก่อน
                      // พอมีฟิลด์ image แล้วเปลี่ยนแค่ child ตัวนี้
                      ClipOval(
                        child: SizedBox(
                          width: d - 24,
                          height: d - 24,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              const ColoredBox(color: Color(0x8C140D06)),
                              Center(child: child),

                              // เงาที่ขอบวงใน ทำให้ภาพจมลงในเนื้อกระดาษ
                              // และช่วยกลบขอบภาพที่ถูกตัดให้ดูนุ่ม
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    stops: const [0.62, 1],
                                    colors: [
                                      const Color(0x00000000),
                                      const Color(0xBF080400),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
            child: _cueImage(p, d),
          ),
        );
      },
    );
  }

  /// รูปในวงกลม — หาจากคลังภาพด้วยรหัสที่ส่งมา
  ///
  /// เซิร์ฟส่งเป็นรหัส ไม่ใช่ URL เพราะไฟล์เนื้อหาเป็นเวอร์ชันถาวร
  /// ถ้าฝัง URL ไว้ วันที่ย้าย CDN เวอร์ชันเก่าจะชี้ที่อยู่ผิดตลอดกาล
  ///
  /// หาไม่เจอหรือยังโหลดไม่เสร็จ = ใช้สัญลักษณ์ไปก่อน ไม่ปล่อยว่าง
  Widget _cueImage(CuePage p, double d) {
    final id = p.image;
    if (id == null) return _cueIcon(p, d);

    final list = widget.engine.catalog?.backdrops ?? const <Backdrop>[];
    final match = list.where((b) => b.id == id).toList();
    if (match.isEmpty) return _cueIcon(p, d);

    final f = widget.engine.store.backdropFile(match.first.fileName);
    if (!f.existsSync()) return _cueIcon(p, d);

    return Image.file(
      f,
      fit: BoxFit.cover,
      width: d - 24,
      height: d - 24,
      errorBuilder: (_, __, ___) => _cueIcon(p, d),
    );
  }

  /// สัญลักษณ์ประจำจังหวะ ใช้เมื่อไม่มีภาพจากเซิร์ฟ
  ///
  /// เป็นไฟล์ SVG ในแอป ไม่ใช่ไอคอนจากฟอนต์ Material
  /// เพราะ Material ไม่มีท่าทางในพิธี — ไม่มีธูป ไม่มีประนมมือ ไม่มีกราบ
  /// ของเดิมเคยใช้ไอคอนใกล้เคียงแล้วความหมายเพี้ยนทุกตัว
  ///
  /// srcIn ย้อมทับทั้งรูป จึงใช้ได้ทั้งไฟล์ที่วาดด้วยเส้นและที่เป็นรูปทึบ
  Widget _cueIcon(CuePage p, double d) {
    final a = p.asset;
    if (a == null) {
      return Icon(CuePage.fallbackIcon,
          size: d * 0.34, color: const Color(0xFFE8C173));
    }

    return SvgPicture.asset(
      a,
      width: d * 0.34,
      height: d * 0.34,
      colorFilter:
          const ColorFilter.mode(Color(0xFFE8C173), BlendMode.srcIn),
    );
  }

  /// ข้อความบอกว่าเหลือเวลาเท่าไร
  ///
  /// ต้องบอก ไม่งั้นพอหูจับเรืองแสงขึ้นมาเองผู้ใช้จะงงว่าเกิดอะไรขึ้น
  Widget _countdownLabel() {
    final c = _countdown;
    if (c == null) return const SizedBox.shrink();

    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final left = ((1 - c.value) * c.duration!.inSeconds).ceil();
        return Text(
          left > 0 ? 'อีก $left วินาที' : 'พร้อมไปต่อ',
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 1,
            color: left > 0 ? const Color(0xBFB08A4E) : const Color(0xFFE8C173),
          ),
        );
      },
    );
  }

  // ══════════════ หน้าบทสวด ══════════════

  Widget _chantView(ChantPage p, int index) {
    final catalog = widget.engine.catalog;
    final match = catalog?.items.where((i) => i.id == p.ref).toList() ?? [];
    final item = match.isEmpty ? null : match.first;
    final local = widget.engine.store.entries[p.ref];

    if (item == null) {
      return _missing('ไม่พบบทนี้ในแคตตาล็อก', p.ref);
    }
    if (local == null) {
      return _missing('กำลังดาวน์โหลดบทนี้', item.title);
    }

    return FutureBuilder<_PageContent>(
      future: _readContent(widget.engine.store.dataFile(local.dataFile)),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: T.goldDim, strokeWidth: 2),
          );
        }
        return _chantBody(p, index, item, snap.data!);
      },
    );
  }

  Widget _chantBody(
      ChantPage p, int index, CatalogItem item, _PageContent content) {
    return RawScrollbar(
      thumbColor: const Color(0x8CC69E56),
      trackColor: const Color(0x12C69E56),
      trackVisibility: true,
      thickness: 3,
      radius: const Radius.circular(2),
      child: LayoutBuilder(
        builder: (context, box) {
          // ── หาขนาดตัวอักษรที่พอดีความกว้าง ──
          //
          // ยึดวรรคที่ยาวที่สุดเป็นตัวกำหนด แล้วใช้ขนาดนั้นทุกวรรค
          //
          // ไม่ปรับขนาดรายวรรคเพราะตัวอักษรที่ใหญ่เล็กสลับกันไปมา
          // จะรบกวนการอ่านต่อเนื่อง ตาต้องปรับโฟกัสใหม่ทุกบรรทัด
          // ซึ่งขัดกับการสวดที่ต้องไหลไปเรื่อย ๆ
          //
          // คำนวณครั้งเดียวตอนวางเลย์เอาต์ ไม่ใช่ทุกเฟรม
          final avail = box.maxWidth - 34;
          final size = _fitFontSize(
            content.verses.map((v) => v.text),
            avail,
          );

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 24, 22, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  item.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 12.5, color: Color(0xE6C8A466)),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Container(
                      width: 28, height: 1, color: const Color(0x59C69E56)),
                ),
                const SizedBox(height: 20),

                // ── เนื้อบท ──
                for (final v in content.verses) ...[
                  Text(
                    v.text,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: TextStyle(
                      fontFamily: T.serif,
                      fontSize: size,
                      height: 1.45,
                      color: const Color(0xFFF6E4BC),
                    ),
                  ),

                  // คำแปลอยู่ชิดวรรคที่มันแปล ห่างแค่ 5
                  // แล้วเว้นห่างระหว่างคู่ 20 สายตาจับเป็นก้อนเดียวเอง
                  //
                  // ตัวเล็กและจางกว่ามาก ไม่คาดหวังว่าจะมีคนอ่านระหว่างสวด
                  // แต่พอตั้งใจอ่านก็อ่านได้
                  if (_showTranslation && v.tr != null) ...[
                    const SizedBox(height: 5),
                    Text(
                      v.tr!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11.5,
                        height: 1.5,
                        color: Color(0x9EBA9E70),
                      ),
                    ),
                  ],
                  SizedBox(height: v.tr != null ? 20 : 10),
                ],

                // คำแปลรวมท้ายบท สำหรับไฟล์ที่ไม่ได้แยกรายวรรค
                if (_showTranslation && content.tailTranslation != null) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                        width: 30, height: 1, color: const Color(0x4D9A8B6E)),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    content.tailTranslation!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 11.5, height: 1.6, color: Color(0x9EBA9E70)),
                  ),
                ],

                // ── เส้นปิดท้าย ── มีเฉพาะแผ่นบทสวด
                const SizedBox(height: 36),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 80,
                      height: 1,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0x00C69E56), Color(0xB3C69E56)],
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 9),
                      child: Text('๛',
                          style: TextStyle(
                              fontSize: 12, color: Color(0xCCC69E56))),
                    ),
                    Container(
                      width: 80,
                      height: 1,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xB3C69E56), Color(0x00C69E56)],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                const Center(
                  child: Text('จบบท',
                      style: TextStyle(
                          fontSize: 10,
                          letterSpacing: 2,
                          color: Color(0x8CB08A4E))),
                ),

              ],
            ),
          );
        },
      ),
    );
  }

  /// หาขนาดตัวอักษรที่ทำให้วรรคยาวที่สุดพอดีความกว้าง
  ///
  /// วัดที่ขนาดอ้างอิงครั้งเดียวแล้วเทียบสัดส่วน เร็วกว่าลองไล่ทีละขนาด
  /// จำกัดช่วงไว้ กันบทที่มีวรรคยาวผิดปกติทำให้ทั้งหน้าเล็กจนอ่านไม่ออก
  static double _fitFontSize(Iterable<String> lines, double maxWidth) {
    const probe = 100.0;
    const minSize = 15.0;
    const maxSize = 26.0;

    var widest = 0.0;
    for (final l in lines) {
      final tp = TextPainter(
        text: TextSpan(
          text: l,
          style: const TextStyle(fontFamily: T.serif, fontSize: probe),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      if (tp.width > widest) widest = tp.width;
    }

    if (widest <= 0) return maxSize;
    return (maxWidth / widest * probe).clamp(minSize, maxSize);
  }

  Widget _missing(String message, String detail) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(34),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_download_outlined, size: 40, color: T.ash),
            const SizedBox(height: 16),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: T.ivory)),
            const SizedBox(height: 8),
            Text(detail,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11.5, color: T.ash)),
          ],
        ),
      ),
    );
  }

  // ══════════════ แถบล่าง ══════════════

  Widget _footer(RoutineDoc doc) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
      decoration: const BoxDecoration(
        color: T.shrine,
        border: Border(top: BorderSide(color: T.hair)),
      ),
      child: Row(
        children: [
          _navButton(Icons.chevron_left, _page > 0, () => _go(_page - 1)),

          // ตัวบอกตำแหน่ง — รูปทรงบอกชนิดของแผ่น
          //
          // บทสวด = วงกลม · จังหวะพิธี = ขีดสั้น
          //
          // ใช้รูปทรงไม่ใช่สี เพราะสีทองบนพื้นดำมีระดับให้เล่นน้อย
          // และคนตาบอดสีจะแยกไม่ออก ส่วนรูปทรงเห็นชัดทุกคน
          //
          // ประโยชน์จริงคือรู้ล่วงหน้าว่าเหลือบทสวดอีกกี่บท
          // ต่างจากเหลือแต่จังหวะพิธีซึ่งผ่านไปเร็วกว่ามาก
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < doc.length; i++)
                    _mark(doc.pages[i], i),

                  // แผ่นปิดพิธี — ใช้เครื่องหมายต่างจากทั้งสองชนิด
                  // เพราะไม่ใช่ทั้งบทสวดและจังหวะพิธี
                  _endMark(doc),
                ],
              ),
            ),
          ),

          _navButton(
              Icons.chevron_right,
              _page < _lastIndex(doc),
              () => _roll.currentState?.open()),
        ],
      ),
    );
  }

  /// เครื่องหมายหนึ่งแผ่นในแถบล่าง
  Widget _mark(RoutinePage p, int i) {
    final chant = p is ChantPage;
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
        child: chant
            ? Container(
                width: here ? 9 : 7,
                height: here ? 9 : 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: here ? color : Colors.transparent,
                  border: Border.all(color: color, width: 1.4),
                ),
              )
            : Container(
                width: here ? 13 : 9,
                height: 2,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
      ),
    );
  }

  /// เครื่องหมายของแผ่นปิดพิธีในแถบล่าง
  Widget _endMark(RoutineDoc doc) {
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
  /// การม้วนมีความหมายเมื่อไปทีละแผ่นเท่านั้น
  void _go(int i) {
    if (i == _page) return;
    setState(() => _page = i.clamp(0, _doc?.length ?? 0));
    _resetTimer();
  }

  // ══════════════ อ่านไฟล์เนื้อหา ══════════════

  /// รับได้ทั้งไฟล์ข้อความล้วนและไฟล์คาราโอเกะ
  ///
  /// เพราะกิจกรรมอ้างถึงบทได้ทุกชนิด และ /v1/list ไม่ได้บอกล่วงหน้า
  /// ว่าข้างในไฟล์เป็นแบบไหน
  Future<_PageContent> _readContent(File f) async {
    try {
      final probe = await ContentProbe.fromFile(f);

      // ── ไฟล์ที่แยกวรรคแล้ว ──
      //
      // ตั้งแต่สัญญา v1.43.0 กิจกรรมไม่อ้างถึงบทสวดมนต์ (kind: chant) อีกแล้ว
      // อ้างได้เฉพาะคาถา คำภาวนา และวิปัสสนา ซึ่งไม่มีเสียงและไม่มีคาราโอเกะ
      //
      // เก็บทางนี้ไว้เผื่อข้อมูลเก่าที่ยังอ้างอยู่ จะได้ไม่เจอหน้าเปล่า
      // แต่แสดงเป็นข้อความเฉย ๆ ไม่มีเสียง ไม่มีการไล่สี
      //
      // ★ บทสวดมนต์กับคาราโอเกะเป็นของคู่กันที่หน้าสวดมนต์เท่านั้น
      //   หน้ากิจกรรมห้ามไปยุ่ง ★
      if (probe.hasKaraoke) {
        final d = KaraokeDoc.fromJson(probe.json);
        return _PageContent(
          verses: d.lines.map((l) => _Verse(l.text, l.translation)).toList(),
        );
      }

      // ── ไฟล์ข้อความล้วน ──
      //
      // text กับ translation ส่งมาเป็นก้อนเดียวทั้งคู่
      // แต่ข้างในมีตัวขึ้นบรรทัดคั่นอยู่
      //
      // ถ้านับบรรทัดแล้วเท่ากันพอดี แปลว่าคนทำเนื้อหาตั้งใจให้คู่กัน
      // จับคู่ให้เลย ไม่ต้องรอเซิร์ฟเปลี่ยนโครง
      //
      // ไม่เท่ากันค่อยกองไว้ท้ายบท เพราะเดาผิดแล้วคำแปลจะไปอยู่ผิดวรรค
      // ซึ่งแย่กว่าอยู่ท้ายบทมาก
      if (probe.hasPlainText) {
        final d = TextDoc.fromJson(probe.json);
        final pali = d.paragraphs;

        final trLines = (d.translation ?? '')
            .split('\n')
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty)
            .toList();

        if (trLines.length == pali.length && pali.isNotEmpty) {
          return _PageContent(
            verses: [
              for (var i = 0; i < pali.length; i++) _Verse(pali[i], trLines[i]),
            ],
          );
        }

        return _PageContent(
          verses: pali.map((t) => _Verse(t)).toList(),
          tailTranslation: d.translation,
        );
      }

      return const _PageContent(verses: []);
    } catch (_) {
      return const _PageContent(verses: []);
    }
  }
}

/// หนึ่งวรรคบาลี พร้อมคำแปลของวรรคนั้น
class _Verse {
  final String text;

  /// คำแปลเฉพาะวรรคนี้ — ไม่มีก็ได้
  final String? tr;

  const _Verse(this.text, [this.tr]);
}

class _PageContent {
  final List<_Verse> verses;

  /// คำแปลรวมทั้งบท ใช้เมื่อไฟล์ไม่ได้แยกคำแปลรายวรรค
  /// เช่นไฟล์คาถาที่ส่ง text กับ translation มาเป็นก้อนเดียว
  final String? tailTranslation;

  const _PageContent({
    required this.verses,
    this.tailTranslation,
  });

  bool get isEmpty => verses.isEmpty;

  /// มีคำแปลรายวรรคไหม — ถ้ามีจะวางใต้แต่ละวรรค
  bool get interlinear => verses.any((v) => v.tr != null);
}

/// ขีดเล็ก ๆ บนหูจับ บอกว่าจับได้
class _Grip extends StatelessWidget {
  final double width;
  const _Grip(this.width);

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: 1,
        color: const Color(0xBFD6B474),
      );
}

/// ดวงตรารอบวงกลม — วงแหวนสามชั้นกับขีดบอกทิศ
///
/// วงกลางเดินตามเวลาที่เหลือ ทำหน้าที่เป็นนาฬิกาที่ไม่ต้องอ่านตัวเลข
class _Medallion extends CustomPainter {
  /// 0 = เพิ่งเริ่ม · 1 = หมดเวลา
  final double progress;

  /// วาดรางของวงนับเวลาไหม — หน้าที่รอผู้ใช้ปัดเองไม่ต้องมี
  final bool showTrack;

  const _Medallion({required this.progress, this.showTrack = true});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;

    // วงนอกสุด บาง
    canvas.drawCircle(
        c,
        r - 1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x4DC69E56));

    // รางของวงนับเวลา
    if (showTrack) {
      canvas.drawCircle(
          c,
          r - 7,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = const Color(0x42D6B474));
    }

    // วงนับเวลา เดินตามเข็มจากบนสุด
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r - 7),
        -pi / 2,
        2 * pi * progress.clamp(0.0, 1.0),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFE8C173),
      );
    }

    // ขีดบอกทิศแปดจุด ยาวสลับสั้น
    // สี่ขีดดูโล่งเกินไปเมื่อวงใหญ่ขนาดนี้
    final tick = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x80D6B474);
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4;
      final len = i.isEven ? 7.0 : 4.0;
      final dir = Offset(cos(a), sin(a));
      canvas.drawLine(c + dir * (r + 1), c + dir * (r + 1 - len), tick);
    }
  }

  @override
  bool shouldRepaint(_Medallion old) =>
      old.progress != progress || old.showTrack != showTrack;
}

/// ดวงตราของปุ่มกลับ — วงแหวนสามชั้นกับลายกนกสี่ทิศ
///
/// ต่างจาก _Medallion ตรงที่ไม่มีวงนับเวลา และใช้ลายไทยแทนขีดบอกทิศ
/// เพื่อบอกว่านี่คือทางออก ไม่ใช่จังหวะที่ต้องรอ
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

    // ลายกนกคู่ที่ม้วนออกจากกัน วางไว้สี่ทิศบนขอบวง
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
