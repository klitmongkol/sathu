// ═══════════════════════════════════════════════════════════════
//  PATH: lib/sync.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  ตัวซิงก์ — หัวใจของฝั่งมือถือ
//
//  ลำดับที่ห้ามสลับ (ตกลงกันไว้ตอนออกแบบ)
//    1. โหลดลงชื่อชั่วคราว .part
//    2. ตรวจ sha256 ให้ตรงกับที่ list บอก
//    3. เปลี่ยนเป็นชื่อจริง
//    4. อัปเดตบันทึกในเครื่องให้ชี้เวอร์ชันใหม่
//    5. ค่อยลบของเก่า
//
//  ห้ามลบของเก่าก่อนขั้นที่ 4 เด็ดขาด
//  ถ้าเน็ตหลุดตอนขั้น 1–2 แล้วลบไปแล้ว ผู้ใช้จะเหลือบทที่เปิดไม่ได้
//  ทั้งที่เมื่อกี้ยังสวดได้อยู่ — พังกว่าเดิม
// ═══════════════════════════════════════════════════════════════

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'models.dart';
import 'storage.dart';

class SyncEngine extends ChangeNotifier {
  final Storage store = Storage();
  final http.Client _client = http.Client();

  Catalog? catalog;
  String message = 'ยังไม่ได้ซิงก์';
  bool busy = false;

  /// id → ความคืบหน้า 0..1 ของรายการที่กำลังโหลด
  final Map<String, double> progress = {};

  /// id → ข้อความ error ถ้าโหลดไม่สำเร็จ
  final Map<String, String> failed = {};

  /// คิวที่รออยู่ — ผู้ใช้แตะรายการไหนจะถูกดันขึ้นหัวคิว
  final List<String> _queue = [];
  bool _draining = false;

  int usedBytes = 0;

  /// บทที่ค้างไว้ล่าสุด — ของจริงจะเก็บตำแหน่งที่หยุดด้วย
  CatalogItem? lastPlayed;

  /// ข้อความต้อนรับจากเซิร์ฟเวอร์ (ui_versions.welcome_text)
  String? welcomeText;

  /// ความคืบหน้าตอนเปิดแอป 0..1 — ใช้กับหลอดในหน้า splash
  double bootProgress = 0;
  String bootMessage = 'กำลังเตรียมเนื้อหา';

  Future<void> init() async {
    await store.init();
    usedBytes = await store.usedBytes();
    notifyListeners();
  }

  // ═══════════════ ซิงก์รายการ ═══════════════

  /// ยิง /v1/head ก่อนเสมอ
  /// ถ้า revision เท่าเดิมก็จบ ไม่ต้องดึง /v1/list ทั้งก้อน
  /// ประหยัดเน็ตผู้ใช้ทุกครั้งที่เปิดแอป
  Future<void> sync({bool force = false}) async {
    if (busy) return;
    busy = true;
    message = 'กำลังตรวจสอบ…';
    notifyListeners();

    try {
      final head = await _getJson('/v1/head');
      final remoteRev = (head['catalog_revision'] as num?)?.toInt() ?? 0;

      if (!force && remoteRev == store.lastRevision && catalog != null) {
        message = 'เป็นเวอร์ชันล่าสุดแล้ว (rev $remoteRev)';
        busy = false;
        notifyListeners();
        return;
      }

      message = 'กำลังดึงรายการ…';
      bootMessage = 'กำลังดึงรายการ';
      bootProgress = 0.12;
      notifyListeners();

      final listJson = await _getJson('/v1/list');
      catalog = Catalog.fromJson(listJson);
      welcomeText = listJson['welcome_text'] as String?;

      // ── ของที่หายไปจากเซิร์ฟเวอร์ = ลบทิ้ง ──
      //
      // ไม่ต้องมี tombstone เพราะ list ส่งรายการเต็มทุกครั้ง
      // มือถือมองว่า list คือ "สภาพที่ควรจะเป็น" แล้วเทียบเอง
      final serverIds = catalog!.items.map((e) => e.id).toSet();
      final gone = store.entries.keys.where((id) => !serverIds.contains(id)).toList();
      for (final id in gone) {
        await store.removeItem(id);
      }

      store.lastRevision = catalog!.catalogRevision;
      await store.save();

      // ชั่วคราว: ใช้บทแรกที่พร้อมใช้แทน จนกว่าจะมีตัวเล่นจริง
      // ของจริงจะอ่านจากประวัติการสวดในเครื่อง
      final ready = catalog!.items
          .where((i) => store.statusOf(i) == LocalStatus.ready)
          .toList();
      lastPlayed = ready.isEmpty ? null : ready.first;

      final need = pending.length;
      message = need == 0
          ? 'ครบทุกรายการแล้ว (rev ${catalog!.catalogRevision})'
          : 'มี $need รายการที่ต้องโหลด';
    } catch (e) {
      message = 'ซิงก์ไม่สำเร็จ: ${_short(e)}';
    }

    busy = false;
    usedBytes = await store.usedBytes();
    notifyListeners();
  }

