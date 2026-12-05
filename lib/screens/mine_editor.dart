// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/mine_editor.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  หน้าเขียนบทคาถาของตัวเอง — สองวิธีกรอก สลับได้ตลอด
//
//    จัดทีละบรรทัด ปิด   กล่องเดียว วางทั้งก้อนแล้วจบ ไม่มีคำแปล
//    จัดทีละบรรทัด เปิด   แถวละบรรทัด แต่ละแถวมีช่องคำแปลไม่บังคับ
//
//  ★ สวิตช์เป็นเรื่องวิธีกรอก ไม่ใช่เรื่องว่ามีคำแปลหรือเปล่า ★
//  คนที่ก๊อปมามั่ว ๆ แล้วไม่สนคำแปล ก็ปิดสวิตช์แล้วเทลงไป
//  คนที่ตั้งใจใส่คำแปลให้ตรงบรรทัด ก็เปิดแล้วกรอกคู่กันไป
//
//  ★ ทำไมไม่มีช่องคำแปลก้อนเดียว ★
//  หน้าอ่านจับคู่คำแปลด้วยหมายเลขบรรทัด ถ้าให้กรอกเป็นก้อนแยก
//  จำนวนบรรทัดสองฝั่งไม่เท่ากันเมื่อไหร่ คำแปลเลื่อนผิดทั้งบท
//  กรอกคู่กันไปตั้งแต่ต้นจึงเพี้ยนไม่ได้ และไม่ต้องมีคำเตือนสักอัน
//
//  ── ไฟล์ที่เขียนออกมา เหมือนของเซิร์ฟทุกประการ ──
//    \n\n  ขึ้นแผ่นใหม่
//    \n    ขึ้นบรรทัดใหม่
//    text กับ translation มีจำนวนบรรทัดเท่ากันเสมอ
//    romanization เป็นก้อนเดียวของทั้งบท ไม่จับคู่รายบรรทัด
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../mine.dart';
import '../theme.dart';

/// หนึ่งบรรทัดในโหมดจัดทีละบรรทัด
class _Row {
  final TextEditingController src;
  final TextEditingController tr;

  /// จบแผ่นที่บรรทัดนี้ — บรรทัดถัดไปขึ้นแผ่นใหม่
  ///
  /// แถวใหม่ไม่เคยเกิดมาพร้อมตัวจบแผ่น ผู้ใช้สั่งเองจากเมนู ⋮ เท่านั้น
  /// จึงไม่รับเป็นพารามิเตอร์
  bool breakAfter = false;

  _Row({String src = '', String tr = ''})
      : src = TextEditingController(text: src),
        tr = TextEditingController(text: tr);

  void dispose() {
    src.dispose();
    tr.dispose();
  }
}

class MineChantEditor extends StatefulWidget {
  final MineStore store;

  /// ไม่ส่ง = เขียนใหม่ · ส่ง = แก้ของเดิม
  final String? id;

  /// ตั้งค่าเริ่มต้นจากบทอื่น — ใช้ตอนคัดลอกบทของแอปมาแก้
  final String? seedTitle;
  final String? seedText;
  final String? seedTranslation;
  final String? seedRomanization;
  final String? seedCategory;
  final String? fromRef;

  const MineChantEditor({
    super.key,
    required this.store,
    this.id,
    this.seedTitle,
    this.seedText,
    this.seedTranslation,
    this.seedRomanization,
    this.seedCategory,
    this.fromRef,
  });

  @override
  State<MineChantEditor> createState() => _MineChantEditorState();
}

class _MineChantEditorState extends State<MineChantEditor> {
  final _title = TextEditingController();
  final _bulk = TextEditingController();
  final _roman = TextEditingController();

  final List<_Row> _rows = [];

  bool _lineMode = false;
  bool _hasRoman = false;
  String _category = '';

  bool _loading = true;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    String text = '';
    String tr = '';
    String? roman;

