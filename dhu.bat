@echo off
chcp 65001 > nul
setlocal

rem ===== Android Auto DHU をワンクリックで起動 =====
rem 前提：スマホを USB で接続し、Android Auto の「ヘッドユニット サーバーを起動」を実行済み
rem 端末が複数つながっている場合は USB 接続の実機を自動で選ぶ。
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

rem 1 回目：USB 接続の実機だけを候補にする（Wi-Fi 接続の IP:ポート とエミュレータは除外）
set "COUNT=0"
for /f "skip=1 tokens=1,2" %%a in ('""%ADB%" devices"') do (
    if "%%b"=="device" call :add_usb "%%a"
)
rem USB 実機が無ければ 2 回目：状態が device の端末をすべて候補にする
if %COUNT%==0 (
    for /f "skip=1 tokens=1,2" %%a in ('""%ADB%" devices"') do (
        if "%%b"=="device" call :add_any "%%a"
    )
)

if %COUNT%==0 goto :no_device
if %COUNT%==1 (
    set "SERIAL=%DEV1%"
    goto :check_device
)

rem 候補が複数ある場合は番号で選ばせる
echo 接続先の端末を選んでください。
for /l %%i in (1,1,%COUNT%) do call echo   %%i: %%DEV%%i%%
set "CHOICE="
set /p "CHOICE=番号: "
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
:add_usb
rem シリアルに「:」を含む（Wi-Fi 接続）か emulator- で始まるものは除外
echo %~1| findstr /r /c:":" /c:"^emulator-" > nul
if %errorlevel%==0 exit /b 0
:add_any
set /a COUNT+=1
set "DEV%COUNT%=%~1"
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
