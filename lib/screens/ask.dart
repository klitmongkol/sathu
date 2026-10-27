// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/ask.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  สนทนาธรรมกับ AI
//
//  ═══ ยังไม่มีเส้นทางให้ถาม ═══
//
//  ★ /v1/ask ยังไม่มีอยู่จริง ★
//
//  หน้านี้ทำโครงไว้ก่อนตามที่ฝั่งเซิร์ฟอนุญาต แต่ยังส่งคำถามไม่ได้
//  ★ ห้ามเดารูปแบบ request/response ขึ้นมาเอง ★ รอเอกสารรอบหน้า
//
//  ═══ สองบทบาทที่ต้องแยกให้ขาด ═══
//
//  ★ ข้อความของระบบต้องหน้าตาไม่เหมือนคำตอบของ AI ★
//
//  ถ้าทำเป็นฟองข้อความเหมือนกัน ผู้ใช้จะเข้าใจว่า AI เป็นคนปฏิเสธเขา
//  ทั้งที่ AI ไม่เคยเห็นคำถามนั้นด้วยซ้ำ — ตัวคั่นทำงานก่อนถึง AI
//
//  ระบบ = แถบเต็มกว้าง จัดกลาง ไม่มีหาง ไม่มีไอคอน
//  ผู้ช่วย = ฟองชิดซ้าย มีหางและไอคอน
//  ผู้ใช้ = ฟองชิดขวา สีทอง
//
//  ═══ ไม่เก็บบทสนทนาที่ไหนเลย ═══
//
//  เซิร์ฟไม่มีคอลัมน์เก็บเนื้อหาและจะไม่มี
//  ฝั่งแอปเก็บไว้ในหน่วยความจำเท่านั้น ปิดแอปแล้วลืมหมด
//  ★ ห้ามเขียนลงเครื่อง ★ ผู้ใช้อาจถามเรื่องส่วนตัวมาก
// ═══════════════════════════════════════════════════════════════

import 'dart:math';

import 'package:flutter/material.dart';

import '../sync.dart';
import '../theme.dart';

/// ใครเป็นคนพูด
enum Speaker {
  /// ผู้ใช้
  user,

  /// โมเดล — ตอบจริง เสียเงินจริง
  assistant,

  /// เซิร์ฟเวอร์ — ข้อความเขียนไว้ล่วงหน้า ไม่เสียเงิน
  ///
  /// ★ ไม่ใช่ AI ★ ต้องแสดงต่างจากคำตอบของ AI เสมอ
  system,
}

/// หนึ่งข้อความในบทสนทนา
class ChatLine {
  final Speaker who;
  final String text;

  /// ข้อความระบบแบบเตือน เช่นงบหมด — ใช้สีต่างจากแบบปกติ
  final bool warn;

  const ChatLine(this.who, this.text, {this.warn = false});
}

class AskScreen extends StatefulWidget {
  final SyncEngine engine;

  const AskScreen({super.key, required this.engine});

  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _rng = Random();

  /// บทสนทนา — อยู่ในหน่วยความจำเท่านั้น
  final List<ChatLine> _lines = [];

  /// จำนวนตัวอักษรที่พิมพ์ได้
  ///
  /// ตัวคั่นฝั่งเซิร์ฟดักที่ 500 ตัว บอกไว้ก่อนดีกว่าให้พิมพ์จบแล้วโดนดัก
  static const _maxChars = 500;

