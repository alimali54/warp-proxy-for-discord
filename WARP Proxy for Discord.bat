@echo off
setlocal enabledelayedexpansion
title WARP Proxy for Discord v1.2

:: Karakter seti uyumu
chcp 1254 >nul

echo ==============================================================
echo [!] DÝKKAT: Cloudflare One Client üzerinden "Yerel Proxy" 
echo (Local Proxy) modunun açýk ve 127.0.0.1:40000 portunda 
echo çalýþtýðýndan emin olun.
echo ==============================================================
echo.
echo 127.0.0.1:40000 portu kontrol ediliyor...

:PORT_KONTROL
netstat -an | findstr "127.0.0.1:40000" | findstr "LISTENING" >nul
if !errorlevel! neq 0 (
    echo.
    echo [-] HATA: 127.0.0.1:40000 portunda çalýþan bir proxy bulunamadý!
    echo Lütfen Cloudflare One Client uygulamasýndan "Yerel Proxy" 
    echo ayarýný açtýðýnýzdan emin olun.
    echo Tekrar kontrol etmek için bir tuþa basýn...
    pause >nul
    goto PORT_KONTROL
)

echo [+] WARP Proxy (127.0.0.1:40000) aktif durumda! Ýþleme devam ediliyor...
echo.

:: --- YAPILANDIRMA ---
set "SINGBOX_EXE=sing-box.exe"
set "SINGBOX_CONFIG=sing-box.json"
set "DLL_SOURCE=version.dll"
set "INI_SOURCE=drover.ini"
set "SINGBOX_PORT=40001"
set "VBS_NAME=opendiscord.vbs"

set "VBS_PATH=%~dp0%VBS_NAME%"
set "FULL_SINGBOX_PATH=%~dp0%SINGBOX_EXE%"
set "FULL_SINGBOX_CONFIG_PATH=%~dp0%SINGBOX_CONFIG%"
set "FULL_DLL_SOURCE=%~dp0%DLL_SOURCE%"
set "FULL_INI_SOURCE=%~dp0%INI_SOURCE%"

echo [+] Baþlatýcý dosyasý (VBS) oluþturuluyor...

