// ═══════════════════════════════════════════════════════════════
//  PATH: lib/viz_reader.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  อ่านไฟล์เส้นเสียงที่เซิร์ฟคำนวณมาให้
//
//    ไบต์  0–3    "SVZ1"
//    ไบต์  4      จำนวนย่าน = 12
//    ไบต์  5      เฟรมต่อวินาที = 12
//    ไบต์  6–9    จำนวนเฟรม (uint32 little-endian)
//    ไบต์ 10–13   ความยาวเสียงจริง หน่วยมิลลิวินาที
//    ไบต์ 14–     เนื้อข้อมูล เฟรมละ 12 ไบต์ ค่า 0–255
//
//  ★ ห้ามโหลดทั้งไฟล์เข้าหน่วยความจำ ★
//
//  กัณฑ์ 12 ชั่วโมงมีไฟล์ 6.2 MB และ 518,400 เฟรม
//  เครื่องเป้าหมายคือมือถือรุ่นเก่าของผู้สูงอายุ ซึ่งจะเจอปัญหาก่อนใคร
//
//  จึงขอเป็นช่วงด้วย HTTP range ตามที่ฝั่งเซิร์ฟยืนยันว่ารองรับ
//  (206 ผ่าน Cloudflare พร้อม content-range และแคช 4 ชั่วโมง)
//  โหลดล่วงหน้าไว้ราวหนึ่งนาที แล้วทยอยขอต่อไปเรื่อย ๆ
//
//  ★ ใช้ durationMs ในหัวไฟล์เทียบตำแหน่ง ห้ามใช้ frames ÷ fps ★
//  เศษของเฟรมสุดท้ายทำให้คลาดได้ราวครึ่งวินาที
//  ฟังยาว 40 นาทีแล้วเส้นคลาดครึ่งวินาที ตาเห็นชัดว่าไม่ตรงกับเสียง
// ═══════════════════════════════════════════════════════════════

import 'dart:async';

// foundation ให้ Uint8List มาด้วยแล้ว ไม่ต้อง import dart:typed_data ซ้ำ
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'models.dart';

class VizReader {
  /// ข้อมูลจากลิสต์ — ใช้เฉพาะ url เท่านั้น
  ///
  /// ★ ห้ามใช้ bands, frames, durationMs จากตัวนี้ในการคำนวณตำแหน่ง ★
  ///
  /// ลิสต์กับไฟล์อาจไม่ตรงกันได้ เช่นเซิร์ฟเปลี่ยนรูปแบบไฟล์แล้วแอปยังถือลิสต์เก่า
  /// ถ้าคำนวณจากเลขที่ผิด จะได้เส้นมั่วโดยไม่มี error ที่ไหนเลย
  /// ไม่มี 404 ไม่มี exception มีแต่ภาพบนจอที่ไม่ตรงกับเสียง
  ///
  /// จึงอ่านหัวไฟล์จริงก่อนเสมอ แล้วใช้ค่าจากหัวไฟล์
  final VizInfo info;

  /// ค่าที่อ่านจากหัวไฟล์จริง — ตัวนี้เท่านั้นที่เชื่อได้
  int _bands = 0;
  int _fps = 0;
  int _frames = 0;
  int _durationMs = 0;

  bool _headerRead = false;

  /// ไฟล์ไม่มีอยู่แล้ว — ลิสต์ในมือเก่า ต้องดึงใหม่
  bool _gone = false;

  /// ช่วงที่โหลดไว้แล้ว — เฟรมแรกที่มีในบัฟเฟอร์
  int _from = 0;
  Uint8List _buf = Uint8List(0);

  /// กำลังขอช่วงถัดไปอยู่ไหม กันไม่ให้ยิงซ้ำ
  bool _fetching = false;

  /// ยิงพลาดกี่ครั้งติด — พลาดมากพอก็เลิกพยายาม
  int _fails = 0;

  /// โหลดล่วงหน้าเท่าไร
  ///
  /// หนึ่งนาทีที่ 12 เฟรมต่อวินาทีคือ 720 เฟรม = 8.6 KB
  /// เล็กพอที่จะขอบ่อย ๆ ได้โดยไม่หน่วง และนานพอที่จะไม่ขอถี่เกินไป
  static const _window = 720;

  /// เหลือไม่ถึงเท่านี้ก็ขอช่วงถัดไป
  static const _lookahead = 240;

  VizReader(this.info);

  bool get ready => _headerRead && _buf.isNotEmpty;

  /// เจอ 404 — แปลว่าลิสต์ในมือเก่า ไม่ใช่ข้อมูลเสีย
  /// หน้าจอควรสั่งซิงก์ใหม่ ไม่ใช่ลองซ้ำที่ URL เดิม
  bool get needsFreshList => _gone;

  int get bands => _bands;

  /// เลิกพยายามแล้ว — เส้นจะนิ่ง แต่เสียงยังเล่นต่อได้ตามปกติ
  bool get gaveUp => _fails >= 3;

