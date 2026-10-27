// ═══════════════════════════════════════════════════════════════
//  PATH: lib/back_bar.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  แถบหัวจอที่กดกลับได้ทั้งแถบ
//
//  ═══ ทำไมต้องมีไฟล์นี้ ═══
//
//  เดิมแต่ละหน้าทำปุ่มกลับเอง และกดได้เฉพาะตัวลูกศรซึ่งกว้าง 36 พิกเซล
//  เล็กเกินไปสำหรับนิ้วผู้ใหญ่ โดยเฉพาะผู้ใช้สูงอายุที่เป็นกลุ่มหลัก
//
//  มาตรฐานที่ระบบปฏิบัติการแนะนำคือ 48 และงานวิจัยเรื่องนิ้วมือบอกว่า
//  ปลายนิ้วผู้ใหญ่กว้างราว 45–57 พิกเซลบนจอมือถือทั่วไป
//
//  ★ ชื่อหน้าที่อยู่ข้าง ๆ ก็กดได้ ★
//
//  พื้นที่กดจึงกลายเป็นเกือบเต็มความกว้างจอ แทนที่จะเป็นสี่เหลี่ยมเล็ก ๆ มุมซ้าย
//  และผู้ใช้ที่เล็งไม่แม่นจะยังกดโดนอยู่ดี
//
//  ★ แตะแล้วต้องเห็นว่าแตะโดน ★
//
//  ทั้งลูกศรและชื่อสว่างขึ้นพร้อมกันขณะนิ้วยังแตะอยู่
//  ไม่ใช่วงกลมกระเพื่อมแบบมาตรฐาน เพราะหน้าพวกนี้เป็นพื้นมืดและเนื้อหาศาสนา
//  การเรืองแสงทองเข้ากับธีมมากกว่า
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

import 'theme.dart';

class BackBar extends StatefulWidget {
  /// ชื่อหน้า — กดได้เหมือนลูกศร
  final String title;

  /// บรรทัดรองใต้ชื่อ เช่นชื่อรองของบท
  final String? subtitle;

  /// สิ่งที่จะทำเมื่อกด — ไม่ส่งมาก็ถอยกลับหน้าก่อนหน้า
  ///
  /// หน้าที่ต้องถามก่อนออก เช่นวิปัสสนาที่กำลังปฏิบัติอยู่ ส่งฟังก์ชันของตัวเองมา
  final VoidCallback? onBack;

  /// ปุ่มมุมขวา เช่นปุ่มคำแปลหรือปุ่มทดสอบเสียง
  final Widget? action;

  /// ใช้แบบอักษรหัวคัมภีร์ไหม
  final bool serif;

  const BackBar({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.action,
    this.serif = true,
  });

  @override
  State<BackBar> createState() => _BackBarState();
}

class _BackBarState extends State<BackBar> {
  bool _down = false;

  void _go() {
    if (widget.onBack != null) {
      widget.onBack!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    // สีตอนแตะกับตอนปกติ
    final iconColor =
        _down ? const Color(0xFFF8E3AE) : const Color(0xFFC8A87A);
    final titleColor =
        _down ? const Color(0xFFFFF3D6) : const Color(0xFFF2E2C2);

    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 8, 12, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: GestureDetector(
              // opaque = กดโดนแม้ตรงที่ว่างระหว่างลูกศรกับตัวหนังสือ
              behavior: HitTestBehavior.opaque,
              onTap: _go,
              onTapDown: (_) => setState(() => _down = true),
              onTapUp: (_) => setState(() => _down = false),
              onTapCancel: () => setState(() => _down = false),
              child: Padding(
                // สูงอย่างน้อย 48 ตามที่ระบบแนะนำ
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 110),
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        // วงกลมจาง ๆ ตอนแตะ บอกจุดที่นิ้วอยู่
                        color: _down
                            ? const Color(0x24DCAE4E)
                            : Colors.transparent,
                      ),
                      child: Icon(Icons.chevron_left,
                          size: 25, color: iconColor),
                    ),
                    const SizedBox(width: 2),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: widget.serif ? T.serif : null,
                                fontSize: 15,
                                height: 1.3,
                                color: titleColor,
                              ),
                            ),
                            if (widget.subtitle != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                widget.subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: _down
                                      ? const Color(0xCCC8A87A)
                                      : const Color(0x99C8A87A),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ปุ่มมุมขวาอยู่นอกพื้นที่กดกลับ ไม่งั้นกดปุ่มนั้นแล้วจะถอยกลับด้วย
          if (widget.action != null) widget.action!,
        ],
      ),
    );
  }
}
