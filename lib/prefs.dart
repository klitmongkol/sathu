// ═══════════════════════════════════════════════════════════════
//  PATH: lib/prefs.dart
//  โปรเจกต์: สาธุ — แอปมือถือ
//
//  ค่าที่ผู้ใช้ตั้งเอง เก็บในเครื่อง
//
//  ลำดับความสำคัญ
//    1. ผู้ใช้เลือกเอง        ← ชนะทุกอย่าง
//    2. เทศกาลจากเซิร์ฟเวอร์  ← ใช้เมื่อเปิด autoSeason และผู้ใช้ยังไม่เคยเลือก
//    3. ค่าเริ่มต้นใน ui_versions
//
//  ถ้าผู้ใช้เคยเลือกเองแล้ว เซิร์ฟเวอร์จะไม่ทับ
//  ไม่งั้นวันพระมาถึง ฉากที่เขาตั้งไว้จะเปลี่ยนเองโดยไม่รู้ตัว
// ═══════════════════════════════════════════════════════════════

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ภาพฉากหลัง
enum SceneKind { temple, dawn, forest, night }

/// ชนิดเอฟเฟกต์
enum FxKind { none, dust, smoke, petals, breath, shaft, stars, ripple, ember }

const sceneNames = {
  SceneKind.temple: 'วิหารทอง',
  SceneKind.dawn: 'อรุณรุ่ง',
  SceneKind.forest: 'ป่าเช้า',
  SceneKind.night: 'คืนเดือนมืด',
};

const fxNames = {
  FxKind.none: 'ไม่มี',
  FxKind.dust: 'ผงทองลอย',
  FxKind.smoke: 'ควันธูป',
  FxKind.petals: 'กลีบบัวร่วง',
  FxKind.breath: 'รัศมีหายใจ',
  FxKind.shaft: 'แสงลอด',
  FxKind.stars: 'ประกายดาว',
  FxKind.ripple: 'ระลอกน้ำ',
  FxKind.ember: 'ประกายไฟ',
};

const fxGlyphs = {
  FxKind.none: '—',
  FxKind.dust: '✧',
  FxKind.smoke: '≋',
  FxKind.petals: '❁',
  FxKind.breath: '◎',
  FxKind.shaft: '◫',
  FxKind.stars: '✦',
  FxKind.ripple: '◯',
  FxKind.ember: '✺',
};

class Prefs extends ChangeNotifier {
  static const _kScene = 'scene';
  static const _kFx = 'fx';
  static const _kLevel = 'fx_level';
  static const _kFxOff = 'fx_off';
  static const _kDim = 'fx_dim_content';
  static const _kAuto = 'fx_auto_season';
  static const _kWifi = 'wifi_only';
  static const _kTouched = 'bg_touched';

  // ── ค่าเริ่มต้นที่ตกลงกันไว้ ──
  SceneKind scene = SceneKind.temple;
  FxKind fx = FxKind.dust;
  double level = 1.9; // เบา .45 · กลาง 1 · แรง 1.9
  bool fxOff = false;
  bool dimOnContent = true;
  bool autoSeason = true;
  bool wifiOnly = true;

  /// ผู้ใช้เคยแตะการตั้งค่าฉากหลังหรือยัง — ถ้าเคย เซิร์ฟจะไม่ทับ
  bool bgTouched = false;

  SharedPreferences? _sp;

  Future<void> load() async {
    _sp = await SharedPreferences.getInstance();
    final sp = _sp!;
    scene = SceneKind.values[sp.getInt(_kScene) ?? SceneKind.temple.index];
    fx = FxKind.values[sp.getInt(_kFx) ?? FxKind.dust.index];
    level = sp.getDouble(_kLevel) ?? 1.9;
    fxOff = sp.getBool(_kFxOff) ?? false;
    dimOnContent = sp.getBool(_kDim) ?? true;
    autoSeason = sp.getBool(_kAuto) ?? true;
    wifiOnly = sp.getBool(_kWifi) ?? true;
    bgTouched = sp.getBool(_kTouched) ?? false;
    notifyListeners();
  }

  Future<void> _save() async {
    final sp = _sp;
    if (sp == null) return;
    await sp.setInt(_kScene, scene.index);
    await sp.setInt(_kFx, fx.index);
    await sp.setDouble(_kLevel, level);
    await sp.setBool(_kFxOff, fxOff);
    await sp.setBool(_kDim, dimOnContent);
    await sp.setBool(_kAuto, autoSeason);
    await sp.setBool(_kWifi, wifiOnly);
    await sp.setBool(_kTouched, bgTouched);
  }

  void setScene(SceneKind v) {
    scene = v;
    bgTouched = true;
    _save();
    notifyListeners();
  }

  void setFx(FxKind v) {
    fx = v;
    bgTouched = true;
    _save();
    notifyListeners();
  }

  void setLevel(double v) {
    level = v;
    bgTouched = true;
    _save();
    notifyListeners();
  }

  void toggleFxOff() {
    fxOff = !fxOff;
    bgTouched = true;
    _save();
    notifyListeners();
  }

  void toggleDim() {
    dimOnContent = !dimOnContent;
    _save();
    notifyListeners();
  }

  void toggleAuto() {
    autoSeason = !autoSeason;
    _save();
    notifyListeners();
  }

  void toggleWifi() {
    wifiOnly = !wifiOnly;
    _save();
    notifyListeners();
  }

  void resetBackground() {
    scene = SceneKind.temple;
    fx = FxKind.dust;
    level = 1.9;
    fxOff = false;
    dimOnContent = true;
    autoSeason = true;
    bgTouched = false;
    _save();
    notifyListeners();
  }

  /// ความแรงที่ใช้จริงในแต่ละหน้า
  ///
  /// หน้าที่มีตัวอักษรเยอะต้องเบาลง ไม่งั้นอนุภาคจะวิ่งผ่านตัวอักษร
  /// ตลอดเวลา ทำให้ตาล้าและอ่านผิดบรรทัด
  double effectiveLevel({required bool contentScreen}) {
    if (fxOff) return 0;
    if (contentScreen && dimOnContent) return level * 0.34;
    return level;
  }
}