  // ═══════════════ ดาวน์โหลด ═══════════════

  /// รายการที่ยังไม่มีหรือเป็นเวอร์ชันเก่า
  List<CatalogItem> get pending => (catalog?.items ?? [])
      .where((i) => store.statusOf(i) != LocalStatus.ready)
      .toList()
    ..sort((a, b) => a.priority.compareTo(b.priority));

  int get pendingBytes => pending.fold(0, (n, i) => n + i.totalBytes);

  /// โหลดทั้งหมดที่ค้าง เรียงตาม priority
  void downloadAll() {
    for (final i in pending) {
      if (!_queue.contains(i.id)) _queue.add(i.id);
    }
    _drain();
  }

  /// โหลดเฉพาะชั้นที่จำเป็นตอนเปิดแอป
  ///
  /// ไม่โหลดทั้งแคตตาล็อกเพราะจะเป็น 240 MB ตั้งแต่เปิดครั้งแรก
  /// ผู้ใช้จำนวนมากจะถอนแอปทิ้งตรงนั้น
  /// ชั้น core ราว 16 บท 24 MB ครอบคลุมการใช้จริงเกิน 90%
  Future<void> downloadCore() async {
    final core = pending
        .where((i) => i.tier == 'bundled' || i.tier == 'core')
        .toList();

    if (core.isEmpty) {
      bootProgress = 1;
      bootMessage = 'พร้อมแล้ว';
      notifyListeners();
      return;
    }

    final total = core.fold<int>(0, (n, i) => n + i.totalBytes);
    var done = 0;

    for (final item in core) {
      bootMessage = 'กำลังเตรียมเนื้อหา';
      await _download(item);
      done += item.totalBytes;
      bootProgress = total == 0 ? 1 : (done / total).clamp(0.0, 1.0);
      notifyListeners();
    }

    bootProgress = 1;
    usedBytes = await store.usedBytes();
    notifyListeners();
  }

  /// ผู้ใช้แตะรายการ = ดันขึ้นหัวคิวทันที
  ///
  /// ข้อนี้สำคัญ — ถ้าผู้ใช้กดบทที่ยังไม่ได้โหลด
  /// ต้องได้ทันที ไม่ใช่รอคิวพื้นหลังที่กำลังโหลดบทอื่นอยู่
  void requestNow(String id) {
    _queue.remove(id);
    _queue.insert(0, id);
    _drain();
  }

  Future<void> _drain() async {
    if (_draining) return;
    _draining = true;

    while (_queue.isNotEmpty) {
      final id = _queue.removeAt(0);
      final item = catalog?.items.firstWhere(
        (e) => e.id == id,
        orElse: () => throw StateError('ไม่พบ $id'),
      );
      if (item == null) continue;
      if (store.statusOf(item) == LocalStatus.ready) continue;

      await _download(item);
    }

    _draining = false;
    usedBytes = await store.usedBytes();
    notifyListeners();
  }