  @override
  void initState() {
    super.initState();
    _greet();
    _input.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// อ่านข้อความของบทบาทระบบจากสวิตช์ฟีเจอร์
  ///
  /// ★ เจ้าของตั้งไว้หลายบรรทัด ระบบสุ่มมาหนึ่งบรรทัด ★
  ///
  /// ที่ต้องสุ่มเพราะคนหนึ่งคนจะโดนดักหลายครั้งในนาทีเดียว
  /// ประโยคเดิมเป๊ะทุกครั้งดูเหมือนเครื่องจักรพัง
  ///
  /// ★ ไม่มีค่าหรือค่าว่าง = ไม่แสดงอะไรเลย ★
  ///
  /// ห้ามใส่ข้อความสำรองในแอป เพราะแก้จากหลังบ้านไม่ได้
  /// แล้ววันหนึ่งมันจะขัดกับที่เจ้าของตั้งไว้
  /// ── คำถามตัวอย่างสำหรับชิป ──
  ///
  /// ★ ใช้ทุกบรรทัด ไม่สุ่มเหมือนข้อความอื่น ★
  ///
  /// จำนวนไม่คงที่ เจ้าของเพิ่มลบได้ตลอด ตอนนี้หกอัน อาจเป็นสามหรือสิบวันหน้า
  ///
  /// ★ แสดงตามลำดับที่เจ้าของเรียงไว้ ห้ามเรียงใหม่ตามตัวอักษร ★
  ///
  /// ★ ไม่มีคีย์หรือว่าง = ไม่แสดงแถบชิปเลย ★
  /// ห้ามใส่คำถามสำรองในแอป เพราะแก้ไม่ได้จากหลังบ้าน
  /// และคำถามที่ฝังไว้อาจไม่ผ่านตัวคั่น ซึ่งจะกลายเป็นกับดัก
  ///
  /// ทุกบรรทัดผ่านตัวคั่นแล้วตั้งแต่ตอนเจ้าของกดบันทึก แอปไม่ต้องกรองซ้ำ
  List<String> _examples() {
    final raw = widget.engine.features.config<String>('ai', 'examples');
    if (raw == null) return const [];

    return raw
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  String? _sysLine(String field) {
    final raw = widget.engine.features.config<String>('ai', field);
    if (raw == null) return null;

    final lines = raw
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    if (lines.isEmpty) return null;
    return lines[_rng.nextInt(lines.length)];
  }

  void _greet() {
    final text = _sysLine('sys_welcome');
    if (text != null) _lines.add(ChatLine(Speaker.system, text));
    _showChips = true;
  }

  void _reset() {
    setState(() {
      _lines.clear();
      final text = _sysLine('sys_reset');
      if (text != null) _lines.add(ChatLine(Speaker.system, text));
      _showChips = true;
    });
  }

  void _confirmReset() {
    // ถามก่อนเพราะกดพลาดแล้วบทสนทนาหายหมด กู้คืนไม่ได้
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: T.panel,
        title: const Text('เริ่มการสนทนาใหม่',
            style: TextStyle(fontSize: 16, color: T.ivory)),
        content: const Text('เรื่องที่คุยไว้จะไม่ถูกจำต่อ',
            style: TextStyle(fontSize: 13, color: Color(0x99C8A87A))),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('ยกเลิก', style: TextStyle(color: T.ash)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _reset();
            },
            child: const Text('เริ่มใหม่', style: TextStyle(color: T.gold)),
          ),
        ],
      ),
    );
  }

  /// กำลังรอคำตอบอยู่ไหม
  bool _waiting = false;

  /// แสดงชิปคำถามตัวอย่างอยู่ไหม
  ///
  /// โผล่สามจังหวะ — เปิดหน้าครั้งแรก · กดเริ่มใหม่ · ถูกดักเพราะนอกเรื่อง
  ///
  /// ★ จังหวะที่สามสำคัญที่สุด ★
  /// เพราะผู้ใช้เพิ่งพลาดและยังไม่รู้ว่าถามอะไรได้
  /// ถ้าไม่มีทางออกให้ตรงนั้น เขาจะสรุปว่าทั้งหมวดใช้ไม่ได้แล้วเลิกใช้
  bool _showChips = false;

  Future<void> _send() => _sendText(_input.text);

  Future<void> _sendText(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || _waiting) return;

    setState(() {
      _lines.add(ChatLine(Speaker.user, text));
      _input.clear();
      _waiting = true;
      _showChips = false;
    });
    _scrollToEnd();

    try {
      final res = await widget.engine.ask(text, history: _history());
      if (!mounted) return;

      setState(() {
        _waiting = false;
        _lines.addAll(_readAnswer(res));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _waiting = false;
        _lines.add(ChatLine(Speaker.system, _errorText(e), warn: true));
      });
    }

    _scrollToEnd();
  }

  /// ── ประวัติที่ส่งไปกับคำถาม ──
  ///
  /// ★ เซิร์ฟไม่เคยจำอะไร แอปเป็นคนถือทั้งหมด ★
  ///
  /// ส่งแค่สองคู่ล่าสุดเพราะเซิร์ฟตัดเหลือเท่านั้นอยู่แล้ว
  /// และยิ่งส่งมากยิ่งแพง เพราะโทเคนขาเข้าเพิ่มทุกคู่
  ///
  /// นับเฉพาะคู่ที่ผู้ใช้ถามแล้ว AI ตอบ — ข้ามข้อความระบบทั้งหมด
  /// เพราะนั่นไม่ใช่บทสนทนา
  List<Map<String, String>> _history() {
    final pairs = <Map<String, String>>[];

    for (var i = 0; i < _lines.length - 1; i++) {
      final q = _lines[i];
      final a = _lines[i + 1];
      if (q.who == Speaker.user && a.who == Speaker.assistant) {
        pairs.add({'q': q.text, 'a': a.text});
      }
    }

    // เอาสองคู่ท้ายสุด
    return pairs.length <= 2 ? pairs : pairs.sublist(pairs.length - 2);
  }

  /// ── อ่านคำตอบจากเซิร์ฟ ──
  ///
  /// สเปคยืนยันแล้ว — ดูที่ `ok` เป็นหลัก
  ///
  /// `true` มีคำตอบ · `false` ไม่มี แล้วอ่าน `reason` กับ `message` ต่อ
  ///
  /// คืนเป็นลิสต์เพราะกรณีเรื่องหนักได้สองข้อความ — คำตอบกับหมายเหตุ
  List<ChatLine> _readAnswer(Map<String, dynamic> res) {
    final ok = res['ok'] == true;
    final reason = res['reason'] as String?;
    final message = res['message'] as String?;

    // ── ไม่มีคำตอบ ──
    //
    // ★ แสดงเป็นแถบระบบเสมอ ไม่ใช่ฟองของ AI ★
    //
    // ทุกกรณีในนี้ AI ไม่เคยเห็นคำถามเลย ตัวคั่นทำงานก่อนถึงโมเดล
    // ถ้าทำเป็นฟอง ผู้ใช้จะเข้าใจว่า AI เป็นคนปฏิเสธเขา
    if (!ok) {
      final text = (message != null && message.trim().isNotEmpty)
          ? message.trim()
          : _fallbackText(reason);

      // ── เปิดชิปเมื่อถูกดักเพราะนอกเรื่อง ──
      //
      // ครอบทั้ง off_topic ที่ตัวคั่นดัก และ out_of_scope ที่โมเดลตัดสิน
      // สำหรับผู้ใช้มันคือเรื่องเดียวกัน — ถามนอกกรอบ
      //
      // ที่ต้องมีทางออกตรงนี้ เพราะเขาเพิ่งพลาดและยังไม่รู้ว่าถามอะไรได้
      _showChips = reason == 'off_topic' || reason == 'out_of_scope';

      return [
        ChatLine(
          Speaker.system,
          text,
          // สีเตือนเฉพาะกรณีที่วันนี้ทำอะไรต่อไม่ได้แล้ว
          // ถูกดักเป็นเรื่องปกติที่ถามใหม่ได้ ไม่ต้องทำให้ตกใจ
          // สีเตือนเฉพาะกรณีที่วันนี้ทำอะไรต่อไม่ได้แล้ว หรือระบบมีปัญหา
          //
          // ถูกดักกับยิงถี่เป็นเรื่องปกติที่ลองใหม่ได้ ไม่ต้องทำให้ตกใจ
          warn: reason == 'budget' ||
              reason == 'quota' ||
              reason == 'closed' ||
              reason == 'upstream' ||
              reason == 'bad_request',
        ),
      ];
    }

    // ── มีคำตอบ ──
    final answer = (res['answer'] as String?)?.trim() ?? '';

    if (answer.isEmpty) {
      final keys = res.keys.where((k) => k != '_status').join(', ');
      return [
        ChatLine(
          Speaker.system,
          'เซิร์ฟตอบว่าสำเร็จแต่ไม่มีคำตอบ\nคีย์ที่ได้: $keys',
          warn: true,
        ),
      ];
    }

    // ตอบได้แล้วก็ไม่ต้องเสนอคำถามตัวอย่างอีก
    _showChips = false;

    final out = <ChatLine>[ChatLine(Speaker.assistant, answer)];

    // ── หมายเหตุกรณีเรื่องหนัก ──
    //
    // ★ ต้องแยกเป็นแถบระบบ ห้ามต่อท้ายในฟองเดียวกัน ★
    //
    // มันเป็นเสียงของระบบ ไม่ใช่คำพูดของผู้ช่วย
    // ถ้ารวมเป็นก้อนเดียว ผู้ใช้จะเข้าใจว่า AI พูดประโยคนั้น
    //
    // ★ เป็น null ได้ ★ ตอนนี้ยังเป็น null จริงเพราะเจ้าของยังไม่ได้ตั้ง
    final note = (res['note'] as String?)?.trim();
    if (note != null && note.isNotEmpty) {
      out.add(ChatLine(Speaker.system, note, warn: true));
    }

    // เตือนเมื่อโควตาใกล้หมด
    //
    // ไม่ขึ้นตัวเลขค้างไว้ตลอด เพราะการนับถอยหลังทำให้คนไม่กล้าถาม
    // ซึ่งขัดกับเจตนาของหมวดนี้
    final left = (res['quota_left'] as num?)?.toInt();
    if (left != null && left > 0 && left <= 2) {
      out.add(ChatLine(Speaker.system, 'วันนี้ถามได้อีก $left ครั้ง'));
    }

    return out;
  }

  /// ข้อความสำรองเมื่อเซิร์ฟไม่ได้ส่ง `message` มา
  ///
  /// ★ ใช้เฉพาะตอนที่ไม่มีเท่านั้น ★
  /// ปกติเซิร์ฟเป็นคนกำหนดข้อความทั้งหมด เพราะเจ้าของแก้ได้จากหลังบ้าน
  ///
  /// `empty` ส่ง `message` เป็นสตริงว่างมาโดยตั้งใจ จึงตกมาถึงตรงนี้
  String _fallbackText(String? reason) => switch (reason) {
        'off_topic' => 'ตอบได้เฉพาะเรื่องธรรมะและการปฏิบัติ',
        // ★ ตัวนี้กินโควตา ต่างจาก off_topic ★
        //
        // ตัวคั่นปล่อยผ่านเพราะเจอคำที่เกี่ยว แต่โมเดลอ่านทั้งประโยคแล้วตัดสินว่าไม่ใช่
        // เงินจ่ายไปแล้วจริง จึงนับโควตา
        //
        // ★ ห้ามคำนวณโควตาเอง ให้เชื่อ quota_left ที่ส่งมาเสมอ ★
        'out_of_scope' => 'ตอบได้เฉพาะเรื่องธรรมะและการปฏิบัติ',
        'too_long' => 'คำถามยาวเกินไป ลองเขียนให้สั้นลง',
        'empty' => 'ยังไม่ได้พิมพ์คำถาม',
        'budget' => 'วันนี้สนทนาครบแล้ว พรุ่งนี้กลับมาใหม่ได้',
        'quota' => 'วันนี้คุณถามครบจำนวนแล้ว',
        'too_fast' => 'ถามเร็วไปหน่อย รอสักครู่แล้วลองใหม่',
        'closed' => 'ตอนนี้ปิดให้บริการอยู่',
        'upstream' => 'ตอนนี้ตอบไม่ได้ ลองใหม่อีกครั้ง',
        // 422 — แอปส่งคำขอผิดรูปแบบ ผู้ใช้ไม่ได้ทำอะไรผิด
        // เกิดได้เมื่อรหัสเครื่องเสียหรือคำถามหายระหว่างทาง
        'bad_request' => 'ส่งคำถามไม่สำเร็จ ลองใหม่อีกครั้ง',
        _ => 'ยังตอบคำถามนี้ไม่ได้',
      };

  /// ── ข้อความเมื่อยิงไม่สำเร็จ ──
  ///
  /// ★ ต้องบอกให้ตรงว่าติดตรงไหน ★
  ///
  /// "เกิดข้อผิดพลาด" เฉย ๆ ทำให้ไล่หาสาเหตุไม่ได้เลย
  String _errorText(Object e) {
    final s = e.toString();

    if (s.contains('TimeoutException')) {
      // เซิร์ฟตัดเองที่ 20 วินาทีแล้วตอบ 502
      // ถ้ามาถึงตรงนี้แปลว่าเน็ตช้ามาก ไม่ใช่โมเดลคิดนาน
      return 'เน็ตช้าเกินไป ลองใหม่อีกครั้ง';
    }
    if (s.contains('SocketException') || s.contains('Failed host')) {
      return 'ต่อเซิร์ฟไม่ได้ ตรวจอินเทอร์เน็ต';
    }
    if (s.contains('HTML')) {
      return 'เซิร์ฟตอบผิดรูปแบบ\n$s';
    }
    return 'ยิงไม่สำเร็จ\n$s';
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // ── ไม่มี Scaffold และไม่มี BackBar ──
    //
    // ★ หน้านี้แสดงอยู่ในเปลือกหลัก ไม่ใช่หน้าที่ push ทับ ★
    //
    // เปลือกมีหัวจอกับปุ่มกลับให้อยู่แล้ว ถ้าใส่ของตัวเองจะซ้อนกันสองชั้น
    // และปุ่มกลับของหน้านี้จะไปปิดทั้งแอปแทนที่จะกลับหน้าหลัก
    //
    // แถบเริ่มใหม่จึงอยู่ในเนื้อหาแทน
    return Column(
      children: [
        _resetBar(),
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
            // เผื่อหนึ่งแถวท้ายสุด — จุดกำลังพิมพ์ หรือชิปคำถามตัวอย่าง
            itemCount: _lines.length + (_waiting || _chipsVisible ? 1 : 0),
            itemBuilder: (context, i) {
              if (i < _lines.length) return _bubble(_lines[i]);
              return _waiting ? _typing() : _chips();
            },
          ),
        ),

        _composer(),
      ],
    );
  }

  /// แถบเริ่มใหม่
  ///
  /// อยู่ในเนื้อหาเพราะหัวจอเป็นของเปลือกหลัก
  /// ซ่อนตอนยังไม่มีอะไรให้ล้าง — ปุ่มที่กดแล้วไม่เกิดอะไรคือปุ่มเสีย
  Widget _resetBar() {
    if (_lines.length < 2) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
      child: Align(
        alignment: Alignment.centerRight,
        child: GestureDetector(
          onTap: _confirmReset,
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0x33C8A87A)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.refresh, size: 13, color: Color(0x99C8A87A)),
                SizedBox(width: 6),
                Text('เริ่มใหม่',
                    style:
                        TextStyle(fontSize: 11.5, color: Color(0x99C8A87A))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bubble(ChatLine line) => switch (line.who) {
        Speaker.system => _systemBar(line),
        Speaker.user => _userBubble(line.text),
        Speaker.assistant => _assistantBubble(line.text),
      };

  /// แถบข้อความระบบ
  ///
  /// ★ ต้องไม่เหมือนฟองคำพูด ★
  ///
  /// เต็มความกว้าง จัดกลาง ไม่มีหางชี้ไปทางใคร
  /// ผู้ใช้จึงเห็นได้ว่านี่ไม่ใช่คำพูดของใครคนหนึ่ง แต่เป็นข้อความของระบบ
  Widget _systemBar(ChatLine line) {
    final warn = line.warn;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: warn ? const Color(0x21C2643F) : const Color(0x17C8A87A),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: warn ? const Color(0x4DC2643F) : const Color(0x33C8A87A),
          ),
        ),
        child: Text(
          line.text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            height: 1.65,
            color: warn ? const Color(0xFFE39B78) : const Color(0xE6DCCDB2),
          ),
        ),
      ),
    );
  }

  /// มีชิปให้แสดงจริงไหม
  ///
  /// ต้องทั้งเปิดอยู่และมีคำถามจากเซิร์ฟ
  /// ไม่มีคำถามก็ไม่แสดงแถบเปล่า
  bool get _chipsVisible => _showChips && _examples().isNotEmpty;

  /// ── ชิปคำถามตัวอย่าง ──
  ///
  /// กดแล้วยิงเลย ไม่เติมลงช่องพิมพ์
  ///
  /// เพราะผู้ใช้กดเพราะอยากถามคำถามนั้น การให้กดส่งอีกทีเป็นขั้นตอนเกิน
  /// และตอนที่เขาเพิ่งถูกดัก ยิ่งต้องให้ได้คำตอบเร็วที่สุด
  Widget _chips() {
    final list = _examples();

    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 4),
      child: Wrap(
        spacing: 7,
        runSpacing: 7,
        alignment: WrapAlignment.center,
        children: [
          for (final q in list)
            GestureDetector(
              onTap: _waiting ? null : () => _sendText(q),
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.78,
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0x4DDCAE4E)),
                ),
                child: Text(
                  q,
                  // ★ อย่าคิดว่าคำถามจะสั้นเสมอ ★
                  // ยาวเกินให้ตัด ไม่ใช่ดันเลย์เอาต์แตก
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12, height: 1.4, color: T.gold),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// จุดกำลังพิมพ์ระหว่างรอคำตอบ
  ///
  /// อยู่ในฟองแบบเดียวกับคำตอบ เพื่อให้เห็นว่าคำตอบจะมาตรงนี้
  Widget _typing() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            margin: const EdgeInsets.only(right: 8, top: 2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0x24DCAE4E),
              border: Border.all(color: const Color(0x4DDCAE4E)),
            ),
            alignment: Alignment.center,
            child: const Text('☸',
                style: TextStyle(fontSize: 12, color: T.gold)),
          ),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: const Color(0xE61C1710),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(16),
                bottomLeft: Radius.circular(16),
                bottomRight: Radius.circular(16),
              ),
              border: Border.all(color: const Color(0x24DCAE4E)),
            ),
            child: const SizedBox(
              width: 34,
              height: 8,
              child: _Dots(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _userBubble(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.76,
              ),
              padding:
                  const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: const BoxDecoration(
                color: Color(0xE6DCAE4E),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(4),
                ),
              ),
              child: Text(
                text,
                style: const TextStyle(
                    fontSize: 13.5, height: 1.6, color: Color(0xFF241A08)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _assistantBubble(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ไอคอนบอกว่าเป็นผู้ช่วย — แถบระบบไม่มีอันนี้
          Container(
            width: 26,
            height: 26,
            margin: const EdgeInsets.only(right: 8, top: 2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0x24DCAE4E),
              border: Border.all(color: const Color(0x4DDCAE4E)),
            ),
            alignment: Alignment.center,
            child: const Text('☸',
                style: TextStyle(fontSize: 12, color: T.gold)),
          ),
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.74,
              ),
              padding:
                  const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xE61C1710),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(16),
                ),
                border: Border.all(color: const Color(0x24DCAE4E)),
              ),
              child: Text(
                text,
                style: const TextStyle(
                    fontSize: 13.5, height: 1.7, color: T.ivory),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _composer() {
    final len = _input.text.characters.length;
    final over = len > _maxChars;

    // กันกดส่งซ้ำระหว่างรอคำตอบ
    // ไม่งั้นจะยิงเซิร์ฟหลายรอบและเปลืองงบของเจ้าของ
    //
    // ★ ชื่อ canSend ไม่ใช่ blocked ★
    // เพราะ blocked ในไฟล์นี้แปลว่าคำถามถูกตัวคั่นดัก คนละเรื่องกัน
    final canSend = len > 0 && !over && !_waiting;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0x14DCAE4E))),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0x12DCAE4E),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: over
                          ? const Color(0x66C2643F)
                          : const Color(0x38DCAE4E),
                    ),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  child: TextField(
                    controller: _input,
                    maxLines: 4,
                    minLines: 1,
                    style: const TextStyle(
                        fontSize: 13.5, height: 1.5, color: T.ivory),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 9),
                      hintText: 'ถามเรื่องธรรมะ…',
                      hintStyle: TextStyle(
                          fontSize: 13.5, color: Color(0x73ECE2CF)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: canSend ? _send : null,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: canSend
                        ? const RadialGradient(
                            center: Alignment(-0.24, -0.36),
                            colors: [Color(0xFFF3DCA4), Color(0xFFC08F35)],
                          )
                        : null,
                    color: canSend ? null : const Color(0x1FC8A87A),
                  ),
                  child: Icon(
                    Icons.send,
                    size: 17,
                    color: canSend
                        ? const Color(0xFF241A08)
                        : const Color(0x59F2E2C2),
                  ),
                ),
              ),
            ],
          ),

          // ── ตัวนับตัวอักษร ──
          //
          // โผล่เมื่อเริ่มพิมพ์เท่านั้น จอว่างจะได้ไม่รก
          //
          // มีไว้เพราะตัวคั่นฝั่งเซิร์ฟดักที่ 500 ตัว
          // บอกก่อนดีกว่าให้พิมพ์จบแล้วโดนดักโดยไม่รู้ว่าเพราะอะไร
          if (len > 0)
            Padding(
              padding: const EdgeInsets.only(top: 5, right: 52),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  '$len / $_maxChars',
                  style: TextStyle(
                    fontSize: 9.5,
                    color: over
                        ? const Color(0xFFC2643F)
                        : const Color(0x66C8A87A),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// จุดสามจุดกระพริบไล่กัน
class _Dots extends StatefulWidget {
  const _Dots();

  @override
  State<_Dots> createState() => _DotsState();
}

class _DotsState extends State<_Dots> with SingleTickerProviderStateMixin {
  late final AnimationController _ctl;

  @override
  void initState() {
    super.initState();
    _ctl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctl,
      builder: (context, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(3, (i) {
            // ไล่กันทีละจุด ไม่กระพริบพร้อมกัน
            final t = ((_ctl.value - i * 0.22) % 1).clamp(0.0, 1.0);
            final on = t < 0.4 ? t / 0.4 : (1 - (t - 0.4) / 0.6).clamp(0.0, 1.0);

            return Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color.lerp(
                    const Color(0x33C8A87A), T.gold, on * 0.9),
              ),
            );
          }),
        );
      },
    );
  }
}
