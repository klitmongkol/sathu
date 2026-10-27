// ═══════════════════════════════════════════════════════════════
//  PATH: lib/save_button.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  ปุ่มบันทึก — ใช้ได้กับเนื้อหาทุกชนิด
//
//  ═══ ทำไมต้องเป็นไฟล์กลาง ═══
//
//  เนื้อหาห้าชนิดอยู่คนละหน้ากัน ถ้าแต่ละหน้าทำปุ่มเอง
//  รูปร่างกับพฤติกรรมจะค่อย ๆ ต่างกันโดยไม่มีใครตั้งใจ
//
//  ★ บันทึกได้ทุกชนิด ไม่มีข้อยกเว้น ★
//
//  บทสวดมนต์ คาถา เสียงธรรม วิปัสสนา กิจกรรม — เก็บเป็นรหัสเหมือนกันหมด
//  หน้าบันทึกจึงแสดงได้ทุกอย่างโดยไม่ต้องรู้ว่าเป็นชนิดไหน
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

import 'prefs.dart';
import 'theme.dart';

class SaveButton extends StatelessWidget {
  final Prefs prefs;
  final String itemId;

  /// ขนาดไอคอน — หัวจอใช้เล็กกว่าในรายการ
  final double size;

  const SaveButton({
    super.key,
    required this.prefs,
    required this.itemId,
    this.size = 19,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: prefs,
      builder: (context, _) {
        final on = prefs.isSaved(itemId);

        return IconButton(
          tooltip: on ? 'เอาออกจากบันทึก' : 'บันทึกไว้',
          onPressed: () {
            prefs.toggleSaved(itemId);

            // บอกให้รู้ว่าเกิดอะไรขึ้น เพราะไอคอนเปลี่ยนสีอย่างเดียว
            // อาจไม่ชัดพอสำหรับคนที่กดพลาด
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    on ? 'เอาออกจากบันทึกแล้ว' : 'เก็บไว้แล้ว',
                    style:
                        const TextStyle(fontSize: 12.5, color: T.ivory),
                  ),
                  backgroundColor: T.shrine,
                  duration: const Duration(milliseconds: 1200),
                ),
              );
          },
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          // ── ที่คั่นหนังสือ ไม่ใช่หัวใจ ──
          //
          // ★ นี่คือแอปธรรมะ ★
          //
          // หัวใจสื่อความชอบส่วนตัวแบบที่ใช้กับเพลงหรือรูปภาพ
          // ซึ่งไม่ตรงกับการเก็บบทสวดไว้ทำต่อ
          //
          // ที่คั่นหนังสือตรงกว่าเพราะเป็นของที่ใช้กับคัมภีร์จริง
          // และสื่อว่า "เก็บไว้กลับมาอ่าน" ไม่ใช่ "ฉันชอบอันนี้"
          icon: Icon(
            on ? Icons.bookmark : Icons.bookmark_border,
            size: size,
            color: on ? T.gold : const Color(0x8CC8A87A),
          ),
        );
      },
    );
  }
}
