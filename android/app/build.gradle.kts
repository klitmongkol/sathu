import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// อ่านรหัสเซ็นแอปจาก android/key.properties ซึ่งไม่เข้า git
// ไม่มีไฟล์นี้ก็ยัง build ได้ แค่จะเซ็นด้วย debug key แทน
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasKeystore = keystorePropertiesFile.exists()
if (hasKeystore) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "dev.klitdeveloper.sathu"
    // ต้องไม่ต่ำกว่า targetSdk ไม่งั้นคอมไพล์ไม่ผ่าน
    compileSdk = 36

    // ปลั๊กอินเสียงและ path_provider ขอ NDK 27 ทั้งหมด
    // ถ้าปล่อยเป็นค่าเริ่มต้น (26) debug จะผ่านแต่ release
    // อาจได้ native library ปนคนละเวอร์ชัน — ต้นเหตุคลาสสิกของ
    // อาการ "debug มีเสียง release เงียบ"
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11

        // ★ flutter_local_notifications บังคับให้เปิด ★
        //
        // ตัวนั้นใช้คลาสจัดการเวลาแบบใหม่ที่ Android รุ่นเก่าไม่มี
        // desugaring แปลงให้ใช้ได้บนรุ่นเก่าด้วย
        //
        // ขาดอันนี้จะบิลด์ไม่ผ่าน พร้อมข้อความยาวเหยียดที่อ่านไม่รู้เรื่อง
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // ต้องตรงกับที่ลงทะเบียนไว้ใน Play Console เป๊ะ
        // และเปลี่ยนไม่ได้อีกหลังปล่อยรุ่นแรก
        applicationId = "dev.klitdeveloper.sathu"
        // ★ Play automatic protection ต้องการ 24 ขึ้นไป ★
        //
        // ไม่ใช้ flutter.minSdkVersion เพราะ Flutter รุ่นที่ติดตั้งอยู่
        // ให้ 21 ซึ่ง Play เปิดฟีเจอร์ป้องกันการดัดแปลงให้ไม่ได้
        //
        // ผล: ตัดเครื่อง Android 5.0–6.0 (API 21–23) ออก
        minSdk = 24

        // ★ Play บังคับ 36 ขึ้นไป ★
        //
        // ไม่ใช้ flutter.targetSdkVersion เพราะ Flutter รุ่นที่ติดตั้งอยู่
        // ยังให้ 35 ซึ่ง Play ปฏิเสธตั้งแต่ตอนอัปโหลด
        //
        // ระบุเลขตรง ๆ จึงเป็นทางเดียวที่ผ่านโดยไม่ต้องรออัป Flutter
        //
        // ★ เปลี่ยนกลับเป็น flutter.targetSdkVersion ได้เมื่ออัป Flutter แล้ว ★
        // ตรวจด้วย: flutter --version แล้วดูว่ารุ่นใหม่ให้ 36 หรือยัง
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (hasKeystore) {
                keyAlias = keystoreProperties["keyAlias"] as String?
                keyPassword = keystoreProperties["keyPassword"] as String?
                storePassword = keystoreProperties["storePassword"] as String?
                val storePath = keystoreProperties["storeFile"] as String?
                if (storePath != null) {
                    storeFile = file(storePath)
                }
            }
        }
    }

    buildTypes {
        release {
            // มี keystore = เซ็นจริง · ไม่มี = ถอยไป debug key
            // ทำให้ `flutter run --release` ยังทำงานได้บนเครื่องตัวเอง
            // แต่ AAB ที่ได้จะอัปขึ้น Play ไม่ได้
            signingConfig = if (hasKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }

            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

dependencies {
    // ตัวแปลงคลาสเวลาให้ใช้ได้บน Android รุ่นเก่า
    // ต้องมีคู่กับ isCoreLibraryDesugaringEnabled ข้างบน
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}