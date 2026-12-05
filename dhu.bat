@echo off
chcp 65001 > nul
setlocal


set "SDK=%LOCALAPPDATA%\Android\Sdk"
set "DHU_DIR=%SDK%\extras\google\auto"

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

set "SERIAL=%ANDROID_SERIAL%"
if defined SERIAL goto :check_device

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

:add_device
set /a COUNT+=1
set "DEV%COUNT%=%~1"
set "KIND=USB"
echo %~1| findstr /b /c:"emulator-" > nul
if %errorlevel%==0 set "KIND=エミュレータ"
echo %~1| findstr /c:":" /c:"._adb-tls-" > nul
if %errorlevel%==0 set "KIND=Wi-Fi"
set "KIND%COUNT%=%KIND%"
if "%KIND%"=="USB" if not defined DEFAULT set "DEFAULT=%COUNT%"
exit /b 0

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
