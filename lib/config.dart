// ═══════════════════════════════════════════════════════════════
//  PATH: lib/config.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  ★★★ ไฟล์เดียวที่ต้องแก้เวลา URL เปลี่ยน ★★★
// ═══════════════════════════════════════════════════════════════

class Config {
  /// ที่อยู่เซิร์ฟเวอร์ (โดเมนถาวร — ไม่ควรต้องแก้อีก)
  ///
  ///   production       → https://sathu.klit-developer.dev
  ///   Android emulator → http://10.0.2.2:8080
  ///   Windows / Chrome → http://localhost:8080
  ///
  /// ถ้าเปลี่ยนโดเมน อย่าลืมแก้ฝั่งเซิร์ฟด้วย
  /// ไม่งั้น URL ไฟล์ใน /v1/list จะชี้ไปที่เก่า
  ///   php artisan chant:url https://โดเมนใหม่
  static const String baseUrl = 'https://sathu.klit-developer.dev';

  /// header ที่ส่งทุก request
  ///
  /// ngrok-skip-browser-warning ไม่จำเป็นแล้วเมื่อใช้โดเมนจริง
  /// แต่คงไว้ไม่เสียหาย เผื่อสลับกลับไป tunnel ตอน debug
  static const Map<String, String> headers = {
    'ngrok-skip-browser-warning': '1',
    'Accept': 'application/json',
  };

  /// รุ่นของแอป — ใช้เทียบกับ min_app ที่เซิร์ฟส่งมา
  static const String appVersion = '1.0.0';
}