    if (widget.id != null) {
      final c = widget.store.chantById(widget.id!);
      final body = await widget.store.readChant(widget.id!);
      _title.text = c?.title ?? '';
      _category = c?.category ?? '';
      text = body.text;
      tr = body.translation ?? '';
      roman = body.romanization;
    } else {
      _title.text = widget.seedTitle ?? '';
      _category = widget.seedCategory ?? '';
      text = widget.seedText ?? '';
      tr = widget.seedTranslation ?? '';
      roman = widget.seedRomanization;
    }

    _bulk.text = text;
    _roman.text = roman ?? '';
    _hasRoman = (roman ?? '').trim().isNotEmpty;

    // มีคำแปลติดมา = เปิดโหมดทีละบรรทัดให้เลย
    // ไม่งั้นเปิดมาแล้วคำแปลหายต่อหน้าต่อตา
    if (tr.trim().isNotEmpty) {
      _lineMode = true;
      _fillRows(text, tr);
    }

    for (final c in [_title, _bulk, _roman]) {
      c.addListener(_touch);
    }
    if (mounted) setState(() => _loading = false);
  }

  /// สั่งวาดหน้าใหม่ทุกครั้งที่ช่องใดช่องหนึ่งเปลี่ยน
  ///
  /// ★ ห้ามใส่เงื่อนไข if (!_dirty) กลับเข้ามาอีก ★
  ///
  /// เคยเขียนแบบนั้นแล้วพัง — มันวาดใหม่แค่ครั้งเดียวตอนแตะช่องแรก
  /// พอผู้ใช้พิมพ์ชื่อบทก่อนแล้วค่อยวางเนื้อหา หน้าไม่วาดใหม่อีกเลย
  /// ตัวนับแผ่นค้างที่ ๐ และปุ่มบันทึกค้างอยู่ในสถานะกดไม่ได้
  /// ทั้งที่ข้อความอยู่ในช่องครบ
  void _touch() {
    if (!mounted) return;
    setState(() => _dirty = true);
  }

  @override
  void dispose() {
    _title.dispose();
    _bulk.dispose();
    _roman.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  // ══════════════ แปลงไปมาระหว่างสองโหมด ══════════════

  /// สร้างแถวจากข้อความ — บรรทัดว่างคือตัวจบแผ่น
  void _fillRows(String text, String tr) {
    for (final r in _rows) {
      r.dispose();
    }
    _rows.clear();

    final src = text.split('\n');
    final trs = tr.split('\n');

    for (var i = 0; i < src.length; i++) {
      final line = src[i].trim();
      if (line.isEmpty) {
        // บรรทัดว่างซ้อนกันหลายบรรทัดนับเป็นตัวจบแผ่นเดียว
        if (_rows.isNotEmpty) _rows.last.breakAfter = true;
        continue;
      }
      _rows.add(_Row(
        src: line,
        tr: i < trs.length ? trs[i].trim() : '',
      ));
    }

    if (_rows.isEmpty) _rows.add(_Row());
    // แผ่นสุดท้ายไม่ต้องมีตัวจบ ไม่งั้นได้แผ่นเปล่าต่อท้าย
    _rows.last.breakAfter = false;
  }

  /// รวมแถวกลับเป็นข้อความก้อนเดียว
  String _joinSrc() {
    final out = <String>[];
    for (final r in _rows) {
      final s = r.src.text.trim();
      if (s.isEmpty) continue;
      out.add(s);
      if (r.breakAfter) out.add('');
    }
    while (out.isNotEmpty && out.last.isEmpty) {
      out.removeLast();
    }
    return out.join('\n');
  }

  String _joinTr() {
    final out = <String>[];
    for (final r in _rows) {
      if (r.src.text.trim().isEmpty) continue;
      out.add(r.tr.text.trim());
      if (r.breakAfter) out.add('');
    }
    while (out.isNotEmpty && out.last.isEmpty) {
      out.removeLast();
    }
    return out.join('\n');
  }

  bool get _anyTranslation =>
      _rows.any((r) => r.tr.text.trim().isNotEmpty);

  Future<void> _setLineMode(bool on) async {
    if (on == _lineMode) return;

    if (on) {
      // ปิด → เปิด : ตัดตาม \n มาใส่ทีละแถว ไม่มีอะไรหาย จึงไม่ถาม
      _fillRows(_bulk.text, '');
      setState(() {
        _lineMode = true;
        _dirty = true;
      });
      return;
    }

    // เปิด → ปิด : คำแปลไม่มีที่เก็บในโหมดก้อนเดียว
    if (_anyTranslation) {
      final n = _rows.where((r) => r.tr.text.trim().isNotEmpty).length;
      final ok = await showDialog<bool>(
        context: context,
        builder: (dlg) => AlertDialog(
          backgroundColor: T.panel,
          title: const Text('ปิดการจัดทีละบรรทัด',
              style: TextStyle(color: T.ivory, fontFamily: T.serif)),
          content: Text(
            'บทสวดทุกบรรทัดจะถูกเทรวมกลับเป็นข้อความก้อนเดียว\n\n'
            'คำแปลที่กรอกไว้ $n บรรทัดจะหายไป '
            'เพราะโหมดเทก้อนเดียวไม่มีที่เก็บคำแปล',
            style: const TextStyle(color: T.ash, height: 1.85),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlg).pop(false),
              child: const Text('ยกเลิก', style: TextStyle(color: T.ash)),
            ),
            TextButton(
              onPressed: () => Navigator.of(dlg).pop(true),
              child: const Text('ปิดและทิ้งคำแปล',
                  style: TextStyle(color: T.ember)),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }

    _bulk.text = _joinSrc();
    setState(() {
      _lineMode = false;
      _dirty = true;
    });
  }

  // ══════════════ นับแผ่นกับบรรทัด ══════════════

  ({int sheets, int lines}) get _count {
    if (_lineMode) {
      var lines = 0;
      var sheets = 1;
      for (final r in _rows) {
        if (r.src.text.trim().isEmpty) continue;
        lines++;
        if (r.breakAfter) sheets++;
      }
      if (lines == 0) return (sheets: 0, lines: 0);
      // breakAfter ของแถวสุดท้ายไม่นับเป็นแผ่นใหม่
      if (_rows.isNotEmpty && _rows.last.breakAfter) sheets--;
      return (sheets: sheets, lines: lines);
    }

    var lines = 0;
    var sheets = 0;
    var inSheet = false;
    for (final raw in _bulk.text.split('\n')) {
      if (raw.trim().isEmpty) {
        inSheet = false;
        continue;
      }
      lines++;
      if (!inSheet) {
        sheets++;
        inSheet = true;
      }
    }
    return (sheets: sheets, lines: lines);
  }

  // ══════════════ บันทึก ══════════════

  bool get _canSave =>
      _lineMode ? _rows.any((r) => r.src.text.trim().isNotEmpty)
                : _bulk.text.trim().isNotEmpty;

  Future<void> _save() async {
    await widget.store.saveChant(
      id: widget.id,
      title: _title.text,
      text: _lineMode ? _joinSrc() : _bulk.text,
      translation: _lineMode ? _joinTr() : null,
      romanization: _hasRoman ? _roman.text : null,
      category: _category,
      fromRef: widget.fromRef,
    );
    if (mounted) Navigator.of(context).pop();
  }

  /// วางลงช่องใดช่องหนึ่ง — ต่อท้ายของเดิม ไม่ทับ
  Future<void> _pasteInto(TextEditingController c, {bool single = false}) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    var s = data?.text?.trim();
    if (s == null || s.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ไม่มีข้อความในคลิปบอร์ด')),
        );
      }
      return;
    }
    // ช่องบรรทัดเดียวรับได้บรรทัดเดียว ที่เหลือตัดทิ้ง
    // ไม่งั้นวางทีเดียวแล้วได้ข้อความสิบบรรทัดอัดอยู่ในช่องเดียว
    if (single) s = s.split('\n').first.trim();

    final old = c.text.trimRight();
    c.text = old.isEmpty ? s : (single ? '$old $s' : '$old\n\n$s');
    c.selection = TextSelection.collapsed(offset: c.text.length);
    _touch();
  }

  // ══════════════ หน้าจอ ══════════════

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askLeave();
      },
      child: Scaffold(
        backgroundColor: T.voidBg,
        appBar: AppBar(
          backgroundColor: T.voidBg,
          elevation: 0,
          iconTheme: const IconThemeData(color: T.gold),
          title: Text(widget.id == null ? 'เขียนบทใหม่' : 'แก้ไขบท',
              style: const TextStyle(
                  color: T.ivory, fontSize: 17, fontFamily: T.serif)),
          actions: [
            TextButton(
              onPressed: _canSave ? _save : null,
              child: Text('บันทึก',
                  style: TextStyle(
                      color: _canSave ? T.gold : T.goldDeep, fontSize: 15)),
            ),
          ],
        ),
        body: _loading
            ? const SizedBox.shrink()
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  _label('ชื่อบท'),
                  _box(_title, hint: 'เช่น บทแผ่เมตตาฉบับย่อ', lines: 1),
                  const SizedBox(height: 20),
                  _modeBar(),
                  const SizedBox(height: 16),
                  if (_lineMode) ..._lineSection() else ..._bulkSection(),
                  const SizedBox(height: 22),
                  _label('หมวด (ไม่ใส่ก็ได้)'),
                  _chips(),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Expanded(child: _label('บทนี้มีคำอ่าน')),
                      Switch(
                        value: _hasRoman,
                        activeColor: T.gold,
                        onChanged: (v) => setState(() {
                          _hasRoman = v;
                          _dirty = true;
                        }),
                      ),
                    ],
                  ),
                  if (_hasRoman) ...[
                    _box(_roman,
                        hint: 'namo tassa bhagavato …', lines: 4),
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'ก้อนเดียวของทั้งบท ไม่จับคู่รายบรรทัด\n'
                        'แสดงท้ายแผ่นสุดท้าย ผู้อ่านต้องกดปุ่มคำอ่านถึงจะเห็น',
                        style: TextStyle(
                            color: T.ash, fontSize: 11.5, height: 1.75),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  /// สวิตช์ใหญ่ — ของสำคัญที่สุดในหน้า จึงเป็นแถบเต็มความกว้าง
  Widget _modeBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
      decoration: BoxDecoration(
        color: T.shrine,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _lineMode ? T.hairLit : T.hair),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('จัดทีละบรรทัด',
                    style: TextStyle(color: T.ivory, fontSize: 13.5)),
                const SizedBox(height: 3),
                Text(
                  _lineMode
                      ? 'เปิดอยู่ · แต่ละบรรทัดมีช่องคำแปลของตัวเอง'
                      : 'ปิดอยู่ · วางข้อความทั้งก้อนแล้วจบ',
                  style: const TextStyle(
                      color: T.ash, fontSize: 10.5, height: 1.6),
                ),
              ],
            ),
          ),
          Switch(
            value: _lineMode,
            activeColor: T.gold,
            onChanged: _setLineMode,
          ),
        ],
      ),
    );
  }

  // ── โหมดเทก้อนเดียว ──

  List<Widget> _bulkSection() {
    return [
      Row(
        children: [
          Expanded(child: _label('เนื้อหา')),
          TextButton.icon(
            onPressed: () => _pasteInto(_bulk),
            icon: const Icon(Icons.content_paste, size: 16, color: T.gold),
            label: const Text('วาง',
                style: TextStyle(color: T.gold, fontSize: 13)),
          ),
        ],
      ),
      _box(_bulk,
          hint: 'วางบทสวดทั้งก้อนที่นี่\n\nเว้นบรรทัดว่างเพื่อขึ้นแผ่นใหม่',
          lines: 10),
      _meter(),
      const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'ทุกบรรทัดเป็นบทสวด ไม่มีคำแปล\n'
          'ก๊อปมามีคำแปลปนก็ไม่เป็นไร มันจะกลายเป็นบรรทัดบทสวดไปด้วย',
          style: TextStyle(color: T.ash, fontSize: 11.5, height: 1.75),
        ),
      ),
    ];
  }

  // ── โหมดทีละบรรทัด ──

  List<Widget> _lineSection() {
    final kids = <Widget>[];
    var sheet = 1;
    var no = 0;

    kids.add(_sheetSep(sheet));
    for (var i = 0; i < _rows.length; i++) {
      final r = _rows[i];
      no++;
      kids.add(_rowTile(r, i, no));
      if (r.breakAfter && i != _rows.length - 1) {
        sheet++;
        kids.add(_sheetSep(sheet));
      }
    }
    kids.add(
      InkWell(
        onTap: () => setState(() {
          _rows.add(_Row());
          _dirty = true;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: T.hairLit)),
          ),
          child: const Center(
            child: Text('+ เพิ่มบรรทัด',
                style: TextStyle(color: T.gold, fontSize: 12.5)),
          ),
        ),
      ),
    );

    return [
      Row(
        children: [
          Expanded(child: _label('เนื้อหา')),
          Text('${_count.sheets} แผ่น · ${_count.lines} บรรทัด',
              style: const TextStyle(color: T.goldDim, fontSize: 11.5)),
        ],
      ),
      DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: T.hair),
          borderRadius: BorderRadius.circular(9),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Column(children: kids),
        ),
      ),
      const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'ทุกช่องมีปุ่มวางของตัวเอง ก๊อปจากที่อื่นมาวางทีละช่องได้\n'
          'คำแปลไม่ใส่ก็ได้ บรรทัดไหนเว้นว่างไว้ ตอนอ่านจะไม่แสดงอะไร',
          style: TextStyle(color: T.ash, fontSize: 11.5, height: 1.75),
        ),
      ),
    ];
  }

  Widget _sheetSep(int n) {
    return Container(
      width: double.infinity,
      color: const Color(0xFF120E09),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      child: Text('แผ่น ${_thai(n)}',
          style: const TextStyle(
              fontSize: 9.5, letterSpacing: 1.6, color: Color(0x8FB08A4E))),
    );
  }

  Widget _rowTile(_Row r, int index, int no) {
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 8, 4, 8),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: T.hair)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 11, right: 6),
            child: Text(_thai(no),
                style: const TextStyle(fontSize: 9.5, color: T.goldDeep)),
          ),
          Expanded(
            child: Column(
              children: [
                _cell(r.src,
                    hint: 'พิมพ์หรือวางบทสวดบรรทัดนี้',
                    serif: true,
                    color: const Color(0xFFF4E6C4)),
                const SizedBox(height: 5),
                _cell(r.tr,
                    hint: 'คำแปล (ไม่ใส่ก็ได้)',
                    serif: false,
                    color: const Color(0xFFA8C7B4)),
              ],
            ),
          ),
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: const Icon(Icons.more_vert, size: 18, color: T.goldDim),
            onPressed: () => _rowMenu(index),
          ),
        ],
      ),
    );
  }

  Widget _cell(TextEditingController c,
      {required String hint, required bool serif, required Color color}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            controller: c,
            maxLines: null,
            // ต้อง setState เพราะตัวนับแผ่นกับปุ่มบันทึกอ่านจากช่องพวกนี้
            onChanged: (_) => setState(() => _dirty = true),
            style: TextStyle(
              color: color,
              fontSize: serif ? 14 : 12,
              height: 1.6,
              fontFamily: serif ? T.serif : null,
            ),
            cursorColor: T.gold,
            decoration: InputDecoration(
              isDense: true,
              hintText: hint,
              hintStyle: TextStyle(
                  color: T.goldDeep, fontSize: serif ? 13 : 11.5, height: 1.6),
              filled: true,
              fillColor: const Color(0xFF120E09),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(7),
                borderSide: const BorderSide(color: T.hair),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(7),
                borderSide: const BorderSide(color: T.hairLit),
              ),
            ),
          ),
        ),
        IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          icon: const Icon(Icons.content_paste, size: 14, color: T.goldDim),
          onPressed: () => _pasteInto(c, single: true),
        ),
      ],
    );
  }

  /// เมนูของแถว — ปุ่มขึ้นลงแทนการลากนิ้ว
  void _rowMenu(int i) {
    final first = i == 0;
    final last = i == _rows.length - 1;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: T.panel,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _menuItem(sheet, Icons.arrow_upward, 'เลื่อนขึ้น',
                enabled: !first, onTap: () => _move(i, -1)),
            _menuItem(sheet, Icons.arrow_downward, 'เลื่อนลง',
                enabled: !last, onTap: () => _move(i, 1)),
            _menuItem(sheet, Icons.subdirectory_arrow_right,
                'แทรกบรรทัดใต้บรรทัดนี้',
                onTap: () => setState(() {
                      _rows.insert(i + 1, _Row());
                      _dirty = true;
                    })),
            _menuItem(
              sheet,
              _rows[i].breakAfter ? Icons.link : Icons.insert_page_break,
              _rows[i].breakAfter ? 'ไม่ขึ้นแผ่นใหม่ตรงนี้' : 'ขึ้นแผ่นใหม่ตรงนี้',
              enabled: !last,
              onTap: () => setState(() {
                _rows[i].breakAfter = !_rows[i].breakAfter;
                _dirty = true;
              }),
            ),
            _menuItem(sheet, Icons.delete_outline, 'ลบบรรทัดนี้',
                danger: true,
                enabled: _rows.length > 1,
                onTap: () => setState(() {
                      _rows.removeAt(i).dispose();
                      _dirty = true;
                    })),
          ],
        ),
      ),
    );
  }

  Widget _menuItem(BuildContext sheet, IconData icon, String label,
      {required VoidCallback onTap, bool enabled = true, bool danger = false}) {
    final color = !enabled
        ? T.goldDeep
        : (danger ? T.ember : T.gold);
    return ListTile(
      enabled: enabled,
      leading: Icon(icon, color: color, size: 20),
      title: Text(label,
          style: TextStyle(
              color: !enabled
                  ? T.goldDeep
                  : (danger ? T.ember : T.ivory),
              fontSize: 14)),
      onTap: () {
        Navigator.of(sheet).pop();
        onTap();
      },
    );
  }

  void _move(int i, int d) {
    final j = i + d;
    if (j < 0 || j >= _rows.length) return;
    setState(() {
      final r = _rows.removeAt(i);
      _rows.insert(j, r);
      _dirty = true;
    });
  }

  // ── ส่วนประกอบย่อย ──

  Widget _meter() {
    final c = _count;
    return Container(
      margin: const EdgeInsets.only(top: 9),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        border: Border.all(color: T.hair),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          for (var i = 0; i < c.sheets.clamp(0, 6); i++)
            Container(
              width: 13,
              height: 17,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                color: const Color(0x4D5C4626),
                border: Border.all(color: const Color(0x5CC69E56)),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          if (c.sheets > 6)
            const Padding(
              padding: EdgeInsets.only(right: 6),
              child: Text('…',
                  style: TextStyle(color: Color(0xA6C8A87A), fontSize: 11)),
            ),
          const SizedBox(width: 4),
          Text('${c.sheets} แผ่น · ${c.lines} บรรทัด',
              style: const TextStyle(color: Color(0xFFC8A87A), fontSize: 11)),
        ],
      ),
    );
  }

  Widget _chips() {
    final names = <String>{
      ...widget.store.chantCategories,
      if (_category.isNotEmpty) _category,
    }.toList()
      ..sort((a, b) => a.compareTo(b));

    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        for (final n in names)
          GestureDetector(
            onTap: () => setState(() {
              _category = _category == n ? '' : n;
              _dirty = true;
            }),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: _category == n ? T.hairLit : T.hair),
                color: _category == n
                    ? T.gold.withValues(alpha: 0.08)
                    : Colors.transparent,
              ),
              child: Text(n,
                  style: TextStyle(
                      fontSize: 12.5,
                      color: _category == n ? T.goldLit : T.ash)),
            ),
          ),
        GestureDetector(
          onTap: _newCategory,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: T.hairLit),
            ),
            child: const Text('+ หมวดใหม่',
                style: TextStyle(fontSize: 12.5, color: T.gold)),
          ),
        ),
      ],
    );
  }

  /// ชื่อซ้ำกับหมวดที่มีอยู่ = เข้าไปรวมกับหมวดนั้น ไม่ได้สร้างซ้ำ
  /// เพราะหมวดคือชื่อ ไม่ใช่ของที่มี id แยก
  ///
  /// ★ ห้ามใช้ TextEditingController ในกล่องนี้ ★
  ///
  /// เคยใช้แล้วแอปค้าง — เพราะ dispose() ทันทีที่ showDialog คืนค่า
  /// แต่กล่องยังเล่นอนิเมชันปิดอยู่ TextField จึงยังอ้างถึงคอนโทรลเลอร์
  /// ที่ถูกทิ้งไปแล้ว เกิด exception ซ้ำทุกเฟรมจนจอไม่ตอบสนอง
  ///
  /// เก็บข้อความไว้ในตัวแปรธรรมดาผ่าน onChanged ไม่มีอะไรต้อง dispose
  Future<void> _newCategory() async {
    var typed = '';

    final name = await showDialog<String>(
      context: context,
      builder: (dlg) => AlertDialog(
        backgroundColor: T.panel,
        title: const Text('ตั้งชื่อหมวดใหม่',
            style: TextStyle(color: T.ivory, fontFamily: T.serif)),
        content: TextField(
          autofocus: true,
          textInputAction: TextInputAction.done,
          style: const TextStyle(color: T.ivory, fontFamily: T.serif),
          cursorColor: T.gold,
          decoration: const InputDecoration(
            hintText: 'เช่น สวดก่อนนอน',
            hintStyle: TextStyle(color: T.goldDeep),
            enabledBorder:
                UnderlineInputBorder(borderSide: BorderSide(color: T.hair)),
            focusedBorder:
                UnderlineInputBorder(borderSide: BorderSide(color: T.hairLit)),
          ),
          onChanged: (v) => typed = v,
          onSubmitted: (v) => Navigator.of(dlg).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlg).pop(),
            child: const Text('ยกเลิก', style: TextStyle(color: T.ash)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dlg).pop(typed),
            child: const Text('ใช้หมวดนี้', style: TextStyle(color: T.gold)),
          ),
        ],
      ),
    );

    final v = name?.trim() ?? '';
    if (v.isEmpty || !mounted) return;
    setState(() {
      _category = v;
      _dirty = true;
    });
  }

  void _askLeave() {
    showDialog<void>(
      context: context,
      builder: (dlg) => AlertDialog(
        backgroundColor: T.panel,
        title: const Text('ออกโดยไม่บันทึก', style: TextStyle(color: T.ivory)),
        content:
            const Text('สิ่งที่พิมพ์ไว้จะหายไป', style: TextStyle(color: T.ash)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlg).pop(),
            child: const Text('เขียนต่อ', style: TextStyle(color: T.ash)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dlg).pop();
              Navigator.of(context).pop();
            },
            child: const Text('ออก', style: TextStyle(color: T.ember)),
          ),
        ],
      ),
    );
  }

  Widget _label(String s) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(s, style: const TextStyle(color: T.goldDim, fontSize: 13)),
      );

  Widget _box(TextEditingController c,
      {required String hint, required int lines}) {
    return TextField(
      controller: c,
      maxLines: lines,
      minLines: lines == 1 ? 1 : 3,
      style: const TextStyle(
          color: T.ivory, fontSize: 15, height: 1.85, fontFamily: T.serif),
      cursorColor: T.gold,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle:
            const TextStyle(color: T.goldDeep, fontSize: 13.5, height: 1.85),
        filled: true,
        fillColor: T.shrine,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: T.hair),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: T.hairLit),
        ),
        contentPadding: const EdgeInsets.all(13),
      ),
    );
  }

  String _thai(int n) {
    const d = ['๐', '๑', '๒', '๓', '๔', '๕', '๖', '๗', '๘', '๙'];
    return n.toString().split('').map((c) => d[int.parse(c)]).join();
  }
}
