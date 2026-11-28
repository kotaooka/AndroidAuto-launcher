@echo off
chcp 65001 > nul
setlocal

rem ===== Android Auto DHU をワンクリックで起動 =====
rem 前提：スマホを USB で接続し、Android Auto の「ヘッドユニット サーバーを起動」を実行済み
rem 端末が複数つながっている場合は一覧から選ぶ（Enter で USB 接続の実機）。
rem 対象を固定したいときは、事前に set ANDROID_SERIAL=<シリアル> を実行しておく。

set "SDK=%LOCALAPPDATA%\Android\Sdk"
set "DHU_DIR=%SDK%\extras\google\auto"

rem adb は PATH にあればそれを、なければ SDK 内のものを使う
where adb > nul 2>&1
if %errorlevel%==0 (
    set "ADB=adb"
) else (
    set "ADB=%SDK%\platform-tools\adb.exe"
)

if not exist "%DHU_DIR%\desktop-head-unit.exe" (
    echo [エラー] DHU が見つかりません: %DHU_DIR%
    echo SDK Manager で「Android Auto Desktop Head Unit Emulator」を入れてください。
    goto :fail
)

rem ===== 接続先の端末を決める =====
set "SERIAL=%ANDROID_SERIAL%"
if defined SERIAL goto :check_device

rem adb devices のうち状態が device の端末をすべて候補にする
set "COUNT=0"
set "DEFAULT="
for /f "skip=1 tokens=1,2" %%a in ('""%ADB%" devices"') do (
    if "%%b"=="device" call :add_device "%%a"
)

if %COUNT%==0 goto :no_device
if %COUNT%==1 (
    set "SERIAL=%DEV1%"
    goto :check_device
)

rem 候補が複数ある場合は一覧から番号で選ばせる（USB 実機があれば Enter でそれを選ぶ）
echo 接続先の端末を選んでください。
for /l %%i in (1,1,%COUNT%) do call echo   %%i: %%DEV%%i%%  [%%KIND%%i%%]
set "CHOICE="
if defined DEFAULT goto :ask_default
set /p "CHOICE=番号: "
goto :resolve_choice
:ask_default
set "CHOICE=%DEFAULT%"
set /p "CHOICE=番号 [Enter で %DEFAULT%]: "
:resolve_choice
if not defined CHOICE goto :bad_choice
call set "SERIAL=%%DEV%CHOICE%%%"
if not defined SERIAL goto :bad_choice

:check_device
echo 接続先: %SERIAL%
"%ADB%" -s %SERIAL% get-state > nul 2>&1
if not %errorlevel%==0 goto :no_device

rem ヘッドユニットサーバーへのポート転送
"%ADB%" -s %SERIAL% forward tcp:5277 tcp:5277
if not %errorlevel%==0 (
    echo [エラー] ポート転送に失敗しました。
    goto :fail
)

echo DHU を起動します。「Waiting for phone」のままなら、スマホでヘッドユニット サーバーを起動し直してください。
cd /d "%DHU_DIR%"
desktop-head-unit.exe %*
if not %errorlevel%==0 (
    echo [エラー] DHU が異常終了しました。終了コード: %errorlevel%
    goto :fail
)
endlocal
exit /b 0

rem ===== サブルーチン =====
:add_device
rem 候補に追加し、接続の種類を判定する（IP:ポート とワイヤレスデバッグの mDNS 名は Wi-Fi、emulator- はエミュレータ、それ以外は USB）
set /a COUNT+=1
set "DEV%COUNT%=%~1"
set "KIND=USB"
echo %~1| findstr /b /c:"emulator-" > nul
if %errorlevel%==0 set "KIND=エミュレータ"
echo %~1| findstr /c:":" /c:"._adb-tls-" > nul
if %errorlevel%==0 set "KIND=Wi-Fi"
set "KIND%COUNT%=%KIND%"
rem 最初に見つかった USB 実機を既定値にする
if "%KIND%"=="USB" if not defined DEFAULT set "DEFAULT=%COUNT%"
exit /b 0

rem ===== エラー終了 =====
:bad_choice
echo [エラー] 番号が正しくありません。
goto :fail

:no_device
echo [エラー] スマホが認識されていません。USB 接続と USB デバッグの許可を確認してください。
echo.
echo ----- adb devices の出力 -----
"%ADB%" devices
goto :fail

:fail
echo.
pause
endlocal
exit /b 1