  /// อ่านหัวไฟล์ 14 ไบต์แรก
  ///
  /// ต้องทำก่อนอ่านเนื้อไฟล์เสมอ เพราะทุกการคำนวณตำแหน่งพึ่งค่าจากตรงนี้
  Future<bool> readHeader() async {
    if (_headerRead) return true;
    if (_gone) return false;

    try {
      final res = await http.get(
        Uri.parse(info.url),
        headers: {...Config.headers, 'Range': 'bytes=0-13'},
      ).timeout(const Duration(seconds: 10));

      if (res.statusCode == 404) {
        _gone = true;
        debugPrint('เส้นเสียง: ไฟล์ไม่มีแล้ว ลิสต์ในมือเก่า ต้องดึงลิสต์ใหม่');
        return false;
      }

      final b = res.bodyBytes;
      if (b.length < VizInfo.headerBytes) {
        _fails++;
        return false;
      }

      // ตรวจลายเซ็น SVZ1 ก่อน กันไฟล์ผิดรูปแบบ
      if (b[0] != 0x53 || b[1] != 0x56 || b[2] != 0x5A || b[3] != 0x31) {
        _fails = 3;
        debugPrint('เส้นเสียง: ไฟล์ไม่ใช่รูปแบบ SVZ1');
        return false;
      }

      _bands = b[4];
      _fps = b[5];
      _frames = b[6] | (b[7] << 8) | (b[8] << 16) | (b[9] << 24);
      _durationMs = b[10] | (b[11] << 8) | (b[12] << 16) | (b[13] << 24);

      if (_bands <= 0 || _fps <= 0 || _frames <= 0) {
        _fails = 3;
        return false;
      }

      _headerRead = true;
      _fails = 0;

      // เทียบกับลิสต์ ถ้าไม่ตรงให้รู้ไว้ แต่ยังใช้ค่าจากไฟล์
      if (info.bands != _bands) {
        debugPrint('เส้นเสียง: ลิสต์บอก ${info.bands} ย่าน '
            'แต่ไฟล์จริงมี $_bands ย่าน — ใช้ค่าจากไฟล์');
      }
      debugPrint('เส้นเสียง: $_bands ย่าน · $_fps เฟรมต่อวินาที · '
          '$_frames เฟรม · ${(_durationMs / 60000).toStringAsFixed(1)} นาที');

      return true;
    } catch (e) {
      _fails++;
      debugPrint('เส้นเสียง: อ่านหัวไฟล์ไม่สำเร็จ $e');
      return false;
    }
  }

  /// ตำแหน่งไบต์ของเฟรม — คิดจากค่าในหัวไฟล์เท่านั้น
  int _offsetOf(int frame) => VizInfo.headerBytes + frame * _bands;

  /// เฟรมที่ตรงกับเวลานี้ — ใช้ durationMs จากหัวไฟล์
  int _frameAt(Duration t) {
    if (_durationMs <= 0) return 0;
    final f = (t.inMilliseconds / _durationMs * _frames).floor();
    return f.clamp(0, _frames > 0 ? _frames - 1 : 0);
  }

  /// ค่าของทุกย่านที่เวลานี้ คืนค่า 0–1
  ///
  /// ไม่มีข้อมูลช่วงนั้น = คืนค่าว่าง ให้ตัววาดตัดสินใจเอง
  /// ห้ามคืนค่าสุ่มหรือค่าเดา เพราะเส้นจะเต้นทั้งที่เสียงเงียบ
  List<double>? at(Duration t) {
    if (_buf.isEmpty) return null;

    final frame = _frameAt(t);
    final idx = (frame - _from) * _bands;

    if (idx < 0 || idx + _bands > _buf.length) {
      _maybeFetch(frame);
      return null;
    }

    // ใกล้หมดช่วงแล้วก็ขอต่อไว้ก่อน
    final left = (_buf.length ~/ _bands) - (frame - _from);
    if (left < _lookahead) _maybeFetch(frame);

    return [
      for (var b = 0; b < _bands; b++) _buf[idx + b] / 255.0,
    ];
  }

  /// สั่งโหลดช่วงที่ครอบเวลานี้
  Future<void> seekTo(Duration t) async {
    if (!await readHeader()) return;
    final frame = _frameAt(t);
    // กระโดดไกลจนหลุดช่วงเดิม = ทิ้งของเก่าแล้วเริ่มใหม่
    final inBuf = frame >= _from &&
        frame < _from + (_buf.length ~/ _bands);
    if (!inBuf) {
      _buf = Uint8List(0);
      await _fetch(frame);
    }
  }

  void _maybeFetch(int frame) {
    if (_fetching || gaveUp) return;
    unawaited(_fetch(frame));
  }

  Future<void> _fetch(int startFrame) async {
    if (_fetching || gaveUp || _gone) return;
    if (!_headerRead && !await readHeader()) return;
    _fetching = true;

    try {
      // เผื่อไปข้างหน้าอย่างเดียว ไม่ต้องเผื่อย้อนหลัง
      // เพราะคนฟังธรรมเทศนาเดินหน้าเป็นหลัก
      final from = startFrame.clamp(0, _frames - 1);
      final to = (from + _window).clamp(0, _frames);

      final begin = _offsetOf(from);
      final end = _offsetOf(to) - 1;

      final res = await http.get(
        Uri.parse(info.url),
        headers: {
          ...Config.headers,
          'Range': 'bytes=$begin-$end',
        },
      ).timeout(const Duration(seconds: 12));

      // 206 = ได้เฉพาะช่วงที่ขอ · 200 = เซิร์ฟส่งทั้งไฟล์มา
      if (res.statusCode == 206) {
        _from = from;
        _buf = res.bodyBytes;
        _fails = 0;
      } else if (res.statusCode == 200) {
        // ไม่รองรับ range — ตัดเอาเฉพาะส่วนที่ต้องการ
        // เปลืองเน็ตแต่ยังทำงานได้ ดีกว่าเส้นตายไปเลย
        final all = res.bodyBytes;
        if (all.length > VizInfo.headerBytes) {
          _from = 0;
          _buf = all.sublist(VizInfo.headerBytes);
          _fails = 0;
        }
      } else if (res.statusCode == 404) {
        _gone = true;
      } else {
        _fails++;
      }
    } catch (e) {
      _fails++;
      debugPrint('อ่านเส้นเสียงไม่สำเร็จ: $e');
    } finally {
      _fetching = false;
    }
  }
}
