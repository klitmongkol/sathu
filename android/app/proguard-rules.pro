# ═══════════════════════════════════════════════════════════
#  PATH: android/app/proguard-rules.pro
#  โปรเจกต์: สาธุ
#
#  กฎย่อโค้ดตอน build release
#  ถ้าย่อผิดตัว แอปจะพังเฉพาะ release แต่ debug ปกติ
#  ซึ่งเป็นบั๊กที่หายากที่สุดประเภทหนึ่ง
# ═══════════════════════════════════════════════════════════

# just_audio ใช้ ExoPlayer ซึ่งเรียกคลาสผ่าน reflection
-keep class com.google.android.exoplayer2.** { *; }
-keep class androidx.media3.** { *; }
-dontwarn com.google.android.exoplayer2.**
-dontwarn androidx.media3.**

# Flutter embedding
-keep class io.flutter.** { *; }
-dontwarn io.flutter.**
