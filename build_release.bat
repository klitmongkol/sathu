@echo off
chcp 65001 >nul
title สาธุ - build release AAB

cd /d "D:\Mywork\GitHub\googleplay\sathu"
if errorlevel 1 goto nodir

set "LOG=%CD%\build_log.txt"
set "AAB=%CD%\build\app\outputs\bundle\release\app-release.aab"

echo ============================================================
echo   สาธุ - build release AAB
echo   %DATE% %TIME%
echo   log: %LOG%
echo ============================================================

echo ============================================================> "%LOG%"
echo  สาธุ - build release AAB>> "%LOG%"
echo  %DATE% %TIME%>> "%LOG%"
echo ============================================================>> "%LOG%"

echo.
echo ------------------------------------------------------------
echo  [1/4] flutter --version
echo ------------------------------------------------------------
echo.>> "%LOG%"
echo ---- [1/4] flutter --version ---->> "%LOG%"
flutter --version 2>&1 | powershell -NoProfile -Command "$input | Tee-Object -Append -FilePath '%LOG%'"

echo.
echo ------------------------------------------------------------
echo  [2/4] flutter clean
echo ------------------------------------------------------------
echo.>> "%LOG%"
echo ---- [2/4] flutter clean ---->> "%LOG%"
flutter clean 2>&1 | powershell -NoProfile -Command "$input | Tee-Object -Append -FilePath '%LOG%'"

echo.
echo ------------------------------------------------------------
echo  [3/4] flutter pub get
echo ------------------------------------------------------------
echo.>> "%LOG%"
echo ---- [3/4] flutter pub get ---->> "%LOG%"
flutter pub get 2>&1 | powershell -NoProfile -Command "$input | Tee-Object -Append -FilePath '%LOG%'"

echo.
echo ------------------------------------------------------------
echo  [4/4] flutter build appbundle --release
echo  ขั้นนี้นานหลายนาที อย่าปิดหน้าต่าง
echo ------------------------------------------------------------
echo.>> "%LOG%"
echo ---- [4/4] flutter build appbundle --release ---->> "%LOG%"
flutter build appbundle --release 2>&1 | powershell -NoProfile -Command "$input | Tee-Object -Append -FilePath '%LOG%'"

echo.
echo ============================================================
if exist "%AAB%" (
  echo   สำเร็จ - ได้ไฟล์ AAB แล้ว
  for %%F in ("%AAB%") do echo   ขนาด: %%~zF bytes   เวลา: %%~tF
  echo   ที่อยู่: %AAB%
  echo.
  echo   บอก Claude ได้เลยว่า build เสร็จแล้ว
) else (
  echo   ★ ไม่สำเร็จ - ไม่พบไฟล์ AAB
  echo   เปิด build_log.txt ดูสาเหตุ หรือบอก Claude ให้อ่านให้
)
echo   log: %LOG%
echo ============================================================
echo.
pause
exit /b

:nodir
echo ไม่พบโฟลเดอร์ D:\Mywork\GitHub\googleplay\sathu
pause
exit /b
