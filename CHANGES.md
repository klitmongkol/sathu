# สิ่งที่เปลี่ยนในรอบนี้

## ไฟล์ใหม่

| ไฟล์ | หน้าที่ |
|---|---|
| `lib/karaoke.dart` | อ่านไฟล์คาราโอเกะ (schema 1) แปลงวินาทีทศนิยมเป็น Duration หาบรรทัด/พยางค์ปัจจุบัน |
| `lib/bundled.dart` | อ่าน `assets/seed/seed.json` — บทที่ฝังมากับแอป ไม่เกี่ยวกับระบบซิงก์ |
| `lib/screens/player.dart` | หน้าสวดมนต์ เล่นเสียง + ไฮไลต์คาราโอเกะทีละพยางค์ |
| `assets/seed/**` | บทตัวอย่าง "ทดสอบ" พร้อมเสียง m4a 83 วินาที |

## ไฟล์ที่แก้

**`lib/config.dart`** — `baseUrl` เปลี่ยนจาก ngrok เป็น `https://sathu.klit-developer.dev`

**`android/app/src/main/AndroidManifest.xml`** — เพิ่ม `INTERNET` และ `ACCESS_NETWORK_STATE`
(ก่อนหน้านี้ไม่มีเลย แอปบน Android จะซิงก์ไม่ได้)

**`pubspec.yaml`** — เพิ่ม `just_audio: ^0.9.42` และประกาศ `assets/seed/`

**`lib/screens/pages.dart`** — เพิ่มเมธอด `_bundledRow` และให้ `CategoryScreen`
แสดงบทที่ฝังมากับแอปไว้บนสุด ต่อด้วยรายการจากเซิร์ฟตามเดิม
ตรรกะเดิมของการโหลด/สถานะไม่ถูกแตะ

## ไฟล์ที่ไม่ได้แตะ

`sync.dart` · `storage.dart` · `models.dart` · `main.dart` · `theme.dart` ·
`prefs.dart` · `background.dart` · `home.dart` · `settings.dart` · `splash.dart`

---

## วิธีรัน

```
flutter pub get
flutter run -d windows
```

เข้าหมวด **บทสวดมนต์** → เห็นรายการ "ทดสอบ" จุดสีทอง เขียนว่า
`1:23 · คาราโอเกะ · มากับแอป` → แตะเพื่อเปิดหน้าสวด

หมายเหตุ: seed ตั้ง `category` เป็น `katha` แต่ `kind` เป็น `chant`
โค้ดเดิมกรองด้วย `kind` บทนี้จึงอยู่ในหมวดบทสวดมนต์ ไม่ใช่คาถา

---

## ยังไม่ได้ทำ (ต้องตัดสินใจเอง)

- `applicationId` ยังเป็น `com.example.sathu` — Play ปฏิเสธ และเปลี่ยนทีหลังไม่ได้
- ยังเซ็นด้วย debug key — ต้องสร้าง keystore เอง
- `pubspec version 0.1.0` ไม่ตรงกับ `Config.appVersion 1.0.0`
- ไอคอนยังเป็นค่าเริ่มต้นของ Flutter
- `capabilities` ของ seed ประกาศ `translation` แต่ในไฟล์ไม่มีคำแปล

## หมายเหตุเรื่อง zip

ลบ `build/` และ `*/ephemeral/` ออกเพื่อลดขนาด (เดิมรวมกัน 500+ MB)
`flutter pub get` จะสร้างกลับมาให้เองทั้งหมด

---

# แก้รอบที่ 2 — เสียงไม่เล่นบน Windows

## อาการ
`MissingPluginException ... com.ryanheise.just_audio.methods`

## สาเหตุ
`just_audio` ไม่มีตัวรองรับ Windows/Linux มาในตัว — มีแต่ Android, iOS,
macOS, Web ต้องเพิ่มแพ็กเกจแยกถึงจะเล่นบนเดสก์ท็อปได้

## แก้
`pubspec.yaml` เพิ่ม `just_audio_windows: ^0.2.2`
แค่ใส่ใน dependencies พอ ไม่ต้องแก้โค้ดหรือเรียก init อะไรเพิ่ม
บน Android/iOS แพ็กเกจนี้จะถูกข้ามไปเอง ไม่กระทบขนาดไฟล์

## แก้พ่วง — คาราโอเกะกระตุก

`positionStream` ของ just_audio ส่งค่ามาราว 5 ครั้งต่อวินาที
พยางค์ในบทสวดยาวราว 300 ms ไฮไลต์จึงกระโดดข้ามพยางค์

เปลี่ยนมาใช้ `Ticker` อ่าน `_player.position` เองทุกเฟรม (60 fps)
ค่านั้นคำนวณจากจุดอ้างอิงล่าสุดบวกเวลาที่ผ่านไป ละเอียดพอ
และวาดใหม่เฉพาะตอนพยางค์หรือวินาทีเปลี่ยนจริง ไม่ใช่ทุกเฟรม
