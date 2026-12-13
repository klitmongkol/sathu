// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/credits.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  ที่มาของสัญลักษณ์จังหวะพิธี
//
//  ★ หน้านี้ไม่ใช่หน้าประดับ ★
//  สัญลักษณ์สองตัวในแอปใช้สัญญาอนุญาตแบบ CC BY ซึ่งบังคับให้ระบุชื่อ
//  ผู้สร้าง การลบหน้านี้หรือลบชื่อออกเท่ากับใช้งานผิดเงื่อนไข
//
//  อีกสองแหล่งไม่บังคับ แต่ใส่ไว้ด้วยกันเพราะเขาก็ให้ของมาเหมือนกัน
//
//  เรียงตามลำดับที่ผู้ใช้เจอจริงในพิธี ไม่ใช่เรียงตามผู้วาด
//  คนที่เปิดหน้านี้มักเปิดเพราะเห็นรูปแล้วสงสัย ไม่ได้มาหาชื่อชุดไอคอน
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme.dart';

/// หนึ่งแหล่งที่มา
class _Source {
  final String name; // ชื่อที่ใช้เรียก
  final String by; // ผู้สร้าง
  final String url; // ที่อยู่ต้นทาง
  final String license; // สัญญาอนุญาต

  const _Source(this.name, this.by, this.url, this.license);

  /// บรรทัดสั้นใต้ชื่อจังหวะ
  String get short => '$name · $license';
}

// ── แหล่งที่มา ──
//
// ★ ข้อมูลทุกบรรทัดมาจากไฟล์ต้นทางของแต่ละชุด ★
// ห้ามแก้ชื่อผู้สร้างหรือสัญญาอนุญาตโดยไม่ได้เปิดต้นทางดูก่อน
const _mingcute = _Source('MingCute', 'MingCute Design',
    'github.com/Richard9394/MingCute', 'Apache 2.0');
const _tabler = _Source(
    'Tabler Icons', 'Paweł Kuna', 'github.com/tabler/tabler-icons', 'MIT');
const _fontAwesome = _Source('Font Awesome Free', 'Dave Gandy',
    'github.com/FortAwesome/Font-Awesome', 'CC BY 4.0');
const _gameIcons =
    _Source('game-icons.net', 'Lorc', 'game-icons.net', 'CC BY 3.0');

/// ลำดับเดียวกับตารางจังหวะใน routine.dart
///
/// ★ เพิ่มสัญลักษณ์ใหม่ในแอปแล้วต้องเพิ่มที่นี่ด้วย ★
/// ไม่งั้นจะมีรูปที่ไม่มีใครรู้ว่ามาจากไหน
const List<(String, String, _Source)> _rows = [
  ('light', 'จุดธูปเทียน', _mingcute),
  ('anjali', 'ประนมมือ', _mingcute),
  ('bow', 'กราบ', _tabler),
  ('stand', 'ยืนขึ้น', _fontAwesome),
  ('sit', 'นั่งลง', _mingcute),
  ('walk', 'เดินเวียนเทียน', _mingcute),
  ('pour_water', 'กรวดน้ำ', _gameIcons),
  ('silence', 'นิ่งภาวนา', _mingcute),
  ('pause', 'เว้นจังหวะ', _mingcute),
];

/// แหล่งทั้งหมดเรียงตามภาระที่สัญญาอนุญาตกำหนด
/// สองตัวแรกบังคับให้ระบุชื่อ สองตัวหลังไม่บังคับ
const List<_Source> _all = [_gameIcons, _fontAwesome, _mingcute, _tabler];

class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: T.voidBg,
      appBar: AppBar(
        backgroundColor: T.panel,
        elevation: 0,
        // ชื่อกดกลับได้ด้วย ไม่ใช่แค่ลูกศร — เหมือนหน้าฉากหลัง
        title: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).maybePop(),
          child: const Text('ที่มาของสัญลักษณ์',
              style: TextStyle(fontFamily: T.serif, fontSize: 17)),
        ),
        iconTheme: const IconThemeData(color: T.ash),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
        children: [
          const Text(
            'สัญลักษณ์จังหวะพิธีในหมวดกิจกรรมทางศาสนา '
            'เป็นผลงานของนักวาดที่เปิดให้ใช้ต่อได้ '
            'ขอบคุณทุกท่านที่แบ่งปัน',
            style: TextStyle(fontSize: 12.5, color: T.ash, height: 1.95),
          ),
          const SizedBox(height: 16),
          for (final (cue, label, src) in _rows) _row(cue, label, src),
          const SizedBox(height: 18),
          const _Divider(),
          const SizedBox(height: 14),
          for (final s in _all) _sourceLine(s),
          const SizedBox(height: 14),
          const Text(
            'ไอคอนทั้งหมดใช้ตามเงื่อนไขของแต่ละสัญญาอนุญาต\n'
            'ย้อมสีให้เข้ากับแอป ไม่ได้ดัดแปลงรูปทรง',
            style: TextStyle(fontSize: 10.5, color: T.goldDim, height: 1.9),
          ),
        ],
      ),
    );
  }

  /// หนึ่งจังหวะ — รูปจริงที่ใช้ในแอป ไม่ใช่รูปตัวอย่าง
  ///
  /// ใช้ไฟล์เดียวกับที่หน้าพิธีเรียก ถ้าวันหลังเปลี่ยนรูป หน้านี้เปลี่ยนตามเอง
  Widget _row(String cue, String label, _Source src) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: T.shrine,
                shape: BoxShape.circle,
                border: Border.all(color: T.hair),
              ),
              child: Center(
                child: SvgPicture.asset(
                  'assets/cue/$cue.svg',
                  width: 30,
                  height: 30,
                  colorFilter: const ColorFilter.mode(
                      Color(0xFFE8C173), BlendMode.srcIn),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(fontSize: 14, color: T.ivory)),
                  const SizedBox(height: 2),
                  Text(src.short,
                      style: const TextStyle(fontSize: 10.5, color: T.ash)),
                ],
              ),
            ),
          ],
        ),
      );

  /// บรรทัดสรุปท้ายหน้า — ชื่อผู้สร้างเต็มกับที่อยู่ต้นทาง
  ///
  /// ★ ชื่อผู้สร้างต้องอยู่ตรงนี้ ★ ย่อเหลือแต่ชื่อชุดไม่ได้
  /// CC BY ระบุว่าต้องให้เครดิตผู้สร้าง ไม่ใช่ให้เครดิตคลัง
  Widget _sourceLine(_Source s) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${s.name} · ${s.by}',
                style: const TextStyle(fontSize: 12, color: T.ivory)),
            const SizedBox(height: 1),
            Text('${s.url} · ${s.license}',
                style: const TextStyle(fontSize: 10, color: T.ash)),
          ],
        ),
      );
}

/// เส้นคั่นบาง ๆ แบบเดียวกับที่ใช้ในหน้าตั้งค่า
class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(color: T.hair),
        child: SizedBox(height: 1, width: double.infinity),
      );
}