  Future<void> _download(CatalogItem item) async {
    failed.remove(item.id);
    progress[item.id] = 0;
    notifyListeners();

    final old = store.entries[item.id];

    try {
      final total = item.totalBytes;
      var done = 0;

      // ── 1. ไฟล์เนื้อหา ──
      final dataName = '${item.id}.v${item.version}.json';
      await _fetchToFile(
        item.data.url,
        store.dataFile(dataName),
        item.data.sha256,
        onChunk: (n) {
          done += n;
          progress[item.id] = total == 0 ? 1 : done / total;
          notifyListeners();
        },
      );

      // ── 2. ไฟล์เสียง (ถ้ามี และยังไม่มีในเครื่อง) ──
      String? audioName;
      if (item.audio != null) {
        audioName = '${item.audio!.sha256}${_ext(item.audio!.url)}';
        final f = store.audioFile(audioName);

        // ตั้งชื่อด้วย hash → ถ้ามีอยู่แล้วคือไฟล์เดียวกันเป๊ะ ไม่ต้องโหลดซ้ำ
        if (await f.exists() && await f.length() == item.audio!.bytes) {
          done += item.audio!.bytes;
          progress[item.id] = 1;
        } else {
          await _fetchToFile(
            item.audio!.url,
            f,
            item.audio!.sha256,
            onChunk: (n) {
              done += n;
              progress[item.id] = total == 0 ? 1 : done / total;
              notifyListeners();
            },
          );
        }
      }

      // ── 3–4. อัปเดตบันทึกให้ชี้เวอร์ชันใหม่ ──
      store.entries[item.id] = LocalEntry(
        id: item.id,
        version: item.version,
        dataFile: dataName,
        audioFile: audioName,
        audioSha: item.audio?.sha256,
      );
      await store.save();

      // ── 5. ค่อยลบของเก่า ──
      if (old != null) {
        await store.removeOld(old, keepAudioSha: item.audio?.sha256);
      }

      progress.remove(item.id);
    } catch (e) {
      progress.remove(item.id);
      failed[item.id] = _short(e);
      // ไม่แตะ store.entries — ของเก่ายังใช้ได้ตามเดิม
    }

    notifyListeners();
  }

  /// โหลดลง .part → ตรวจ hash → เปลี่ยนชื่อจริง
  Future<void> _fetchToFile(
    String url,
    File target,
    String expectedSha, {
    required void Function(int bytes) onChunk,
  }) async {
    final part = File('${target.path}.part');
    if (await part.exists()) await part.delete();

    final req = http.Request('GET', Uri.parse(url))..headers.addAll(Config.headers);
    final res = await _client.send(req);

    if (res.statusCode != 200) {
      throw HttpException('HTTP ${res.statusCode}');
    }

    final sink = part.openWrite();
    try {
      await for (final chunk in res.stream) {
        sink.add(chunk);
        onChunk(chunk.length);
      }
    } finally {
      await sink.close();
    }

    // ── ตรวจ hash ──
    //
    // ขาดไม่ได้ — ดาวน์โหลดพื้นหลังบนมือถือขาดกลางคันเป็นเรื่องปกติ
    // ถ้าไม่ตรวจจะได้ไฟล์เสียงพังครึ่งไฟล์แล้วหาสาเหตุไม่เจอ
    final actual = sha256.convert(await part.readAsBytes()).toString();
    if (expectedSha.isNotEmpty && actual != expectedSha) {
      await part.delete();
      throw const FormatException('ไฟล์ที่โหลดมาไม่สมบูรณ์ (hash ไม่ตรง)');
    }

    if (await target.exists()) await target.delete();
    await part.rename(target.path);
  }

  // ═══════════════ ตัวช่วย ═══════════════

  Future<Map<String, dynamic>> _getJson(String path) async {
    final res = await _client
        .get(Uri.parse('${Config.baseUrl}$path'), headers: Config.headers)
        .timeout(const Duration(seconds: 20));

    if (res.statusCode != 200) {
      throw HttpException('HTTP ${res.statusCode} ที่ $path');
    }

    // ถ้าลืมส่ง header ข้ามหน้าเตือนของ ngrok จะได้ HTML แทน JSON
    final body = utf8.decode(res.bodyBytes);
    if (body.trimLeft().startsWith('<')) {
      throw const FormatException(
          'ได้ HTML แทน JSON — น่าจะติดหน้าเตือนของ ngrok');
    }

    return jsonDecode(body) as Map<String, dynamic>;
  }

  String _ext(String url) {
    final path = Uri.parse(url).path;
    final dot = path.lastIndexOf('.');
    return dot == -1 ? '' : path.substring(dot);
  }

  String _short(Object e) {
    final s = e.toString();
    return s.length > 120 ? '${s.substring(0, 120)}…' : s;
  }

  Future<void> wipe() async {
    await store.wipe();
    catalog = null;
    progress.clear();
    failed.clear();
    _queue.clear();
    usedBytes = 0;
    message = 'ล้างข้อมูลในเครื่องแล้ว';
    notifyListeners();
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }
}
