// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/calendar.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  ปฏิทินไทย — ตารางเต็มเดือน เลื่อนดูเดือนอื่นได้
//
//  ═══ ทำไมต้องเป็นตารางเต็มเดือน ═══
//
//  คนไทยเปิดปฏิทินจันทรคติเพื่อดูเลขข้างขึ้นข้างแรมของวันธรรมดาด้วย
//  ไม่ใช่แค่ดูว่าวันพระตรงไหน ทุกช่องจึงต้องมีเลขค่ำกำกับ
//
//  ★ เดือน ๘ หลังต้องแสดงให้ถูก ★
//
//  ปีอธิกมาสมีเดือน ๘ สองครั้ง ครั้งที่สองเซิร์ฟส่งมาเป็น month: 88
//  ห้ามกรองทิ้ง ห้ามแสดงเป็น "เดือน ๘๘"
//  ปี ๒๕๖๙ เป็นปีอธิกมาส เดือน ๘ หลังคือ ๒๒ ก.ค. ถึง ๑๙ ส.ค.
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

import '../calendar.dart';
import '../prefs.dart';
import '../save_button.dart';
import '../sync.dart';
import '../theme.dart';

class CalendarScreen extends StatefulWidget {
  final SyncEngine engine;

  /// ใช้กับปุ่มเก็บบท — บทที่ผูกกับวันก็เก็บได้เหมือนที่อื่น
  final Prefs prefs;

  /// เปิดบทจากรายการที่ผูกไว้กับวัน
  final void Function(String itemId)? onOpenItem;

  const CalendarScreen({
    super.key,
    required this.engine,
    required this.prefs,
    this.onOpenItem,
  });

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  /// เดือนที่กำลังดู
  late DateTime _month;