:: --- VBS OLUÞTURMA ---
(
echo Option Explicit
echo Dim fso, shell, localAppData, discordPath, latestAppFolder, appSubFolder, targetDll,targetIni, command, pName, processes
echo Dim proxyKey, tempFile, psCommand, exitCode, updaterResult, ts
echo Set fso = CreateObject^("Scripting.FileSystemObject"^)
echo Set shell = CreateObject^("WScript.Shell"^)
echo.
echo ' --- Mevcut süreçleri zorla sonlandýr ---
echo processes = Array^("sing-box.exe", "discord.exe"^)
echo For Each pName In processes
echo     On Error Resume Next
echo     shell.Run "taskkill /F /T /IM " ^& pName, 0, True
echo     On Error GoTo 0
echo Next
echo WScript.Sleep 100
echo.
echo ' --- sing-box'ý Arka Planda Baþlat ---
echo shell.Run "cmd /c start """" /b ""%FULL_SINGBOX_PATH%"" run -c ""%FULL_SINGBOX_CONFIG_PATH%""", 0, False
echo WScript.Sleep 100
echo.
echo ' --- Discord LocalAppData Klasörünü Hedef Al ---
echo localAppData = shell.ExpandEnvironmentStrings^("%%localappdata%%"^)
echo discordPath = localAppData ^& "\Discord"
echo.
echo If fso.FolderExists^(discordPath^) Then
echo     ' app- ile baþlayan aktif sürüm klasörünü doðrudan buluyoruz
echo     For Each appSubFolder In fso.GetFolder^(discordPath^).SubFolders
echo         If InStr^(LCase^(appSubFolder.Name^), "app-"^) ^> 0 Then
echo             latestAppFolder = appSubFolder.Path
echo         End If
echo     Next
echo.
echo     ' Eðer sürüm klasörü bulunduysa DLL kopyala ve Discord'u baþlat
echo     If Not latestAppFolder = "" Then
echo         targetDll = latestAppFolder ^& "\version.dll"
echo         targetIni = latestAppFolder ^& "\drover.ini"
echo.
echo         If fso.FileExists^("%FULL_DLL_SOURCE%"^) Then
echo             On Error Resume Next
echo             fso.CopyFile "%FULL_DLL_SOURCE%", targetDll, True
echo             On Error GoTo 0
echo         End If
echo.
echo         If fso.FileExists^("%FULL_INI_SOURCE%"^) Then
echo             On Error Resume Next
echo             fso.CopyFile "%FULL_INI_SOURCE%", targetIni, True
echo             On Error GoTo 0
echo         End If
echo.
echo         shell.Run "cmd /c del /q /f ""%%appdata%%\discord\userDataCache.json""", 0, True
echo.
echo         ' --- Sistem genel proxy'sini Discord baslamadan once etkinlestir ---
echo         proxyKey = "HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings\"
echo         shell.RegWrite proxyKey ^& "ProxyServer", "127.0.0.1:%SINGBOX_PORT%", "REG_SZ"
echo         shell.RegWrite proxyKey ^& "ProxyEnable", 1, "REG_DWORD"
echo.
echo         ' --- Discord'u Update.exe üzerinden Proxy Parametresiyle Baþlatma ---
echo         command = "cmd /c start """" /b """ ^& discordPath ^& "\Update.exe"" --processStart Discord.exe"
echo         shell.Run command, 0, False
echo.
echo         WScript.Sleep 10000
echo         If fso.FileExists^(targetIni^) Then
echo             On Error Resume Next
echo             fso.DeleteFile targetIni, True
echo             On Error GoTo 0
echo         End If
echo.
echo         ' --- Test VBS'sinde dogrulanan algilama sorgusu ---
echo         tempFile = shell.ExpandEnvironmentStrings^("%%TEMP%%"^) ^& "\discord_updater_check.txt"
echo.
echo         Do
echo             On Error Resume Next
echo             If fso.FileExists^(tempFile^) Then fso.DeleteFile tempFile, True
echo             On Error GoTo 0
echo.
echo             psCommand = "$p = Get-Process -Name Discord -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -eq 'Discord Updater' }; " ^& _
echo                         "if ($p) { ($p.Id -join ',') | Set-Content -LiteralPath '" ^& tempFile ^& "' -Encoding ASCII } " ^& _
echo                         "else { 'NOT_FOUND' | Set-Content -LiteralPath '" ^& tempFile ^& "' -Encoding ASCII }"
echo.
echo             command = "powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -Command " ^& Chr^(34^) ^& psCommand ^& Chr^(34^)
echo             exitCode = shell.Run^(command, 0, True^)
echo.
echo             updaterResult = "ERROR"
echo             If exitCode = 0 And fso.FileExists^(tempFile^) Then
echo                 Set ts = fso.OpenTextFile^(tempFile, 1, False^)
echo                 If Not ts.AtEndOfStream Then updaterResult = Trim^(ts.ReadLine^)
echo                 ts.Close
echo             End If
echo.
echo             If updaterResult = "NOT_FOUND" Then Exit Do
echo             WScript.Sleep 1000
echo         Loop
echo.
echo         ' --- Updater kayboldu: sistem proxy'sini kapat ---
echo         shell.RegWrite proxyKey ^& "ProxyEnable", 0, "REG_DWORD"
echo.
echo         On Error Resume Next
echo         If fso.FileExists^(tempFile^) Then fso.DeleteFile tempFile, True
echo         On Error GoTo 0
echo     End If
echo End If
) > "%VBS_PATH%"

echo [+] VBS dosyasý baþarýyla oluþturuldu.

:: --- KISAYOL VE STARTUP ÝÞLEMLERÝ ---
echo.
echo [+] Masaüstü kýsayolu oluþturuluyor...
for /f "usebackq tokens=*" %%i in (`powershell -NoProfile -Command "[Environment]::GetFolderPath('Desktop')"`) do set "REAL_DESKTOP=%%i"
set "SC_PATH=!REAL_DESKTOP!\Discord (WARP).lnk"
set "WK_DIR=%~dp0"

powershell -ExecutionPolicy Bypass -Command "$ws = New-Object -ComObject WScript.Shell; $s = $ws.CreateShortcut('!SC_PATH!'); $s.TargetPath = '%VBS_PATH%'; $s.WorkingDirectory = '!WK_DIR!'; $s.IconLocation = '%LOCALAPPDATA%\Discord\app.ico'; $s.Save()"

if !errorlevel! equ 0 (
    echo [+] Masaüstü kýsayolu baþarýyla oluþturuldu.
) else (
    echo [-] HATA: Kýsayol oluþturulamadý!
)

echo.
set /p "ans_startup=[?] Sistem açýlýþýna (Startup) eklensin mi? (E/H): "
if /i "%ans_startup%"=="E" (
    set "DST_LNK=%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\Discord (WARP).lnk"
    
    powershell -ExecutionPolicy Bypass -Command "$ws = New-Object -ComObject WScript.Shell; $s =$ws.CreateShortcut('!DST_LNK!'); $s.TargetPath = '\%VBS_PATH\%';$s.WorkingDirectory = '%~dp0'; $s.IconLocation = '\%LOCALAPPDATA\%\Discord\app.ico';$s.Save()"
    
    if !errorlevel! equ 0 (
        echo [+] Baþlangýca eklendi.
    ) else (
        echo [-] HATA: Baþlangýca eklenemedi!
    )
)

echo.
echo ÝÞLEM TAMAMLANDI. Kýsayolu kullanarak Discord'u baþlatabilirsiniz.
pause
exit