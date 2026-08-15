// ═══════════════════════════════════════════════════════════════
//  PATH: lib/screens/pages.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  รวมหน้าที่โครงเหมือนกัน — รายการในหมวด · กำลังโหลด · บันทึก
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';

import '../bundled.dart';
import '../models.dart';
import '../sync.dart';
import '../theme.dart';
import 'home.dart';
import 'player.dart';

String fmtSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / 1048576).toStringAsFixed(1)} MB';
}

// ══════════════ รายการในหมวด ══════════════

class CategoryScreen extends StatelessWidget {
  final SyncEngine engine;
  final KindTile tile;

  const CategoryScreen({super.key, required this.engine, required this.tile});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) {
        final items = (engine.catalog?.items ?? const <CatalogItem>[])
            .where((i) => i.kind == tile.kind)
            .toList()
          ..sort((a, b) => a.order.compareTo(b.order));

        // บทที่ฝังมากับแอป — เปิดได้เลยไม่ต้องโหลด
        return FutureBuilder<List<BundledItem>>(
          future: BundledCatalog.ofKind(tile.kind),
          builder: (context, snap) {
            final bundled = snap.data ?? const <BundledItem>[];

            if (items.isEmpty && bundled.isEmpty) {
              return const Center(
                child: Text('ยังไม่มีเนื้อหาในหมวดนี้',
                    style: TextStyle(color: T.ash, fontSize: 13)),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
              itemCount: bundled.length + items.length,
              itemBuilder: (context, i) => i < bundled.length
                  ? _bundledRow(context, bundled[i])
                  : _row(items[i - bundled.length]),
            );
          },
        );
      },
    );
  }

  /// แถวของบทที่ฝังมากับแอป — พร้อมใช้เสมอ แตะแล้วเข้าหน้าสวดทันที
  Widget _bundledRow(BuildContext context, BundledItem item) {
    return InkWell(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => PlayerScreen(item: item),
      )),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0x12DCAE4E))),
        ),
        child: Row(children: [
          Container(
            width: 6,
            height: 6,
            margin: const EdgeInsets.only(right: 10),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: T.gold,
              boxShadow: [BoxShadow(color: Color(0xAADCAE4E), blurRadius: 6)],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title,
                    style: const TextStyle(fontFamily: T.serif, fontSize: 16)),
                const SizedBox(height: 3),
                Text(
                  [
                    if (item.hasAudio) _dur(item.audioDurationMs),
                    if (item.hasKaraoke) 'คาราโอเกะ',
                    'มากับแอป',
                  ].join(' · '),
                  style: const TextStyle(fontSize: 10.5, color: T.ash),
                ),
              ],
            ),
          ),
          const Icon(Icons.play_arrow, color: T.goldDim, size: 20),
        ]),
      ),
    );
  }

  Widget _row(CatalogItem item) {
    final status = engine.store.statusOf(item);
    final prog = engine.progress[item.id];
    final ready = status == LocalStatus.ready;

    return InkWell(
      onTap: ready || prog != null ? null : () => engine.requestNow(item.id),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0x12DCAE4E))),
        ),
        child: Row(children: [
          // จุดสถานะ — เขียว = พร้อมใช้ · เทา = ยังไม่โหลด
          Container(
            width: 6,
            height: 6,
            margin: const EdgeInsets.only(right: 10),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ready ? T.jade : T.ash.withValues(alpha: 0.5),
              boxShadow: ready
                  ? [BoxShadow(color: T.jade.withValues(alpha: 0.7), blurRadius: 6)]
                  : null,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title,
                    style: const TextStyle(fontFamily: T.serif, fontSize: 16)),
                const SizedBox(height: 3),
                Text(
                  prog != null
                      ? 'กำลังโหลด ${(prog * 100).toStringAsFixed(0)}%'
                      : ready
                          ? [
                              if (item.audio != null)
                                _dur(item.audio!.durationMs),
                              if (item.capabilities.contains('translation'))
                                'มีคำแปล',
                            ].join(' · ')
                          : 'แตะเพื่อโหลด · ${fmtSize(item.totalBytes)}',
                  style: const TextStyle(fontSize: 10.5, color: T.ash),
                ),
                if (prog != null) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: prog,
                      minHeight: 3,
                      backgroundColor: Colors.black.withValues(alpha: 0.4),
                      valueColor: const AlwaysStoppedAnimation(T.gold),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ]),
      ),
    );
  }

  String _dur(int ms) {
    final s = (ms / 1000).round();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }
}

