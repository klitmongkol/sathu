package dev.klitdeveloper.sathu

import com.ryanheise.audioservice.AudioServiceActivity

// สืบทอดจาก AudioServiceActivity แทน FlutterActivity
//
// จำเป็นเพราะเมื่อผู้ใช้แตะแถบควบคุมบนหน้าจอล็อก ระบบจะเรียกกลับมาที่แอป
// ถ้าเป็น FlutterActivity ธรรมดา แอปจะเปิดใหม่ทั้งตัวแทนที่จะกลับมาหน้าเดิม
// และเสียงที่เล่นอยู่จะถูกตัด
class MainActivity : AudioServiceActivity()
