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
  static const _kSaved = 'saved_items';
  static const _kNotifyUpo = 'notify_uposatha';
  static const _kNotifyBuddha = 'notify_buddhist';
  static const _kNotifyState = 'notify_state';
  static const _kNotifyChinese = 'notify_chinese';
  static const _kNotifyChristian = 'notify_christian';
  static const _kNotifyMin = 'notify_minute';
  static const _kWifi = 'wifi_only';

  /// ธงบอกว่าเคยบังคับปิดสวิตช์ WiFi ให้แล้วหรือยัง
  ///
  /// ★ ต้องมี ไม่งั้นแก้ค่าตั้งต้นเฉย ๆ ไม่ช่วยใครเลย ★
  ///
  /// ผู้ใช้ที่ติดตั้งไปแล้วมีค่า true เขียนค้างอยู่ในเครื่อง
  /// เพราะ _save() เขียนทุกคีย์พร้อมกันทุกครั้งที่แตะการตั้งค่าอะไรก็ตาม
  /// การเปลี่ยนค่าตั้งต้นจึงมีผลกับคนลงใหม่เท่านั้น
  static const _kWifiMigrated = 'wifi_default_v2';
  static const _kTouched = 'bg_touched';
  static const _kMantraTab = 'mantra_tab';

  // ── ค่าเริ่มต้นที่ตกลงกันไว้ ──
  SceneKind scene = SceneKind.temple;
  FxKind fx = FxKind.dust;
  double level = 1.9; // เบา .45 · กลาง 1 · แรง 1.9
  bool fxOff = false;
  bool dimOnContent = true;
  bool autoSeason = true;
  /// ★ ตั้งต้นปิด — โหลดได้ทั้งเน็ตมือถือและ WiFi ★
  ///
  /// เดิมตั้งต้นเปิด ด้วยเจตนาว่าไม่อยากแอบใช้เน็ตมือถือของผู้ใช้
  /// แต่ของจริงคือผู้ใช้ที่ไม่มี WiFi เปิดแอปมาแล้วไม่มีเนื้อหาอะไรเลย
  /// และไม่รู้ว่าต้องไปปิดสวิตช์ในหน้าตั้งค่าก่อน
  ///
  /// แอปที่ว่างเปล่าแย่กว่าแอปที่ใช้เน็ตไปสองสามสิบเมกะไบต์
  /// คนที่ไม่อยากให้ใช้เน็ตมือถือยังไปเปิดสวิตช์เองได้
  bool wifiOnly = false;

  /// ── แจ้งเตือนวันพระ ──
  ///
  /// แยกสามสวิตช์เพราะคนละความสนใจ
  /// บางคนอยากรู้แค่วันพระ ไม่อยากถูกเตือนเรื่องวันหยุดราชการ
  bool notifyUposatha = false;
  bool notifyBuddhist = false;
  bool notifyState = false;

  /// วันไหว้จีน — ตรุษจีน สารทจีน ไหว้พระจันทร์ บ๊ะจ่าง กินเจ
  bool notifyChinese = false;

  /// วันคริสต์ — มีวันเดียวทั้งกลุ่มคือคริสต์มาส
  bool notifyChristian = false;

  /// ── บทที่ผู้ใช้บันทึกไว้ ──
  ///
  /// เก็บเป็นรหัสบท ไม่ใช่ตัวบทเอง
  /// บทที่ถูกลบจากเซิร์ฟจะหายจากรายการเองเพราะหาไม่เจอในแคตตาล็อก
  /// ไม่ต้องไล่ล้างรหัสค้าง
  ///
  /// เรียงตามลำดับที่กดบันทึก อันใหม่อยู่บนสุด
  List<String> saved = [];

  /// เวลาที่จะเตือน นับเป็นนาทีจากเที่ยงคืน
  ///
  /// ตั้งต้น ๗:๐๐ เพราะเป็นเวลาที่คนตื่นแล้วแต่ยังไม่ออกจากบ้าน
  /// ทันได้เตรียมตัวไปวัดหรือสวดมนต์ก่อนเริ่มวัน
  int notifyMinute = 7 * 60;

  /// ผู้ใช้เคยแตะการตั้งค่าฉากหลังหรือยัง — ถ้าเคย เซิร์ฟจะไม่ทับ
  bool bgTouched = false;

  /// ── แท็บล่าสุดในหมวดคลังบทสวด ──
  ///
  /// 0 = บทจากแอป · 1 = บทที่ผู้ใช้เขียนเอง
  ///
  /// ★ ค่าตั้งต้นต้องเป็น 0 ★
  /// คนเปิดแอปครั้งแรกยังไม่มีบทของตัวเองสักบท
  /// เปิดมาเจอแท็บว่างจะคิดว่าแอปไม่มีเนื้อหา
  int mantraTab = 0;

  SharedPreferences? _sp;

  /// อ่าน enum จากตัวเลขที่บันทึกไว้ แบบไม่มีทางเกินขอบ
  static T _pick<T>(List<T> values, int? i, T fallback) =>
      (i != null && i >= 0 && i < values.length) ? values[i] : fallback;

  Future<void> load() async {
    _sp = await SharedPreferences.getInstance();
    final sp = _sp!;
    // ★ ห้ามใช้ตัวเลขที่บันทึกไว้เป็น index ตรง ๆ ★
    //
    // ถ้าวันหลังตัดฉากหรือเอฟเฟกต์ออกสักตัว หรือผู้ใช้ถอยกลับไปรุ่นเก่า
    // ค่าเดิมจะเกินขอบ แล้ว load() โยน RangeError
    // ซึ่งแปลว่าแอปเปิดไม่ขึ้นถาวร เพราะค่าที่พังยังอยู่ในเครื่อง
    scene = _pick(SceneKind.values, sp.getInt(_kScene), SceneKind.temple);
    fx = _pick(FxKind.values, sp.getInt(_kFx), FxKind.dust);
    level = sp.getDouble(_kLevel) ?? 1.9;
    fxOff = sp.getBool(_kFxOff) ?? false;
    dimOnContent = sp.getBool(_kDim) ?? true;
    autoSeason = sp.getBool(_kAuto) ?? true;
    // ── บังคับปิดสวิตช์ WiFi หนึ่งครั้ง ──
    //
    // ★ ทำครั้งเดียวตลอดอายุการติดตั้ง ★
    // หลังจากนี้ถ้าผู้ใช้ไปเปิดเอง ค่าที่เขาเลือกจะอยู่ถาวร
    //
    // ★ ใช่ นี่คือการทับค่าที่ผู้ใช้บางคนอาจตั้งใจเปิดไว้ ★
    // ยอมแลก เพราะคนที่ติดอยู่กับแอปว่างเปล่ามีมากกว่า
    // และผลเสียคืออินเทอร์เน็ตสองสามสิบเมกะไบต์ ไม่ใช่ข้อมูลสูญหาย
    if (sp.getBool(_kWifiMigrated) ?? false) {
      wifiOnly = sp.getBool(_kWifi) ?? false;
    } else {
      wifiOnly = false;
      await sp.setBool(_kWifi, false);
      await sp.setBool(_kWifiMigrated, true);
    }
    bgTouched = sp.getBool(_kTouched) ?? false;
    mantraTab = sp.getInt(_kMantraTab) ?? 0;

    // ตั้งต้นปิดทั้งหมด — ผู้ใช้ต้องเปิดเอง
    // การเปิดให้เองแล้วส่งแจ้งเตือนโดยไม่ได้ขอ ทำให้คนถอนแอป
    notifyUposatha = sp.getBool(_kNotifyUpo) ?? false;
    notifyBuddhist = sp.getBool(_kNotifyBuddha) ?? false;
    notifyState = sp.getBool(_kNotifyState) ?? false;
    notifyChinese = sp.getBool(_kNotifyChinese) ?? false;
    notifyChristian = sp.getBool(_kNotifyChristian) ?? false;
    notifyMinute = sp.getInt(_kNotifyMin) ?? 7 * 60;
    saved = sp.getStringList(_kSaved) ?? [];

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
    await sp.setBool(_kNotifyUpo, notifyUposatha);
    await sp.setBool(_kNotifyBuddha, notifyBuddhist);
    await sp.setBool(_kNotifyState, notifyState);
    await sp.setBool(_kNotifyChinese, notifyChinese);
    await sp.setBool(_kNotifyChristian, notifyChristian);
    await sp.setInt(_kNotifyMin, notifyMinute);
    await sp.setStringList(_kSaved, saved);
    await sp.setBool(_kTouched, bgTouched);
    await sp.setInt(_kMantraTab, mantraTab);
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

  /// เปิดปิดสวิตช์แจ้งเตือน
  ///
  /// หน้าจอเป็นคนขอสิทธิ์เอง เพราะ Prefs ไม่ควรรู้จักระบบแจ้งเตือน
  /// ถ้าผู้ใช้ปฏิเสธสิทธิ์ หน้าจอต้องไม่เรียกเมธอดนี้
  void setNotify({
    bool? uposatha,
    bool? buddhist,
    bool? state,
    bool? chinese,
    bool? christian,
    int? minute,
  }) {
    if (uposatha != null) notifyUposatha = uposatha;
    if (buddhist != null) notifyBuddhist = buddhist;
    if (state != null) notifyState = state;
    if (chinese != null) notifyChinese = chinese;
    if (christian != null) notifyChristian = christian;
    if (minute != null) notifyMinute = minute;
    _save();
    notifyListeners();
  }

  /// เปิดสวิตช์ไหนอยู่บ้างไหม
  bool get anyNotifyOn =>
      notifyUposatha ||
      notifyBuddhist ||
      notifyState ||
      notifyChinese ||
      notifyChristian;

  bool isSaved(String id) => saved.contains(id);

  /// กดบันทึกหรือเอาออก
  ///
  /// อันที่เพิ่งบันทึกอยู่บนสุด เพราะคนมักหาของที่เพิ่งเจอ
  /// ไม่ใช่ของที่บันทึกไว้เมื่อปีที่แล้ว
  void toggleSaved(String id) {
    if (saved.remove(id)) {
      _save();
      notifyListeners();
      return;
    }
    saved.insert(0, id);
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

  /// จำแท็บที่ผู้ใช้กดค้างไว้ในหมวดคลังบทสวด
  ///
  /// เรียกทุกครั้งที่สลับแท็บ ไม่ต้องรอให้ออกจากหน้า
  /// ผู้ใช้ที่ปิดแอปทันทีหลังสลับจะได้ยังจำได้
  void setMantraTab(int i) {
    if (mantraTab == i) return;
    mantraTab = i;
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