// ══════════════ กำลังโหลด ══════════════

class DownloadsScreen extends StatelessWidget {
  final SyncEngine engine;
  const DownloadsScreen({super.key, required this.engine});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) {
        final pending = engine.pending;
        final offline = engine.message.contains('ไม่สำเร็จ');

        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
          children: [
            if (offline)
              Container(
                padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: T.ember.withValues(alpha: 0.09),
                  border: const Border(
                      left: BorderSide(color: T.ember, width: 2)),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ต่ออินเทอร์เน็ตไม่ได้',
                        style: TextStyle(fontSize: 12)),
                    SizedBox(height: 2),
                    Text('จะโหลดต่อให้เองเมื่อกลับมาออนไลน์',
                        style: TextStyle(fontSize: 10.5, color: T.ash)),
                  ],
                ),
              ),

            if (pending.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 70),
                child: Column(children: [
                  Text('✓',
                      style: TextStyle(
                          fontSize: 34,
                          color: T.jade.withValues(alpha: 0.7))),
                  const SizedBox(height: 12),
                  const Text('เนื้อหาครบแล้ว',
                      style: TextStyle(color: T.ash, fontSize: 13)),
                ]),
              )
            else ...[
              Text(
                '${offline ? "ค้างไว้" : "เหลืออีก"} ${pending.length} รายการ · '
                '${fmtSize(engine.pendingBytes)}',
                style: const TextStyle(fontSize: 11.5, color: T.ash),
              ),
              const SizedBox(height: 8),
              ...pending.map((i) => _row(i, offline)),
              const SizedBox(height: 16),
              if (!offline)
                GestureDetector(
                  onTap: engine.downloadAll,
                  child: Gilt(
                    radius: 3,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: Text('โหลดทั้งหมด (${fmtSize(engine.pendingBytes)})',
                          style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF241A08),
                              fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _row(CatalogItem item, bool offline) {
    final prog = engine.progress[item.id];
    final err = engine.failed[item.id];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0x12DCAE4E))),
      ),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.title,
                  style: const TextStyle(fontFamily: T.serif, fontSize: 15.5)),
              const SizedBox(height: 3),
              Text(
                err ?? fmtSize(item.totalBytes),
                style: TextStyle(
                    fontSize: 10.5, color: err != null ? T.ember : T.ash),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: prog ?? 0,
                  minHeight: 3,
                  backgroundColor: Colors.black.withValues(alpha: 0.4),
                  valueColor: AlwaysStoppedAnimation(
                      offline ? T.ash.withValues(alpha: 0.5) : T.gold),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Text(
          prog != null
              ? '${(prog * 100).toStringAsFixed(0)}%'
              : offline
                  ? 'รอเน็ต'
                  : 'รอคิว',
          style: TextStyle(
            fontSize: prog != null ? 11 : 10,
            color: prog != null ? T.gold : T.ash,
          ),
        ),
      ]),
    );
  }
}

// ══════════════ บันทึก ══════════════

class SavedScreen extends StatelessWidget {
  final SyncEngine engine;
  const SavedScreen({super.key, required this.engine});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) {
        final ready = (engine.catalog?.items ?? const <CatalogItem>[])
            .where((i) => engine.store.statusOf(i) == LocalStatus.ready)
            .toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
          children: [
            const SectionLabel('พร้อมใช้ในเครื่อง'),
            if (ready.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Text('ยังไม่มีอะไรบันทึกไว้',
                      style: TextStyle(color: T.ash, fontSize: 13)),
                ),
              )
            else
              ...ready.map((i) => Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: const BoxDecoration(
                      border:
                          Border(bottom: BorderSide(color: Color(0x12DCAE4E))),
                    ),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(i.title,
                                style: const TextStyle(
                                    fontFamily: T.serif, fontSize: 16)),
                            const SizedBox(height: 3),
                            Text('${i.kindLabel} · v${i.version}',
                                style: const TextStyle(
                                    fontSize: 10.5, color: T.ash)),
                          ],
                        ),
                      ),
                      const Text('♡', style: TextStyle(color: T.ash)),
                    ]),
                  )),
            const SectionLabel('พื้นที่ที่ใช้'),
            Text(fmtSize(engine.usedBytes),
                style: const TextStyle(
                    fontFamily: 'monospace', fontSize: 18, color: T.gold)),
          ],
        );
      },
    );
  }
}
