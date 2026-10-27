// ═══════════════════════════════════════════════════════════════
//  PATH: lib/history.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  จำว่าสวดบทไหนค้างไว้ตรงไหน
//
//  ใช้ shared_preferences ไม่ใช่ index.json
//  เพราะเป็นเรื่องของผู้ใช้ ไม่ใช่สถานะของไฟล์
//  ล้างข้อมูลเนื้อหาแล้วประวัติควรยังอยู่
//
//  ตำแหน่งที่ค้างจะถูกทิ้งถ้าสวดจนจบหรือเหลือไม่ถึง 10 วินาที
//  เพราะการ "สวดต่อ" ที่กระโดดไปวินาทีสุดท้ายไม่มีประโยชน์
// ═══════════════════════════════════════════════════════════════

import 'package:shared_preferences/shared_preferences.dart';

class PlayHistory {
  static const _kId = 'last_played_id';
  static const _kPos = 'last_played_pos_ms';
  static const _kAt = 'last_played_at';

  /// id ของบทที่สวดล่าสุด
  String? lastId;

  /// ค้างไว้ที่มิลลิวินาทีเท่าไร
  int lastPositionMs = 0;

  /// เวลาที่บันทึกล่าสุด — เผื่อวันหลังอยากซ่อนการ์ดที่เก่าเกินไป
  DateTime? lastAt;

  /// ถ้าเหลือน้อยกว่านี้ ถือว่าจบแล้ว ไม่ต้องจำตำแหน่ง
  static const _tailThreshold = Duration(seconds: 10);

  /// ถ้าเพิ่งเริ่มไม่ถึงนี้ ก็ไม่ต้องจำ เริ่มใหม่ตั้งแต่ต้นง่ายกว่า
  static const _headThreshold = Duration(seconds: 5);

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    lastId = p.getString(_kId);
    lastPositionMs = p.getInt(_kPos) ?? 0;
    final at = p.getString(_kAt);
    lastAt = at == null ? null : DateTime.tryParse(at);
  }

  /// บันทึกตำแหน่งที่ค้าง
  ///
  /// [total] ใช้ตัดสินว่าใกล้จบหรือยัง ส่ง null ได้ถ้าไม่รู้ความยาว
  Future<void> mark(String id, Duration position, Duration? total) async {
    final p = await SharedPreferences.getInstance();

    var pos = position;

    // ใกล้จบ หรือ เพิ่งเริ่ม → จำแค่ว่าเคยสวดบทนี้ แต่เริ่มใหม่ตั้งแต่ต้น
    if (total != null && total > Duration.zero) {
      if (total - position <= _tailThreshold) pos = Duration.zero;
    }
    if (position <= _headThreshold) pos = Duration.zero;

    lastId = id;
    lastPositionMs = pos.inMilliseconds;
    lastAt = DateTime.now();

    await p.setString(_kId, id);
    await p.setInt(_kPos, lastPositionMs);
    await p.setString(_kAt, lastAt!.toIso8601String());
  }

  /// ตำแหน่งที่ควรเริ่มเล่นของบทนี้
  /// บทอื่นที่ไม่ใช่บทล่าสุด ให้เริ่มจากต้นเสมอ
  Duration resumeFor(String id) =>
      id == lastId ? Duration(milliseconds: lastPositionMs) : Duration.zero;

  bool get hasResumePoint => lastId != null && lastPositionMs > 0;

  Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    lastId = null;
    lastPositionMs = 0;
    lastAt = null;
    await p.remove(_kId);
    await p.remove(_kPos);
    await p.remove(_kAt);
  }
}
