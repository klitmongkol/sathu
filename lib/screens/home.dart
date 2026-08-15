// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/home.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  หน้าหลัก = ประตูเข้าหมวดเนื้อหา
//
//  เป็นตะแกรงเพราะเพิ่มหมวดใหม่ได้ไม่จำกัด
//  ถ้าเอาหมวดไปไว้ที่ footer วันที่มี 9 หมวดจะยัดไม่ลง
//  และต้องรื้อโครงทั้งแอป
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

import '../models.dart';
import '../sync.dart';
import '../theme.dart';

class KindTile {
  final String kind;
  final String glyph;
  final String label;
  final String note;
  const KindTile(this.kind, this.glyph, this.label, this.note);
}

const kindTiles = [
  KindTile('chant', '☸', 'บทสวดมนต์', 'มีคาราโอเกะ'),
  KindTile('mantra', '✦', 'คาถา', 'ว่าตามตัวอักษร'),
  KindTile('talk', '▤', 'ธรรมเทศนา', 'ฟัง + อ่าน'),
  KindTile('meditation', '◯', 'นั่งสมาธิ', 'ตั้งเวลาได้'),
  KindTile('recitation', '✧', 'คำภาวนา', 'ตามลมหายใจ'),
  KindTile('routine', '≡', 'กิจกรรมประจำ', 'ชุดที่ตั้งไว้'),
];

class HomeScreen extends StatelessWidget {
  final SyncEngine engine;
  final void Function(KindTile tile) onOpenKind;

  const HomeScreen({
    super.key,
    required this.engine,
    required this.onOpenKind,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) {
        final items = engine.catalog?.items ?? const <CatalogItem>[];

        // นับจำนวนต่อหมวด — หมวดที่ยังไม่มีเนื้อหาเลยจะซ่อนไทล์
        // ดีกว่าให้กดเข้าไปเจอหน้าว่าง
        final counts = <String, int>{};
        for (final i in items) {
          counts[i.kind] = (counts[i.kind] ?? 0) + 1;
        }
        final visible =
            kindTiles.where((t) => (counts[t.kind] ?? 0) > 0).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
          children: [
            if (engine.lastPlayed != null) ...[
              const SectionLabel('สวดต่อจากเดิม'),
              _continueCard(engine.lastPlayed!),
            ],
            const SectionLabel('หมวดเนื้อหา'),
            if (visible.isEmpty)
              _emptyState()
            else
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 9,
                crossAxisSpacing: 9,
                childAspectRatio: 0.86,
                children: visible
                    .map((t) => _tile(t, counts[t.kind] ?? 0))
                    .toList(),
              ),
          ],
        );
      },
    );
  }

  Widget _continueCard(CatalogItem item) {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: T.hair),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            T.gold.withValues(alpha: 0.13),
            T.shrine.withValues(alpha: 0.75),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('ค้างไว้ล่าสุด',
              style: TextStyle(fontSize: 10, color: T.gold, letterSpacing: 1)),
          const SizedBox(height: 4),
          Text(item.title,
              style: const TextStyle(fontFamily: T.serif, fontSize: 18)),
          const SizedBox(height: 3),
          Text(item.kindLabel,
              style: const TextStyle(fontSize: 10.5, color: T.ash)),
          const SizedBox(height: 10),
          Gilt(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            radius: 2,
            child: const Text('▸ สวดต่อ',
                style: TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF241A08),
                    fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _tile(KindTile t, int count) {
    return Panel(
      onTap: () => onOpenKind(t),
      padding: const EdgeInsets.fromLTRB(6, 13, 6, 10),
      child: Stack(children: [
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: T.giltGradient,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                      color: T.gold.withValues(alpha: 0.24), blurRadius: 13),
                ],
              ),
              child: Text(t.glyph,
                  style: const TextStyle(
                      fontSize: 16, color: Color(0xFF2A1F0C), height: 1)),
            ),
            const SizedBox(height: 8),
            Text(t.label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontFamily: T.serif, fontSize: 13.5, height: 1.3)),
            const SizedBox(height: 2),
            Text(t.note,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 8.5, color: T.ash)),
          ],
        ),
        Positioned(
          top: 0,
          right: 0,
          child: Gilt(
            radius: 8,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            child: Text('$count',
                style: const TextStyle(
                    fontSize: 8,
                    color: Color(0xFF241A08),
                    fontWeight: FontWeight.w600)),
          ),
        ),
      ]),
    );
  }

  Widget _emptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60),
      child: Column(children: [
        Text('๛',
            style: TextStyle(
                fontSize: 40,
                fontFamily: T.serif,
                color: T.ash.withValues(alpha: 0.5))),
        const SizedBox(height: 12),
        const Text('ยังไม่มีเนื้อหา',
            style: TextStyle(color: T.ash, fontSize: 13)),
        const SizedBox(height: 6),
        const Text('ลองเชื่อมต่ออินเทอร์เน็ตแล้วซิงก์ใหม่',
            style: TextStyle(color: T.ash, fontSize: 11)),
      ]),
    );
  }
}
