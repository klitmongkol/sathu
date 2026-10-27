// ═══════════════════════════════════════════════════════════════
//  PATH: lib/net.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  เช็คว่าตอนนี้ต่อเน็ตแบบไหน
//
//  ใช้กับกฎ "โหลดเฉพาะตอนต่อ WiFi" ที่มีสวิตช์อยู่ในหน้าตั้งค่าแล้ว
//  แต่ไม่เคยมีตัวเช็คจริง — สวิตช์เปิดอยู่ก็ยังโหลดผ่านเน็ตมือถือ
//
//  ของที่อยู่ใต้กฎนี้
//    · ภาพพื้นหลัง — เป็นของประดับล้วน ไม่ควรกินเน็ตผู้ใช้
//    · ธรรมเทศนา — ไฟล์ใหญ่ 14 MB ต่อกัณฑ์
//
//  ของที่ไม่อยู่ใต้กฎนี้
//    · บทสวดที่ผู้ใช้กดขอเอง — เขาตั้งใจโหลดแล้ว ไม่ควรขวาง
//    · แคตตาล็อก — ไม่กี่สิบ KB
//
//  เช็คไม่ได้ = ถือว่าไม่ใช่ WiFi
//  ปลอดภัยกว่าเดา แล้วเผลอกินเน็ตของคนที่ตั้งใจประหยัด
// ═══════════════════════════════════════════════════════════════

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

class Net {
  static final _c = Connectivity();

  /// ต่อ WiFi หรือสายแลนอยู่หรือไม่
  ///
  /// นับ ethernet ด้วย เพราะบนเดสก์ท็อปตอน dev จะเป็นแบบนั้น
  /// ถ้าไม่นับ จะทดสอบกฎนี้บนคอมไม่ได้เลย
  static Future<bool> get onWifi async {
    try {
      final r = await _c.checkConnectivity();
      return r.contains(ConnectivityResult.wifi) ||
          r.contains(ConnectivityResult.ethernet);
    } catch (e) {
      debugPrint('เช็คเครือข่ายไม่ได้: $e');
      return false;
    }
  }

  /// มีเน็ตอยู่หรือเปล่า ไม่สนว่าแบบไหน
  static Future<bool> get online async {
    try {
      final r = await _c.checkConnectivity();
      return !r.contains(ConnectivityResult.none) && r.isNotEmpty;
    } catch (_) {
      // เช็คไม่ได้ = ลองยิงไปเลยดีกว่าบล็อกทุกอย่าง
      // ต่างจาก onWifi ตรงที่อันนั้นพลาดแล้วเสียเงินผู้ใช้
      return true;
    }
  }

  /// เฝ้าดูการเปลี่ยนแปลง — เผื่อวันหลังอยากโหลดต่อทันทีที่เจอ WiFi
  static Stream<List<ConnectivityResult>> get changes =>
      _c.onConnectivityChanged;
}