  /// วันที่แตะเลือกไว้ — null = ยังไม่ได้เลือก
  String? _picked;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _picked = _fmt(now);
  }

  /// แปลงวันเป็นข้อความแบบเดียวกับที่เซิร์ฟส่งมา
  String _fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  void _shift(int months) {
    setState(() {
      _month = DateTime(_month.year, _month.month + months);
      // เปลี่ยนเดือนแล้วยกเลิกวันที่เลือกไว้ ไม่งั้นจะเห็นรายละเอียด
      // ของวันในเดือนอื่นค้างอยู่ข้างล่างตารางของเดือนใหม่
      _picked = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.engine,
      builder: (context, _) {
        final cal = widget.engine.calendar;

        if (cal == null) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                'ยังไม่มีข้อมูลปฏิทิน\nลองซิงก์เมื่อมีเน็ต',
                textAlign: TextAlign.center,
                style: TextStyle(color: T.ash, fontSize: 13, height: 1.7),
              ),
            ),
          );
        }

        final days = cal.month(_month.year, _month.month);
        final picked = _picked == null ? null : cal.dayOf(_picked!);

        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            _monthBar(days),
            _grid(days),
            if (picked != null) _detail(picked),
          ],
        );
      },
    );
  }

  // ══════════════ หัวเดือน ══════════════

  Widget _monthBar(List<CalendarDay> days) {
    // เดือนสากลหนึ่งเดือนคาบเดือนจันทรคติได้สองเดือน
    // บอกไว้ให้ผู้ใช้รู้ว่ากำลังดูเดือนจันทรคติไหนอยู่
    final lunarMonths = <String>{};
    for (final d in days) {
      lunarMonths.add(
          'เดือน ${_thai(d.lunar.displayMonth)}${d.lunar.isLeapMonth ? ' หลัง' : ''}');
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
      child: Row(
        children: [
          _arrow(Icons.chevron_left, () => _shift(-1)),
          Expanded(
            child: Column(
              children: [
                Text(
                  '${_monthName(_month.month)} ${_thai(_month.year + 543)}',
                  style: const TextStyle(
                      fontFamily: T.serif, fontSize: 17, color: T.ivory),
                ),
                if (lunarMonths.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    lunarMonths.join(' · '),
                    style: const TextStyle(
                        fontSize: 9.5, color: Color(0x8CC8A87A)),
                  ),
                ],
              ],
            ),
          ),
          _arrow(Icons.chevron_right, () => _shift(1)),
        ],
      ),
    );
  }

  Widget _arrow(IconData icon, VoidCallback onTap) {
    return IconButton(
      onPressed: onTap,
      // ให้กดง่ายตามขนาดที่ระบบแนะนำ
      constraints: const BoxConstraints(minWidth: 46, minHeight: 46),
      icon: Icon(icon, size: 22, color: const Color(0xFFC8A87A)),
    );
  }

  // ══════════════ ตาราง ══════════════

  Widget _grid(List<CalendarDay> days) {
    if (days.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Text('ไม่มีข้อมูลเดือนนี้',
              style: TextStyle(color: T.ash, fontSize: 12)),
        ),
      );
    }

    // ช่องว่างก่อนวันที่ 1 — weekday ของ Dart คือ 1=จันทร์ 7=อาทิตย์
    // ตารางเริ่มวันอาทิตย์ จึงต้องแปลง
    final first = DateTime(_month.year, _month.month, 1);
    final lead = first.weekday % 7;

    final today = _fmt(DateTime.now());

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Column(
        children: [
          Row(
            children: [
              for (final n in const ['อา', 'จ', 'อ', 'พ', 'พฤ', 'ศ', 'ส'])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      n,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 10, color: Color(0x80C8A87A)),
                    ),
                  ),
                ),
            ],
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 2,
              crossAxisSpacing: 2,
              childAspectRatio: 0.82,
            ),
            itemCount: lead + days.length,
            itemBuilder: (context, i) {
              if (i < lead) return const SizedBox.shrink();
              final day = days[i - lead];
              return _cell(day, isToday: day.date == today);
            },
          ),
        ],
      ),
    );
  }

  Widget _cell(CalendarDay day, {required bool isToday}) {
    final selected = _picked == day.date;
    final n = day.parsed?.day ?? 0;

    // ── จุดบอกชนิดวัน ──
    //
    // ★ วันสำคัญดูจาก major ห้ามเทียบชื่อไทย ★
    //
    // วันพระธรรมดากับวันมาฆบูชาเป็น group: buddha เหมือนกัน
    // ต่างกันแค่ชื่อซึ่งเจ้าของแก้ได้ตลอด
    //
    // วันสำคัญบางวันไม่ใช่วันพระ เช่นวันเข้าพรรษา จึงเช็ค major ก่อน
    Color? dot;
    double dotSize = 5;

    if (day.isMajorDay) {
      dot = T.gold;
      dotSize = 7;
    } else if (day.uposatha) {
      dot = T.gold;
    } else if (day.events.isNotEmpty) {
      dot = T.jade;
    }

    return GestureDetector(
      onTap: () => setState(() => _picked = day.date),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: selected ? T.gold : Colors.transparent,
          // วันนี้มีเส้นล้อม แต่ไม่ทับสีตอนถูกเลือก
          border: isToday && !selected
              ? Border.all(color: const Color(0x8CDCAE4E))
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$n',
              style: TextStyle(
                fontSize: 14,
                color: selected ? const Color(0xFF241A08) : T.ivory,
              ),
            ),
            Text(
              day.lunar.short,
              style: TextStyle(
                fontSize: 8.5,
                height: 1.2,
                color: selected
                    ? const Color(0xBF241A08)
                    : const Color(0x99C8A87A),
              ),
            ),
            const SizedBox(height: 2),
            SizedBox(
              height: 5,
              child: dot == null
                  ? null
                  : Container(
                      width: dotSize,
                      height: dotSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected ? const Color(0xFF241A08) : dot,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // ══════════════ รายละเอียดวัน ══════════════

  Widget _detail(CalendarDay day) {
    final d = day.parsed;

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 14, 14, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xB31C1710),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x29DCAE4E)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                d == null
                    ? day.date
                    : '${d.day} ${_monthName(d.month)}',
                style: const TextStyle(
                    fontFamily: T.serif, fontSize: 19, color: T.ivory),
              ),
              // ป้ายวันพระ — วันสำคัญมีชื่อของตัวเองอยู่ในรายการข้างล่างแล้ว
              // ถ้าใส่ป้ายด้วยจะซ้ำกัน
              if (day.uposatha) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: T.gold,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Text('วันพระ',
                      style:
                          TextStyle(fontSize: 10, color: Color(0xFF241A08))),
                ),
              ],
            ],
          ),

          const SizedBox(height: 4),
          Text(
            day.lunar.text,
            style: const TextStyle(fontSize: 12, color: Color(0xBFC8A87A)),
          ),

          // ── วันสำคัญ ──
          for (final e in day.events) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _groupColor(e.group),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(e.title,
                      style:
                          const TextStyle(fontSize: 13, color: T.ivory)),
                ),
              ],
            ),
          ],

          // ── บทที่ผูกไว้ ──
          //
          // ★ จำนวนไม่เท่ากันในแต่ละวัน ★
          // วันพระธรรมดาอาจได้ ๒ บท วันมาฆบูชาอาจได้ ๖ บท
          // เพราะเซิร์ฟผูกบทกับกฎ วันที่เข้าหลายกฎจึงได้ของรวมกัน
          if (day.practice.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Divider(color: Color(0x24DCAE4E), height: 1),
            const SizedBox(height: 11),
            const Text(
              'บทสำหรับวันนี้',
              style: TextStyle(
                  fontSize: 9.5, letterSpacing: 1.4, color: Color(0x80C8A87A)),
            ),
            const SizedBox(height: 7),
            for (final p in day.practice) _practiceRow(p),
          ],
        ],
      ),
    );
  }

  Widget _practiceRow(DayPractice p) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: GestureDetector(
        onTap: () => widget.onOpenItem?.call(p.id),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: const Color(0x12DCAE4E),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: const Color(0x29DCAE4E)),
          ),
          child: Row(
            children: [
              const Icon(Icons.play_arrow, size: 15, color: Color(0xFFE8C173)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.title,
                        style:
                            const TextStyle(fontSize: 13, color: T.ivory)),
                    const SizedBox(height: 1),
                    Text(
                      _kindName(p.kind),
                      style: const TextStyle(
                          fontSize: 9.5, color: Color(0x80C8A87A)),
                    ),
                  ],
                ),
              ),
              SaveButton(prefs: widget.prefs, itemId: p.id, size: 16),
            ],
          ),
        ),
      ),
    );
  }

  // ══════════════ ตัวช่วย ══════════════

  /// สีตามกลุ่ม — ★ ดูจาก group ไม่ใช่จากชื่อ ★
  ///
  /// ชื่อเป็นข้อความที่เจ้าของแก้ได้ตลอด แต่รหัสกลุ่มคงที่
  Color _groupColor(String group) => switch (group) {
        'buddha' => T.gold,
        'state' => T.jade,
        'chinese' => const Color(0xFFC2643F),
        'christian' => const Color(0xFF7E9BC2),
        _ => T.ash,
      };

  String _kindName(String kind) => switch (kind) {
        'chant' => 'บทสวดมนต์',
        'mantra' => 'คลังบทสวดและคาถา',
        'meditation' => 'วิปัสสนา',
        'routine' => 'กิจกรรมทางศาสนา',
        _ => '',
      };

  String _monthName(int m) => const [
        '',
        'มกราคม',
        'กุมภาพันธ์',
        'มีนาคม',
        'เมษายน',
        'พฤษภาคม',
        'มิถุนายน',
        'กรกฎาคม',
        'สิงหาคม',
        'กันยายน',
        'ตุลาคม',
        'พฤศจิกายน',
        'ธันวาคม',
      ][m.clamp(0, 12)];

  static String _thai(int n) {
    const d = ['๐', '๑', '๒', '๓', '๔', '๕', '๖', '๗', '๘', '๙'];
    return n.toString().split('').map((c) => d[int.parse(c)]).join();
  }
}
