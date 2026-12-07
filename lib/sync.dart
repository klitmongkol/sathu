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
// ซ่อน Category ของ Flutter ออก
//
// Flutter มีคลาสชื่อเดียวกันใน foundation สำหรับใส่หมวดหมู่ให้เอกสาร API
// ซึ่งไม่เกี่ยวกับหมวดเนื้อหาของเราเลย แต่ชื่อชนกันจนคอมไพล์ไม่ผ่าน
//
// ซ่อนของ Flutter ดีกว่าเปลี่ยนชื่อคลาสเรา เพราะ Category เป็นชื่อที่ตรงที่สุด
// และตรงกับที่เซิร์ฟเรียกในสัญญา
import 'package:flutter/foundation.dart' hide Category;
import 'package:http/http.dart' as http;

import 'calendar.dart';
import 'config.dart';
import 'features.dart';
import 'history.dart';
import 'models.dart';
import 'net.dart';
import 'seed_importer.dart';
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

  /// บทที่ผู้ใช้แตะไว้แล้วรออยู่ เพื่อเปิดให้เองเมื่อโหลดเสร็จ
  ///
  /// ★ ตั้งค่าที่ requestNow เท่านั้น ★
  /// แตะบทอื่นทับ = เปลี่ยนเป้าหมาย บทเดิมโหลดต่อแต่ไม่เปิดให้แล้ว
  /// หน้าลิสต์เป็นคนล้างค่านี้ตอนเปิดจริง
  String? awaitingId;

  /// เฝ้าดูการเปลี่ยนเครือข่าย — เจอ WiFi เมื่อไหร่เติมเนื้อหาต่อทันที
  StreamSubscription<dynamic>? _netSub;

  /// id ที่มีสายโหลดทำงานอยู่จริง ณ ขณะนี้
  ///
  /// ★ ห้ามให้บทเดียวกันมีสองสายพร้อมกันเด็ดขาด ★
  /// ทั้งสองสายเขียนลงไฟล์ .part ชื่อเดียวกัน พอสายแรก rename ไปเป็นชื่อจริง
  /// สายที่สองจะหา .part ไม่เจอ แล้วโยน PathNotFoundException
  /// ตัวกัน _draining กันได้แค่ _drain ซ้อนกันเอง กัน downloadCore ไม่ได้
  final Set<String> _active = {};

  /// กำลังโหลดชั้น core ตอนเปิดแอปอยู่หรือไม่
  ///
  /// ระหว่างนี้ห้าม autoFill เริ่มสายที่สอง — core เสร็จแล้วมันถูกเรียกเองอยู่แล้ว
  bool _bootingCore = false;

  /// คิวที่รออยู่ — ผู้ใช้แตะรายการไหนจะถูกดันขึ้นหัวคิว
  final List<String> _queue = [];
  bool _draining = false;

  int usedBytes = 0;

  /// บทที่ค้างไว้ล่าสุด — ของจริงจะเก็บตำแหน่งที่หยุดด้วย
  /// บทที่สวดค้างไว้ — อ่านจากประวัติจริง ไม่ใช่เดาจากรายการ
  final history = PlayHistory();

  /// ผู้ใช้ตั้งให้โหลดเฉพาะตอนต่อ WiFi หรือเปล่า
  ///
  /// main.dart ตั้งค่านี้ให้หลังโหลด Prefs เสร็จ
  /// แยกเป็นตัวแปรแทนที่จะถือ Prefs ทั้งก้อน
  /// เพราะ engine ควรรู้จักแค่สิ่งที่ตัวเองต้องใช้
  /// ★ ตั้งต้นปิด ★ ดูเหตุผลเต็มที่ Prefs.wifiOnly
  bool wifiOnly = false;

  CatalogItem? lastPlayed;

  /// ชนิดที่ไม่แสดงให้ผู้ใช้เห็น
  ///
  /// ★ เจ้าของโปรเจกต์สั่งเอาคำภาวนาออก อย่าเพิ่มกลับ ★
  ///
  /// เซิร์ฟยังส่งมาในลิสต์ แต่แอปไม่มีทางให้เข้าถึง
  /// กันไว้ที่นี่ด้วยเพราะการ์ด "สวดต่อจากเดิม" ไม่ได้ดูว่าบทนั้นอยู่หมวดไหน
  /// ถ้าใครเคยเปิดค้างไว้ก่อนเอาหมวดออก มันจะโผล่กลับมาทางนี้ได้
  static const hiddenKinds = {'recitation'};

  bool isHidden(CatalogItem i) => hiddenKinds.contains(i.kind);

  /// เรียกหลังปิดหน้าสวด เพื่อให้การ์ด "สวดต่อจากเดิม" ตรงกับความจริง
  void refreshLastPlayed() {
    final id = history.lastId;
    if (id == null) {
      lastPlayed = null;
    } else {
      final items = catalog?.items ?? const <CatalogItem>[];
      final match = items.where((i) => i.id == id && !isHidden(i)).toList();
      lastPlayed = match.isEmpty ? null : match.first;
    }
    notifyListeners();
  }

  /// ข้อความต้อนรับจากเซิร์ฟเวอร์ (ui_versions.welcome_text)
  String? welcomeText;

  /// ปฏิทินไทย — โหลดครั้งเดียวแล้วเก็บไว้
  CalendarDoc? calendar;

  /// เลขรุ่นปฏิทินจาก /v1/head
  int _calendarRevision = 0;

  /// ETag ล่าสุดของปฏิทิน
  ///
  /// ★ ส่งกลับทั้งก้อน ห้ามแกะ ★
  /// รูปแบบเปลี่ยนได้ตลอด เช่นเพิ่ม catalog_revision ต่อท้ายเมื่อมี practice
  String? _calendarEtag;

  /// ความคืบหน้าตอนเปิดแอป 0..1 — ใช้กับหลอดในหน้า splash
  double bootProgress = 0;
  String bootMessage = 'กำลังเตรียมเนื้อหา';

  /// ── ตัวนับสำหรับหน้าเปิดแอป ──
  ///
  /// ★ นับเป็นจำนวนบท ไม่ใช่ไบต์ ★
  /// bootProgress เป็นสัดส่วนไบต์ซึ่งกระโดดไม่สม่ำเสมอ
  /// บทเสียงยาวก้อนเดียวดันหลอดไปครึ่งจอ แล้วค้างนาน
  /// คนดูต้องการรู้ว่าเหลืออีกกี่บท ไม่ใช่เหลืออีกกี่ไบต์
  int bootItemsDone = 0;
  int bootItemsTotal = 0;

  /// ไบต์ที่โหลดไปแล้วและทั้งหมดของชั้น core
  int bootBytesDone = 0;
  int bootBytesTotal = 0;

  /// สวิตช์ฟีเจอร์ — ต้องเช็คก่อนเปิดใช้ฟีเจอร์ใหม่ทุกตัว
  late final FeatureStore featureStore;

  Features get features => featureStore.features;

  bool featureOn(String key) => featureStore.features.isOn(key);

  Future<void> init() async {
    await store.init();

    // ทะเบียนที่ชี้ไปหาไฟล์ที่ไม่มีอยู่ = บทที่จุดขึ้นเขียวแต่เปิดไม่ได้
    // ถอดทิ้งเสียก่อน เดี๋ยว autoFill โหลดกลับมาให้เอง
    final fixed = await store.repairEntries();
    if (fixed > 0) debugPrint('ซ่อมทะเบียนที่ไฟล์หาย $fixed รายการ');
    featureStore = FeatureStore(store.featuresFile, Config.appVersion);
    await featureStore.load();
    await history.load();

    // ต้องมาก่อนเรียก API เสมอ
    // ไม่งั้นแอปจะโหลดของที่ฝังมากับ APK อยู่แล้วซ้ำอีกรอบ
    await SeedImporter.importIfNeeded(store);

    // แคตตาล็อกจากรอบก่อน — ทำให้เปิดแอปแบบออฟไลน์แล้วยังเห็นเนื้อหา
    final cached = await store.loadCatalog();
    if (cached != null) {
      try {
        catalog = Catalog.fromJson(cached);
      } catch (_) {
        // ไฟล์เพี้ยน = ปล่อยว่างไว้ เดี๋ยวซิงก์ดึงมาใหม่
      }
    }

    refreshLastPlayed();

    // เจอ WiFi เมื่อไหร่เติมของที่เหลือต่อทันที โดยไม่ต้องเปิดแอปใหม่
    _netSub ??= Net.changes.listen((_) => autoFill());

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
      _calendarRevision =
          (head['calendar_revision'] as num?)?.toInt() ?? 0;
      // สวิตช์ฟีเจอร์มาพร้อม head เสมอ เก็บก่อนตัดสินใจอย่างอื่น
      if (head['features'] != null) {
        await featureStore.save(Features.fromJson(
          (head['features'] as Map?)?.cast<String, dynamic>(),
          Config.appVersion,
        ));
      }

      // ── ★ แอปเฝ้า catalog_revision ไม่ใช่ list_version ★ ──
      //
      // ต่างจากเอกสารของฝั่งเซิร์ฟที่เขียนว่าให้ดึงเมื่อ list_version เปลี่ยน
      //
      // ★ นี่คือเหตุผลที่บั๊กภาพไม่ถูกซ่อนไว้นานกว่านี้ ★
      //
      // การผูกภาพประจำบทขยับแค่ catalog_revision ไม่ขยับ list_version
      // ถ้าแอปทำตามเอกสารเป๊ะ จะไม่มีวันเห็นภาพที่เจ้าของเพิ่งผูกเลย
      //
      // ตั้งแต่เซิร์ฟ v1.73.2 เลขทั้งสองขยับพร้อมกันทุกครั้งที่แตะภาพ
      // จึงใช้ตัวไหนก็ได้ผลเหมือนกัน — คงไว้แบบนี้เพราะทำงานถูกอยู่แล้ว
      final remoteRev = (head['catalog_revision'] as num?)?.toInt() ?? 0;

      if (!force && remoteRev == store.lastRevision && catalog != null) {
        message = 'เป็นเวอร์ชันล่าสุดแล้ว (rev $remoteRev)';

        // แคตตาล็อกไม่เปลี่ยน แต่ภาพอาจยังโหลดไม่ครบจากรอบก่อน
        // เช่น เน็ตหลุดกลางคัน หรือแอปเพิ่งเพิ่มความสามารถนี้เข้ามา
        // ถ้าไม่เช็คตรงนี้ ภาพจะไม่มีวันมาจนกว่าเซิร์ฟจะเปลี่ยน revision
        await syncBackdrops();

        // ★ ปฏิทินมีเลขรุ่นของตัวเอง ต้องเช็คแม้แคตตาล็อกไม่เปลี่ยน ★
        //
        // calendar_revision เปลี่ยนคนละจังหวะกับ catalog_revision
        // เจ้าของเพิ่มวันหยุดชดเชยโดยไม่แตะเนื้อหาเลยก็ได้
        //
        // ถ้าไม่เรียกตรงนี้ ปฏิทินจะว่างตลอดไปสำหรับผู้ใช้ที่มีแคตตาล็อกล่าสุดแล้ว
        // ซึ่งคือผู้ใช้เกือบทั้งหมด
        await syncCalendar();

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

      if (listJson['features'] != null) {
        await featureStore.save(Features.fromJson(
          (listJson['features'] as Map?)?.cast<String, dynamic>(),
          Config.appVersion,
        ));
      }

      // เก็บไว้ใช้รอบหน้า ทั้งตอนออฟไลน์และตอน revision ไม่เปลี่ยน
      await store.saveCatalog(listJson);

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

      // อ่านจากประวัติจริง ถ้าบทนั้นถูกถอดออกไปแล้วก็ไม่ต้องแสดงการ์ด
      refreshLastPlayed();

      // ภาพพื้นหลังมาท้ายสุด ไม่ให้ไปแย่งคิวกับเนื้อหาหลัก
      await pruneBackdrops();
      await syncBackdrops();
      await syncCalendar();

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

    // ซิงก์แล้วเจอของใหม่ = เติมต่อให้เองเลย ไม่ต้องรอผู้ใช้สั่ง
    unawaited(autoFill());
  }

  // ═══════════════ ดาวน์โหลด ═══════════════

  /// รายการที่ยังไม่มีหรือเป็นเวอร์ชันเก่า
  /// รายการที่ยังไม่มีหรือเป็นเวอร์ชันเก่า
  ///
  /// ข้ามชนิดที่ซ่อนไว้ เพราะโหลดมาแล้วผู้ใช้ก็เข้าไม่ถึง
  /// เปลืองทั้งเน็ตและพื้นที่เครื่องโดยไม่ได้อะไร
  List<CatalogItem> get pending => (catalog?.items ?? [])
      .where((i) => !isHidden(i))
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

  /// เติมเนื้อหาที่เหลือให้เองเงียบ ๆ
  ///
  /// ★ ไม่มีปุ่มให้กด ★
  /// เจ้าของโปรเจกต์สั่งไว้ว่าผู้ใช้ไม่ควรต้องรู้เรื่องนี้เลย
  /// ผู้ใช้จำนวนมากไม่เข้าใจว่าต้องกดโหลดก่อนถึงใช้ออฟไลน์ได้
  ///
  /// ถูกเรียกสามที่ — หลัง downloadCore · เมื่อเครือข่ายเปลี่ยน · หลังซิงก์ได้ของใหม่
  ///
  /// เคารพสวิตช์ "โหลดเฉพาะตอนต่อ WiFi" เสมอ
  /// ต่างจาก requestNow ที่ผู้ใช้กดเอง อันนั้นไม่ขวางเพราะเขาตั้งใจแล้ว
  Future<void> autoFill() async {
    if (_bootingCore) return;
    if (pending.isEmpty) return;
    if (wifiOnly && !await Net.onWifi) return;
    if (!await Net.online) return;
    downloadAll();
  }

  /// โหลดเฉพาะชั้นที่จำเป็นตอนเปิดแอป
  ///
  /// ไม่โหลดทั้งแคตตาล็อกเพราะจะเป็น 240 MB ตั้งแต่เปิดครั้งแรก
  /// ผู้ใช้จำนวนมากจะถอนแอปทิ้งตรงนั้น
  /// ชั้น core ราว 16 บท 24 MB ครอบคลุมการใช้จริงเกิน 90%
  Future<void> downloadCore() async {
    _bootingCore = true;
    final core = pending
        .where((i) => i.tier == 'bundled' || i.tier == 'core')
        .toList();

    if (core.isEmpty) {
      _bootingCore = false;
      bootProgress = 1;
      bootItemsDone = 0;
      bootItemsTotal = 0;
      bootBytesDone = 0;
      bootBytesTotal = 0;
      bootMessage = 'พร้อมแล้ว';
      notifyListeners();
      unawaited(autoFill());
      return;
    }

    final total = core.fold<int>(0, (n, i) => n + i.totalBytes);
    var done = 0;

    bootItemsDone = 0;
    bootItemsTotal = core.length;
    bootBytesDone = 0;
    bootBytesTotal = total;
    notifyListeners();

    for (final item in core) {
      bootMessage = 'กำลังเตรียมเนื้อหา';
      await _download(item);
      done += item.totalBytes;
      bootItemsDone++;
      bootBytesDone = done;
      bootProgress = total == 0 ? 1 : (done / total).clamp(0.0, 1.0);
      notifyListeners();
    }

    _bootingCore = false;
    bootProgress = 1;
    usedBytes = await store.usedBytes();
    notifyListeners();

    // ★ core เสร็จแล้วเดินหน้าเติมส่วนที่เหลือทั้งแอปเลย ★
    // ไม่ await เพราะหน้า splash ต้องปิดตัวเองได้ทันที ไม่ใช่รอ 240 MB
    unawaited(autoFill());
  }

  /// ผู้ใช้แตะรายการ = ดันขึ้นหัวคิวทันที
  ///
  /// ข้อนี้สำคัญ — ถ้าผู้ใช้กดบทที่ยังไม่ได้โหลด
  /// ต้องได้ทันที ไม่ใช่รอคิวพื้นหลังที่กำลังโหลดบทอื่นอยู่
  void requestNow(String id) {
    awaitingId = id;
    _queue.remove(id);
    _queue.insert(0, id);
    _drain();
    notifyListeners();
  }

  Future<void> _drain() async {
    if (_draining) return;
    _draining = true;

    // ★ ห้ามให้ข้อผิดพลาดหลุดออกจากลูปนี้ ★
    //
    // _drain ถูกเรียกแบบไม่ await ถ้าโยนออกไป _draining จะค้างเป็นจริงตลอดกาล
    // แล้วคิวจะตายเงียบ ๆ กดบทไหนก็ไม่มีอะไรเกิดขึ้นจนกว่าจะปิดเปิดแอป
    try {
      while (_queue.isNotEmpty) {
        final id = _queue.removeAt(0);

        // บทถูกถอดออกจากแคตตาล็อกระหว่างรอคิว = ข้ามไป ไม่ใช่ล้มทั้งคิว
        final found = catalog?.items.where((e) => e.id == id) ?? const [];
        if (found.isEmpty) continue;

        final item = found.first;
        if (store.statusOf(item) == LocalStatus.ready) continue;

        await _download(item);
      }
    } catch (e) {
      debugPrint('คิวโหลดสะดุด: $e');
    } finally {
      _draining = false;
    }
    usedBytes = await store.usedBytes();
    notifyListeners();
  }

  /// โหลดภาพพื้นหลังที่ยังไม่มีในเครื่อง
  ///
  /// ทำหลังบทสวดโหลดครบแล้วเสมอ เพราะภาพเป็นของประดับ
  /// บทที่ไม่มีภาพยังสวดได้ แต่บทที่ไม่มีเสียงใช้ไม่ได้
  ///
  /// ตั้งชื่อไฟล์ด้วย sha256 เหมือนไฟล์เสียง
  /// ภาพเดียวกันที่หลายบทใช้ร่วมกันจึงเก็บชุดเดียว
  ///
  /// ล้มเหลวไม่ถือเป็นเรื่องใหญ่ — ข้ามไปทำรูปถัดไป
  /// แอปมีลายวาดสำรองอยู่แล้ว ไม่มีทางเจอจอเปล่า
  Future<void> syncBackdrops() async {
    // ภาพเป็นของประดับล้วน ไม่ควรกินเน็ตมือถือของผู้ใช้
    // ไม่มี WiFi ก็ใช้ชุดที่ฝังมากับ APK ไปก่อน ซึ่งยอมรับได้
    if (wifiOnly && !await Net.onWifi) return;

    final all = <Backdrop>[
      ...?catalog?.backdrops,
      ...?catalog?.items.expand((i) => i.backdrops),
    ];
    if (all.isEmpty) return;

    // เพดานต่อบทตามที่เซิร์ฟกำหนด — กันกรณีเผลอผูกมาเป็นสิบรูป
    final maxPer =
        featureStore.features.config<int>(Feat.playerUi, 'backdrop_max_per_item') ??
            12;

    // โหลดทุกภาพรวมทั้งที่ติดป้าย cue เพราะกิจกรรมต้องใช้ในวงกลม
    // การกรองป้าย cue ทำตอนเลือกภาพพื้นหลังเท่านั้น ไม่ใช่ตอนโหลด

    // ตัดรูปซ้ำที่หลายบทใช้ร่วมกัน
    // ภาพเดียวกันอาจอยู่ทั้งในชุดกลางและใน item — เก็บไฟล์เดียวพอ
    final seen = <String>{};
    final unique = all
        .where((b) => seen.add(b.sha256.isEmpty ? b.id : b.sha256))
        .take(maxPer * 4);

    var changed = false;

    for (final b in unique) {
      if (b.url.isEmpty) continue;

      final f = store.backdropFile(b.fileName);

      // ชื่อไฟล์คือ sha256 → มีอยู่แล้วคือไฟล์เดียวกันเป๊ะ ข้ามได้เลย
      //
      // ไม่เทียบขนาดกับ bytes ที่ประกาศ เพราะ Cloudflare ส่งแบบ chunked
      // จึงไม่มี content-length และเซิร์ฟแปลงเป็น WebP ตอนอัปโหลด
      // ทำให้ขนาดจริงอาจไม่ตรงกับที่บันทึกไว้
      //
      // ครอบคลุมกรณีภาพที่มาจาก seed ด้วย — ฝังมากับ APK แล้ว
      // ก็ไม่ต้องโหลดซ้ำ ประหยัดเน็ตผู้ใช้ตามที่ฝั่งเซิร์ฟแนะนำ
      if (await f.exists()) continue;

      try {
        await _fetchToFile(b.url, f, b.sha256);
        changed = true;
      } catch (_) {
        // รูปเดียวโหลดไม่ได้ไม่ควรทำให้ทั้งชุดล้ม
      }
    }

    // ── รูปประจำหมวดหลัก ──
    //
    // ต้องมีตั้งแต่แรกเพราะเป็นสิ่งแรกที่ผู้ใช้เห็นตอนเปิดแอป
    // ถ้าโหลดตอนเปิดหน้า หน้าแรกจะกระพริบทุกครั้งที่เข้า
    for (final sec in catalog?.sections ?? const <Section>[]) {
      final img = sec.image;
      if (img == null || img.url.isEmpty) continue;

      final f = store.backdropFile(img.fileName);
      if (await f.exists()) continue;

      try {
        await _fetchToFile(img.url, f, img.sha256);
        changed = true;
      } catch (_) {
        // ไม่มีรูปก็ยังใช้เมนูได้ ตกไปใช้สัญลักษณ์ตัวอักษรแทน
      }
    }

    // ── รูปประจำหมวด ──
    //
    // ต้องมีตั้งแต่แรกเพราะเมนูต้องขึ้นได้ตอนออฟไลน์
    // ไฟล์เล็กมาก ราว 30 KB และมีไม่กี่หมวด
    //
    // ตั้งชื่อด้วย sha256 เหมือนภาพอื่น ภาพที่ใช้เป็นทั้งรูปหมวด
    // และภาพพื้นหลังจึงเก็บไฟล์เดียว
    for (final c in catalog?.categories ?? const <Category>[]) {
      final img = c.image;
      if (img == null || img.url.isEmpty) continue;

      final f = store.backdropFile(img.fileName);
      if (await f.exists()) continue;

      try {
        await _fetchToFile(img.url, f, img.sha256);
        changed = true;
      } catch (_) {
        // ไม่มีรูปหมวดก็ยังใช้เมนูได้ ไม่ล้มทั้งชุด
      }
    }

    if (changed) {
      usedBytes = await store.usedBytes();
      notifyListeners();
    }
  }

  /// ลบภาพที่ไม่มีใครอ้างถึงแล้ว
  ///
  /// ภาพหนึ่งรูปอาจถูกใช้หลายบท จึงลบได้ก็ต่อเมื่อ
  /// ไม่มี item ใดและชุดกลางไม่อ้างถึงเลย
  /// ถ้าลบทันทีที่บทหนึ่งถูกถอด ภาพที่บทอื่นยังใช้จะหายไปด้วย
  Future<void> pruneBackdrops() async {
    final c = catalog;
    if (c == null) return;

    // ★ โฟลเดอร์นี้ไม่ได้เก็บแค่ภาพพื้นหลัง ★
    //
    // รูปปกของบท รูปหมวดย่อย และรูปหมวดหลัก เขียนลงที่เดียวกันหมด
    // ลืมนับอันไหนไป อันนั้นถูกลบทิ้งทุกครั้งที่ซิงก์
    //
    // และรูปปกไม่มีใครโหลดคืน เพราะโหลดอยู่ใน _download
    // ซึ่งวิ่งเฉพาะบทที่ยังไม่ครบ บทที่ครบแล้วจะไม่ได้รูปคืนเลย
    final keep = <String>{
      ...c.backdrops.map((b) => b.fileName),
      ...c.items.expand((i) => i.backdrops).map((b) => b.fileName),
      ...c.items.map((i) => i.cover).nonNulls.map((x) => x.fileName),
      ...c.sections.map((s) => s.image).nonNulls.map((x) => x.fileName),
      ...c.categories.map((x) => x.image).nonNulls.map((x) => x.fileName),
    };

    // ไม่รู้จักภาพสักรูป = แคตตาล็อกยังไม่สมบูรณ์ อย่าเพิ่งลบอะไร
    if (keep.isEmpty) return;

    try {
      await for (final f in store.backdropDir.list()) {
        if (f is File && !keep.contains(f.uri.pathSegments.last)) {
          await f.delete();
        }
      }
    } catch (_) {
      // ลบไม่ได้ก็ปล่อยไว้ ไม่ใช่เรื่องคอขาดบาดตาย
    }
  }

  Future<void> _download(CatalogItem item) async {
    // มีสายโหลดบทนี้อยู่แล้ว = ปล่อยให้สายเดิมทำต่อ อย่าเปิดสายที่สอง
    if (!_active.add(item.id)) return;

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
      //
      // ★ บทที่ประกาศ stream_only ไม่โหลดเสียงเด็ดขาด ★
      //
      // กัณฑ์ธรรมเทศนายาว 6 ชั่วโมงมีขนาด 88 MB ถ้าปล่อยให้เข้าคิว
      // เครื่องผู้ใช้จะเต็มภายในไม่กี่กัณฑ์
      //
      // ค่านี้ชนะ tier และ bundled เสมอ เคยเจอข้อมูลจริงที่ตั้งขัดกันเอง
      String? audioName;
      if (item.audio != null && !item.streamOnly) {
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

      // ── 2.5 เสียงประจำบท (วิปัสสนา) ──
      //
      // เสียงพวกนี้เล็กมาก ไฟล์ละไม่กี่สิบ KB และมีไม่กี่ไฟล์ต่อบท
      // จึงโหลดทั้งหมดเลย ไม่ต้องรอให้ผู้ใช้กดเล่นก่อน
      //
      // ตั้งชื่อด้วย sha256 เหมือนไฟล์เสียงหลัก บทที่ใช้เสียงเดียวกัน
      // จึงใช้ไฟล์ร่วมกันได้โดยไม่ต้องโหลดซ้ำ
      //
      // โหลดไม่สำเร็จก็ไม่ทำให้ทั้งบทล้มเหลว ช่วงนั้นจะเงียบไปเฉย ๆ
      // เพราะคนที่กำลังปฏิบัติอยู่แล้วเจอข้อความผิดพลาดเด้ง
      // แย่กว่าการที่จังหวะหนึ่งไม่มีเสียง
      for (final clip in item.sounds) {
        try {
          final f = store.audioFile(clip.fileName);
          if (await f.exists() && await f.length() == clip.bytes) continue;
          await _fetchToFile(clip.url, f, clip.sha256);
        } catch (_) {
          // ข้ามไฟล์ที่โหลดไม่ได้ ไม่ล้มทั้งบท
        }
      }

      // ── 2.6 รูปปก ──
      //
      // เล็กมาก ราว 50 KB และผู้ใช้เห็นก่อนกดเข้าบท จึงต้องมีตั้งแต่แรก
      // ไม่งั้นรายการจะโล่งจนกว่าจะเปิดบทนั้นสักครั้ง
      //
      // เก็บที่เดียวกับภาพพื้นหลัง เพราะเป็นภาพจากคลังเดียวกัน
      final cover = item.cover;
      if (cover != null) {
        try {
          final f = store.backdropFile(cover.fileName);
          if (!await f.exists() || await f.length() != cover.bytes) {
            await _fetchToFile(cover.url, f, cover.sha256);
          }
        } catch (_) {
          // ไม่มีรูปปกก็ยังใช้บทได้ ไม่ล้มทั้งบท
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
        await store.removeOld(
          old,
          keepAudioSha: item.audio?.sha256,
          keepDataFile: dataName,
        );
      }

      progress.remove(item.id);
    } catch (e) {
      progress.remove(item.id);
      failed[item.id] = _short(e);
      // ไม่แตะ store.entries — ของเก่ายังใช้ได้ตามเดิม
    }

    _active.remove(item.id);
    notifyListeners();
  }

  /// โหลดลง .part → ตรวจ hash → เปลี่ยนชื่อจริง
  Future<void> _fetchToFile(
    String url,
    File target,
    String expectedSha, {
    // ไม่บังคับ เพราะภาพพื้นหลังโหลดเงียบ ๆ ไม่ต้องมีแถบความคืบหน้า
    void Function(int bytes)? onChunk,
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
        onChunk?.call(chunk.length);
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

  /// โหลดปฏิทินถ้าจำเป็น
  ///
  /// ★ ต้องดึงใหม่เมื่อปีเปลี่ยนด้วย ไม่ใช่แค่ตอน revision ต่าง ★
  ///
  /// ช่วงปีเลื่อนเองทุกวันที่ 1 มกราคม คำตอบจึงต่างจากวันที่ 31 ธันวา
  /// แม้ข้อมูลไม่เปลี่ยนสักแถว ถ้าเทียบแค่ revision จะใช้ของเก่าที่ขาดปีท้ายไป
  ///
  /// ล้มเหลวไม่ทำให้ซิงก์ทั้งรอบล้ม เพราะปฏิทินเป็นส่วนเสริม
  /// ไม่ใช่สิ่งที่ต้องมีถึงจะใช้แอปได้
  /// อ่านปฏิทินที่เก็บไว้ตอนเปิดแอป — เห็นปฏิทินได้ทันทีแม้ไม่มีเน็ต
  Future<void> loadStoredCalendar() async {
    try {
      final json = await store.loadCalendar();
      if (json == null) return;

      calendar = CalendarDoc.fromJson(
        json,
        year: (json['fetched_year'] as num?)?.toInt(),
      );
      notifyListeners();
    } catch (e) {
      debugPrint('อ่านปฏิทินที่เก็บไว้ไม่สำเร็จ: $e');
    }
  }

  Future<void> syncCalendar() async {
    try {
      final cached = calendar;
      if (cached != null && !cached.isStale(_calendarRevision)) return;

      final res = await _client.get(
        Uri.parse('${Config.baseUrl}/v1/calendar'),
        headers: {
          ...Config.headers,
          if (_calendarEtag != null) 'If-None-Match': _calendarEtag!,
        },
      ).timeout(const Duration(seconds: 25));

      // 304 = ของเดิมยังใช้ได้ ไม่ต้องแปลงอะไรใหม่
      if (res.statusCode == 304) return;
      if (res.statusCode != 200) return;

      final body = utf8.decode(res.bodyBytes);
      if (body.trimLeft().startsWith('<')) return;

      final json = jsonDecode(body) as Map<String, dynamic>;
      calendar = CalendarDoc.fromJson(json);
      _calendarEtag = res.headers['etag'];

      await store.saveCalendar(json);
      notifyListeners();
    } catch (e) {
      debugPrint('โหลดปฏิทินไม่สำเร็จ: $e');
    }
  }

  /// ── ถามคำถามไปที่ /v1/ask ──
  ///
  /// สเปคยืนยันแล้วจากเซิร์ฟ v1.71.0
  ///
  /// ★ ทุกอย่างที่ผู้ใช้ทำต่อได้ ตอบ 200 หมด ★
  ///
  /// ถูกดัก · งบหมด · โควตาหมด · ยิงถี่ — ทั้งหมดเป็น 200
  /// เพราะเป็นผลลัพธ์ที่ระบบทำงานถูกต้อง ไม่ใช่ข้อผิดพลาด
  ///
  /// ★ ห้ามโยน exception เมื่อได้ 200 ★
  /// ไม่งั้นข้อความที่เจ้าของเขียนไว้จะถูกกลบด้วยข้อความพังทั่วไป
  ///
  /// คืนก้อนดิบให้หน้าจออ่าน `ok` และ `reason` เอง
  Future<Map<String, dynamic>> ask(
    String question, {
    List<Map<String, String>> history = const [],
  }) async {
    final res = await _client
        .post(
          Uri.parse('${Config.baseUrl}/v1/ask'),
          headers: {
            ...Config.headers,
            'Content-Type': 'application/json; charset=utf-8',
            // เซิร์ฟใช้แบ่งโควตา ไม่ผูกกับตัวตนจริงของผู้ใช้
            'X-Device-Id': await store.deviceId(),
          },
          body: jsonEncode({
            'q': question,
            // เซิร์ฟไม่เคยจำอะไร แอปเป็นคนถือประวัติทั้งหมด
            // ส่งแค่สองคู่ล่าสุดเพราะเซิร์ฟตัดเหลือเท่านั้นอยู่แล้ว
            // และยิ่งส่งมากยิ่งแพง
            if (history.isNotEmpty) 'history': history,
          }),
        )
        .timeout(const Duration(seconds: 45));

    final body = utf8.decode(res.bodyBytes);

    if (body.trimLeft().startsWith('<')) {
      throw FormatException('เซิร์ฟตอบ HTML ไม่ใช่ JSON (${res.statusCode})');
    }

    final json = jsonDecode(body);
    if (json is! Map) {
      throw const FormatException('รูปแบบคำตอบไม่ใช่ JSON object');
    }

    final map = json.cast<String, dynamic>();
    map['_status'] = res.statusCode;
    return map;
  }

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
    _netSub?.cancel();
    _client.close();
    super.dispose();
  }
}
