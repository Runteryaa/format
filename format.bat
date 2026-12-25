@echo off
setlocal EnableExtensions
title Runterya - Format Sonrasi Kurulum ve Ayar Menusu

set "SCRIPT_PATH=%~f0"
set "DL_DIR=%USERPROFILE%\Desktop\Runterya_Apps"
set "PS_TMP=%TEMP%\runterya_ps.ps1"

net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [NOT] Yonetici yetkisi yok; indirme calisir, [2] ve [3] icin Terminali Yonetici ac.
    echo.
)

:MENU
cls
echo ======================================================
echo       RUNTERYA - FORMAT SONRASI MENUSU
echo ======================================================
echo.
echo   [1] Uygulamalari Indir (Son Release Secmeli)
echo   [2] Sistem ve Ag Ayarlari (Offload + Edge Klasoru Sil)
echo   [3] Debloat, Tema ve Servis Ayarlari (DoSvc + Appx + Reg)
echo   [0] Cikis
echo.
set "secim="
set /p secim="Secim yap: "

if "%secim%"=="1" goto UYGULAMA_INDIR
if "%secim%"=="2" goto SISTEM_AYARLARI
if "%secim%"=="3" goto SISTEM_TWEAKS
if "%secim%"=="0" goto END
goto MENU

:UYGULAMA_INDIR
echo.
if not exist "%DL_DIR%" mkdir "%DL_DIR%"

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$src = Get-Content -LiteralPath $env:SCRIPT_PATH -Encoding UTF8;" ^
  "$s = [Array]::IndexOf($src, '::#PS_DL_START');" ^
  "$e = [Array]::IndexOf($src, '::#PS_DL_END');" ^
  "if ($s -lt 0 -or $e -le $s) { Write-Host '[HATA] DL blogu bulunamadi'; exit 1 };" ^
  "$code = ($src[($s+1)..($e-1)] -join [Environment]::NewLine);" ^
  "[System.IO.File]::WriteAllText($env:PS_TMP, $code, [System.Text.UTF8Encoding]::new($false));"

if not exist "%PS_TMP%" (
    echo [HATA] Gecici PowerShell dosyasi olusturulamadi.
    pause
    goto MENU
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%PS_TMP%"
del /q "%PS_TMP%" >nul 2>&1

echo.
echo Tum secimler bitti. Klasor: %DL_DIR%
pause
goto MENU

:SISTEM_AYARLARI
echo.
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [HATA] Bu bolum icin Terminali Yonetici olarak calistir.
    pause
    goto MENU
)

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$src = Get-Content -LiteralPath $env:SCRIPT_PATH -Encoding UTF8;" ^
  "$s = [Array]::IndexOf($src, '::#PS_CFG_START');" ^
  "$e = [Array]::IndexOf($src, '::#PS_CFG_END');" ^
  "if ($s -lt 0 -or $e -le $s) { Write-Host '[HATA] CFG blogu bulunamadi'; exit 1 };" ^
  "$code = ($src[($s+1)..($e-1)] -join [Environment]::NewLine);" ^
  "[System.IO.File]::WriteAllText($env:PS_TMP, $code, [System.Text.UTF8Encoding]::new($false));"

if not exist "%PS_TMP%" (
    echo [HATA] Gecici PowerShell dosyasi olusturulamadi.
    pause
    goto MENU
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%PS_TMP%"
del /q "%PS_TMP%" >nul 2>&1

echo.
echo Sistem ve ag ayarlari tamamlandi.
pause
goto MENU

:SISTEM_TWEAKS
echo.
setlocal EnableDelayedExpansion

net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [Uyari] DoSvc servisini degistirmek icin Yonetici olarak calistir.
    echo.
)

set "NEED_CHANGE=0"

REM 1. HideSCAMeetNow kontrolu
set "MEET_NOW="
for /f "tokens=3" %%V in ('reg query "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" /v HideSCAMeetNow 2^>nul') do set "MEET_NOW=%%V"

if not "!MEET_NOW!"=="0x1" (
    echo  - HideSCAMeetNow = !MEET_NOW! --^> 0x1
    set "NEED_CHANGE=1"
)

REM 2. DoSvc Baslangic kontrolu (reg query)
set "DOSVC_START="
for /f "tokens=3" %%V in ('reg query "HKLM\SYSTEM\CurrentControlSet\Services\DoSvc" /v Start 2^>nul') do set "DOSVC_START=%%V"

if not "!DOSVC_START!"=="0x4" (
    echo  - DoSvc Start = !DOSVC_START! --^> 0x4
    set "NEED_CHANGE=1"
)

REM 3. DoSvc Calisma durumu kontrolu (sc query)
set "DOSVC_RUNNING=0"
sc query DoSvc | find "RUNNING" >nul 2>&1
if not errorlevel 1 (
    echo  - DoSvc STATE = RUNNING --^> STOPPED
    set "DOSVC_RUNNING=1"
    set "NEED_CHANGE=1"
)

REM 4. Kaldirilacak Appx paketleri
set "TMP_APPS=%TEMP%\runterya_apps.txt"
del /q "%TMP_APPS%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$p=@('*Copilot*','*WindowsCamera*','*Bing*','*OutlookForWindows*'); $p | ForEach-Object { Get-AppxPackage -Name $_ -EA SilentlyContinue } | Select-Object -ExpandProperty Name" > "%TMP_APPS%" 2>nul

if exist "%TMP_APPS%" (
    for /f "usebackq delims=" %%A in ("%TMP_APPS%") do (
        echo  - Uygulama kaldirilacak = %%A
        set "NEED_CHANGE=1"
    )
)

if "!NEED_CHANGE!"=="0" (
    echo Fark yok. Degisiklik yapilmadi.
    set /p "FORCE_ANS=Yine de zorla uygulayip Appx testini calistirmak ister misin? (Z/H) "
    if /i not "!FORCE_ANS!"=="Z" (
        del /q "%TMP_APPS%" >nul 2>&1
        endlocal
        pause
        goto MENU
    )
    goto :TWEAKS_APPLY
)

set /p "ANS=Onayliyor musun? (E/H/Z - zorla uygula) "
if /i "!ANS!"=="E" goto :TWEAKS_APPLY
if /i "!ANS!"=="Z" goto :TWEAKS_APPLY

echo Iptal edildi.
del /q "%TMP_APPS%" >nul 2>&1
endlocal
pause
goto MENU

:TWEAKS_APPLY
REM 5. Kayit defteri degisiklikleri
reg add "HKCU\Control Panel\Colors" /v Background /t REG_SZ /d "0 0 0" /f >nul
reg add "HKCU\Control Panel\Desktop" /v Wallpaper /t REG_SZ /d "" /f >nul
reg add "HKCU\Control Panel\Desktop" /v WallpaperStyle /t REG_SZ /d "0" /f >nul
reg add "HKCU\Control Panel\Desktop" /v TileWallpaper /t REG_SZ /d "0" /f >nul
reg add "HKCU\Control Panel\Desktop" /v AutoColorization /t REG_DWORD /d 0 /f >nul
reg add "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Accent" /v AccentPalette /t REG_BINARY /d d4b5ff00c096fa00a882dd008764b8005b3e83003c2759002b1c40008e8cd800 /f >nul
reg add "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Accent" /v StartColorMenu /t REG_DWORD /d 0xff833e5b /f >nul
reg add "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Accent" /v AccentColorMenu /t REG_DWORD /d 0xffb86487 /f >nul
reg add "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize" /v SystemUsesLightTheme /t REG_DWORD /d 0 /f >nul
reg add "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize" /v AppsUseLightTheme /t REG_DWORD /d 0 /f >nul
reg add "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Themes\Personalize" /v EnableTransparency /t REG_DWORD /d 0 /f >nul
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" /v HideSCAMeetNow /t REG_DWORD /d 1 /f >nul

REM 6. DoSvc durdur ve devre disi birak
if "!DOSVC_RUNNING!"=="1" net stop DoSvc >nul 2>&1
if not "!DOSVC_START!"=="0x4" (
    reg add "HKLM\SYSTEM\CurrentControlSet\Services\DoSvc" /v Start /t REG_DWORD /d 4 /f >nul 2>&1
    if errorlevel 1 echo [Hata] DoSvc degistirilemedi. Yonetici olarak calistir.
)

REM 7. Uygulamalari kaldir (zorla testte de PowerShell hattini calistir)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$p=@('*Copilot*','*WindowsCamera*','*Bing*','*OutlookForWindows*'); $p | ForEach-Object { Get-AppxPackage -Name $_ -EA SilentlyContinue } | Remove-AppxPackage -EA SilentlyContinue"
del /q "%TMP_APPS%" >nul 2>&1

taskkill /f /im explorer.exe >nul 2>&1
start explorer.exe

echo Tamamlandi.
endlocal
pause
goto MENU

:END
endlocal
exit /b 0

::#PS_DL_START
$ProgressPreference = 'SilentlyContinue'
$outDir = $env:DL_DIR
$headers = @{'User-Agent'='Runterya-Setup'; 'Accept'='application/vnd.github+json'}
if ($env:GITHUB_TOKEN) {
    $headers['Authorization'] = "Bearer $($env:GITHUB_TOKEN)"
}
$webHeaders = @{'User-Agent'='Mozilla/5.0 (Windows NT 10.0; Win64; x64)'; 'Referer'='https://github.com/'}

function Test-AlreadyDownloaded {
    param([string]$Path)
    if (Test-Path -LiteralPath $Path) {
        $item = Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
        if ($item -and $item.Length -gt 0) {
            return $true
        }
    }
    return $false
}

function Save-FileFromUrl {
    param(
        [Parameter(Mandatory)][string]$Url,
        [Parameter(Mandatory)][string]$Dest,
        [hashtable]$RequestHeaders = $webHeaders
    )

    $part = "$Dest.part"
    if (Test-Path -LiteralPath $part) {
        Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
    }

    try {
        Invoke-WebRequest -Uri $Url -OutFile $part -Headers $RequestHeaders -MaximumRedirection 5 -ErrorAction Stop
        if ((Test-Path -LiteralPath $part) -and ((Get-Item -LiteralPath $part).Length -gt 0)) {
            Move-Item -LiteralPath $part -Destination $Dest -Force
            return $true
        }
    } catch {
        if (Test-Path -LiteralPath $part) {
            Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
        }
    }

    $curlArgs = @('-L', '--fail', '--silent', '--show-error', '-A', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)')
    if ($RequestHeaders -and $RequestHeaders.ContainsKey('Authorization')) {
        $curlArgs += @('-H', "Authorization: $($RequestHeaders['Authorization'])")
    }
    $curlArgs += @('-o', $part, $Url)

    & curl.exe @curlArgs
    if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $part) -and ((Get-Item -LiteralPath $part).Length -gt 0)) {
        Move-Item -LiteralPath $part -Destination $Dest -Force
        return $true
    }

    if (Test-Path -LiteralPath $part) {
        Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
    }
    return $false
}

$repos = [ordered]@{
    'rustyfiles'       = 'gelenmedya/rustyfiles'
    'localsend'        = 'localsend/localsend'
    'zapfast'          = 'crmne/zapfast'
    'serein'           = 'ViceVerse-cz/Serein'
    'runmusic'         = 'Runteryaa/RunMusic'
    'goodbyedpi-tr'    = 'cagritaskn/GoodbyeDPI-Turkey'
    'windows-terminal' = 'microsoft/terminal'
}
$autoSelect = @{
    'rustyfiles'       = '(?i)^rustyfiles-win-Setup\.exe$'
    'localsend'        = '(?i)^LocalSend-.*-windows-x86-64\.exe$'
    'zapfast'          = '(?i)^zapfast-.*-x86_64-pc-windows-msvc\.msi$'
    'serein'           = '(?i)^serein-.*-Windows-X64-Setup\.exe$'
    'windows-terminal' = '(?i)^Microsoft\.WindowsTerminal_.*\.msixbundle$'
}
$excludePattern = '(?i)(linux|darwin|macos|osx|android|ios|arm64|aarch64|armv7|\.dmg|\.pkg|\.appimage|\.deb|\.rpm|\.apk|\.ipa|\.tar\.gz|\.tgz|\.sig|\.asc|\.sha256|\.sha512|checksum|blockmap|latest\.yml)'

foreach ($name in $repos.Keys) {
    $repo = $repos[$name]
    Write-Host '======================================================'
    Write-Host "[$name] -> $repo"
    $rel = $null
    $errMsg = $null

    if ($name -eq 'runmusic') {
        $allRel = New-Object System.Collections.Generic.List[object]
        for ($p = 1; $p -le 5; $p++) {
            try {
                $chunk = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases?per_page=100&page=$p" -Headers $headers -ErrorAction Stop
                if ($null -eq $chunk) { break }
                $items = @($chunk)
                if ($items.Count -eq 0) { break }
                foreach ($it in $items) {
                    if ($null -ne $it) { [void]$allRel.Add($it) }
                }
                if ($items.Count -lt 100) { break }
            } catch {
                $errMsg = $_.Exception.Message
                break
            }
        }

        $winRel = @(
            $allRel |
            Where-Object {
                $_.draft -ne $true -and
                (([string]$_.tag_name) -match '^win-')
            } |
            Sort-Object -Property @{
                Expression = {
                    $raw = if ($_.published_at) { $_.published_at } else { $_.created_at }
                    if ($raw) { [datetime]$raw } else { [datetime]::MinValue }
                }
                Descending = $true
            }
        )

        if ($winRel.Count -gt 0) {
            $rel = [PSCustomObject]@{
                tag_name = [string]$winRel[0].tag_name
                assets   = @($winRel[0].assets)
            }
        }
    } else {
        try {
            $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers $headers -ErrorAction Stop
        } catch {
            $errMsg = $_.Exception.Message
            try {
                $list = @(Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases?per_page=1" -Headers $headers -ErrorAction Stop)
                if ($list.Count -gt 0) {
                    $rel = $list[0]
                    $errMsg = $null
                }
            } catch {
                $errMsg = $_.Exception.Message
            }
        }
    }

    if (-not $rel) {
        if ($errMsg) {
            Write-Host "  Release bulunamadi ($errMsg). Atlaniyor."
        } else {
            Write-Host '  Release bulunamadi (veya erisim hatasi). Atlaniyor.'
        }
        continue
    }

    $tag = if ($rel.tag_name) { [string]$rel.tag_name } else { 'unknown' }
    $relAssets = @($rel.assets)
    $baseAssets = @($relAssets | Where-Object { $_ -and $_.name -and ($_.name -notmatch $excludePattern) })
    if ($name -eq 'windows-terminal') {
        $assets = @($baseAssets | Where-Object { $_.name -match '(?i)\.(msixbundle|appxbundle|exe|msi)$' })
        if ($assets.Count -eq 0) {
            $assets = @($baseAssets | Where-Object { $_.name -match '(?i)\.zip$' })
        }
    } else {
        $assets = @($baseAssets | Where-Object { $_.name -match '(?i)\.(exe|msi)$' })
        if ($assets.Count -eq 0) {
            $assets = @($baseAssets | Where-Object { $_.name -match '(?i)\.zip$' })
        }
    }
    if ($name -eq 'runmusic') {
        $assets = @($assets | Where-Object { $_.name -match '(?i)setup' })
    }

    Write-Host "  Son Release: $tag"
    if ($assets.Count -eq 0) {
        Write-Host '  Uygun kurulum dosyasi bulunamadi. Atlaniyor.'
        continue
    }

    $chosen = $null
    if ($autoSelect.ContainsKey($name)) {
        $chosen = @($assets | Where-Object { $_.name -match $autoSelect[$name] }) | Select-Object -First 1
        if ($chosen) {
            Write-Host "  Otomatik secildi: $($chosen.name)"
        } else {
            Write-Host '  Otomatik filtre eslesmedi, manuel secime geciliyor.'
        }
    }

    if (-not $chosen) {
        if ($assets.Count -eq 1) {
            $chosen = $assets[0]
            Write-Host "  Tek secenek otomatik secildi: $($chosen.name)"
        } else {
            for ($i = 0; $i -lt $assets.Count; $i++) {
                $mb = [math]::Round(($assets[$i].size / 1MB), 1)
                Write-Host ("  [{0}] {1} ({2} MB)" -f ($i + 1), $assets[$i].name, $mb)
            }
            Write-Host '  [0] Atla'
            $choice = Read-Host '  Secimin'
            if ($choice -match '^\d+$') {
                $idx = [int]$choice
                if ($idx -ge 1 -and $idx -le $assets.Count) {
                    $chosen = $assets[$idx - 1]
                } else {
                    Write-Host '  Atlandi.'
                    continue
                }
            } else {
                Write-Host '  Gecersiz giris, atlandi.'
                continue
            }
        }
    }

    $dest = Join-Path $outDir $chosen.name
    if (Test-AlreadyDownloaded -Path $dest) {
        Write-Host "  Zaten mevcut, atlaniyor: $($chosen.name)"
        continue
    }
    Write-Host "  Indiriliyor: $($chosen.name)"
    if (Save-FileFromUrl -Url $chosen.browser_download_url -Dest $dest -RequestHeaders $headers) {
        Write-Host "  Kaydedildi: $dest"
    } else {
        Write-Host "  Indirme hatasi: $($chosen.name)"
    }
}

# --- League of Legends (Riot Client / Resmi TR Fallback) ---
Write-Host '======================================================'
Write-Host '[league-of-legends] -> Riot Resmi Indirme'
$lolDest = Join-Path $outDir 'Install-League-of-Legends-TR.exe'
$lolHeaders = @{'User-Agent'='Mozilla/5.0 (Windows NT 10.0; Win64; x64)'; 'Referer'='https://www.leagueoflegends.com/'}

if (Test-AlreadyDownloaded -Path $lolDest) {
    Write-Host '  Zaten mevcut, atlaniyor: Install-League-of-Legends-TR.exe'
} else {
    $lolCandidates = @(
        'https://lol.secure.dyn.riotcdn.net/channels/public/x/installer/current/live.tr.exe',
        'https://riotgamespatcher-a.akamaihd.net/releases/live/installer/deploy/League%20of%20Legends%20TR.exe'
    )
    $lolDownloaded = $false
    foreach ($u in $lolCandidates) {
        Write-Host "  Deneniyor: $u"
        if (Save-FileFromUrl -Url $u -Dest $lolDest -RequestHeaders $lolHeaders) {
            Write-Host "  Kaydedildi: $lolDest"
            $lolDownloaded = $true
            break
        }
    }
    if (-not $lolDownloaded) {
        Write-Host '  [UYARI] Otomatik LoL indirilemedi. Resmi TR sayfasina yonlendiriliyor...'
        Start-Process 'https://www.leagueoflegends.com/tr-tr/download/'
    }
}

# --- NVIDIA GeForce 399.24 Notebook Win10 64-bit ---
Write-Host '======================================================'
Write-Host '[nvidia-399.24] -> GeForce Game Ready Driver (Win10 64-bit)'
$nvUrl = 'https://us.download.nvidia.com/Windows/399.24/399.24-notebook-win10-64bit-international-whql.exe'
$nvDest = Join-Path $outDir '399.24-notebook-win10-64bit-international-whql.exe'
if (Test-AlreadyDownloaded -Path $nvDest) {
    Write-Host '  Zaten mevcut, atlaniyor: 399.24-notebook-win10-64bit-international-whql.exe'
} else {
    Write-Host '  Indiriliyor: 399.24-notebook-win10-64bit-international-whql.exe'
    if (Save-FileFromUrl -Url $nvUrl -Dest $nvDest -RequestHeaders $lolHeaders) {
        Write-Host "  Kaydedildi: $nvDest"
    } else {
        Write-Host '  Indirme hatasi: NVIDIA 399.24'
    }
}

# --- Intel Legacy Wi-Fi / BT (Win10 64-bit - GitHub Release wireless) ---
Write-Host '======================================================'
Write-Host '[intel-wireless-win10-64] -> Runteryaa/format (wireless)'
$wirelessAssets = [ordered]@{
    'BT_21.10.1_64_Win10.exe'   = 'https://github.com/Runteryaa/format/releases/download/wireless/BT_21.10.1_64_Win10.exe'
    'WiFi_21.10.1_64_Win10.exe' = 'https://github.com/Runteryaa/format/releases/download/wireless/WiFi_21.10.1_64_Win10.exe'
}

foreach ($drv in $wirelessAssets.Keys) {
    $drvDest = Join-Path $outDir $drv
    if (Test-AlreadyDownloaded -Path $drvDest) {
        Write-Host "  Zaten mevcut, atlaniyor: $drv"
        continue
    }
    Write-Host "  Indiriliyor: $drv"
    if (Save-FileFromUrl -Url $wirelessAssets[$drv] -Dest $drvDest -RequestHeaders $headers) {
        Write-Host "  Kaydedildi: $drvDest"
    } else {
        Write-Host "  Indirme hatasi: $drv"
    }
}

# --- Keyboard / Setup (GitHub Release keyboard) ---
Write-Host '======================================================'
Write-Host '[keyboard-setup] -> Runteryaa/format (keyboard)'
$keyboardAssets = [ordered]@{
    'media-numpad.cmd' = 'https://github.com/Runteryaa/format/releases/download/keyboard/media-numpad.cmd'
    'TrQAa_Setup.exe'  = 'https://github.com/Runteryaa/format/releases/download/keyboard/TrQAa_Setup.exe'
}

foreach ($kFile in $keyboardAssets.Keys) {
    $kDest = Join-Path $outDir $kFile
    if (Test-AlreadyDownloaded -Path $kDest) {
        Write-Host "  Zaten mevcut, atlaniyor: $kFile"
        continue
    }
    Write-Host "  Indiriliyor: $kFile"
    if (Save-FileFromUrl -Url $keyboardAssets[$kFile] -Dest $kDest -RequestHeaders $headers) {
        Write-Host "  Kaydedildi: $kDest"
    } else {
        Write-Host "  Indirme hatasi: $kFile"
    }
}

# --- Other Setups  ---
Write-Host '======================================================'
Write-Host '[other-setups] -> Runteryaa/format (setups)'
$setupsAssets = [ordered]@{
    'defenderControl.exe' = 'https://github.com/Runteryaa/format/releases/download/setups/defenderControl.exe'
}

foreach ($stp in $setupsAssets.Keys) {
    $stpDest = Join-Path $outDir $stp
    if (Test-AlreadyDownloaded -Path $stpDest) {
        Write-Host "  Zaten mevcut, atlaniyor: $stp"
        continue
    }
    Write-Host "  Indiriliyor: $stp"
    if (Save-FileFromUrl -Url $setupsAssets[$stp] -Dest $stpDest -RequestHeaders $headers) {
        Write-Host "  Kaydedildi: $stpDest"
    } else {
        Write-Host "  Indirme hatasi: $stp"
    }
}

# --- Quetta Browser (Sadece Canli Web: HTML + Framer .mjs Tarama) ---
Write-Host '======================================================'
Write-Host '[quetta] -> https://www.quetta.net/products/windows'
$quettaUrl = $null

try {
    $resp = Invoke-WebRequest -Uri 'https://www.quetta.net/products/windows' -UseBasicParsing -Headers $lolHeaders -TimeoutSec 20
    $html = $resp.Content

    $direct = [regex]::Match($html, 'https://assets\.quetta\.net/windows/build/Quetta-[^`"''\s<>\\]+-x64\.exe')
    if ($direct.Success) {
        $quettaUrl = $direct.Value
    } else {
        $mjsMatches = [regex]::Matches($html, 'https://framerusercontent\.com/sites/[^"''\s<>\\]+\.mjs')
        $mjsUrls = @($mjsMatches | ForEach-Object { $_.Value } | Select-Object -Unique)

        $scriptMatches = [regex]::Matches($html, 'https://framerusercontent\.com/sites/[^"''\s<>\\]+\.(?:js|mjs|json)')
        $extraUrls = @($scriptMatches | ForEach-Object { $_.Value } | Select-Object -Unique)
        $allModules = @($mjsUrls + $extraUrls | Select-Object -Unique | Select-Object -First 40)

        foreach ($mUrl in $allModules) {
            try {
                $mResp = Invoke-WebRequest -Uri $mUrl -UseBasicParsing -Headers $lolHeaders -TimeoutSec 15
                $mBody = $mResp.Content
                if ($mBody -match 'windows/build/Quetta-') {
                    $hit = [regex]::Match($mBody, 'https://assets\.quetta\.net/windows/build/Quetta-[^`"''\s<>\\]+-x64\.exe')
                    if ($hit.Success) {
                        $quettaUrl = $hit.Value
                        Write-Host "  Modulden bulundu: $(Split-Path -Path $mUrl -Leaf)"
                        break
                    }
                }
            } catch {}
        }
    }
} catch {
    Write-Host "  Sayfa tarama hatasi: $($_.Exception.Message)"
}

if ($quettaUrl) {
    $quettaFile = Split-Path -Path $quettaUrl -Leaf
    $quettaDest = Join-Path $outDir $quettaFile
    if (Test-AlreadyDownloaded -Path $quettaDest) {
        Write-Host "  Zaten mevcut, atlaniyor: $quettaFile"
    } else {
        Write-Host "  Indiriliyor: $quettaFile"
        if (Save-FileFromUrl -Url $quettaUrl -Dest $quettaDest -RequestHeaders $lolHeaders) {
            Write-Host "  Kaydedildi: $quettaDest"
        } else {
            Write-Host "  Indirme hatasi: $quettaFile"
        }
    }
} else {
    Write-Host '  [UYARI] Canli webden Quetta x64.exe linki bulunamadi (yedek link kullanilmadi).'
}
::#PS_DL_END

::#PS_CFG_START
$ErrorActionPreference = 'Continue'
Write-Host '======================================================'
Write-Host '[ag-ayari] Ethernet Offload Ozellikleri Kapatiliyor'

$adapters = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.InterfaceDescription -notmatch 'Wi-Fi|Wireless|Bluetooth' })
if ($adapters.Count -eq 0) {
    $adapters = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -notmatch 'Wi-Fi|Wireless|Bluetooth' })
}

if ($adapters.Count -eq 0) {
    Write-Host '  [UYARI] Fiziksel Ethernet bagdastiricisi bulunamadi.'
} else {
    $targetKeywords = @(
        '*LSO*',
        '*LargeSend*',
        '*IPChecksumOffload*',
        '*TCPChecksumOffload*',
        '*UDPChecksumOffload*'
    )

    foreach ($nic in $adapters) {
        Write-Host "  Bagdastirici: $($nic.Name) ($($nic.InterfaceDescription))"
        $props = @(Get-NetAdapterAdvancedProperty -Name $nic.Name -ErrorAction SilentlyContinue)
        if ($props.Count -eq 0) {
            Write-Host '    Gelismis ozellik okunamadi (surucu desteklemiyor olabilir).'
            continue
        }

        $seenKeywords = @{}

        foreach ($p in $props) {
            $kw = [string]$p.RegistryKeyword
            if ([string]::IsNullOrWhiteSpace($kw)) { continue }
            if ($seenKeywords.ContainsKey($kw)) { continue }

            $matchesTarget = $false
            foreach ($pattern in $targetKeywords) {
                if ($kw -like $pattern) {
                    $matchesTarget = $true
                    break
                }
            }
            if (-not $matchesTarget) { continue }

            if ($kw -notmatch '(?i)(LSO|LargeSend|IPv4ChecksumOffload|TCPChecksumOffloadIPv4|UDPChecksumOffloadIPv4)') {
                continue
            }

            $seenKeywords[$kw] = $true

            $validVals = @($p.ValidRegistryValues)
            $disableVal = $null
            if ($validVals -contains '0') { $disableVal = 0 }
            elseif ($p.ValidDisplayValues -contains 'Disabled') { $disableVal = 0 }

            if ($null -eq $disableVal) {
                Write-Host "    Atlandi (0/Disabled yok): $($p.DisplayName) [$kw] (Mevcut: $($p.DisplayValue))"
                continue
            }

            if ([string]$p.RegistryValue -eq '0') {
                Write-Host "    Zaten kapali: $($p.DisplayName) [$kw]"
                continue
            }

            try {
                Set-NetAdapterAdvancedProperty -Name $nic.Name -RegistryKeyword $kw -RegistryValue $disableVal -NoRestart -ErrorAction Stop
                Write-Host "    Kapatildi: $($p.DisplayName) [$kw]"
            } catch {
                Write-Host "    Hata ($kw): $($_.Exception.Message)"
            }
        }
    }
}

Write-Host '======================================================'
Write-Host '[edge-temizligi] C:\Program Files (x86)\Microsoft\Edge siliniyor'
$edgeDir = 'C:\Program Files (x86)\Microsoft\Edge'

foreach ($procName in @('msedge', 'MicrosoftEdgeUpdate')) {
    Get-Process -Name $procName -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}

if (-not (Test-Path -LiteralPath $edgeDir)) {
    Write-Host '  Edge klasoru zaten yok.'
} else {
    try {
        Remove-Item -LiteralPath $edgeDir -Recurse -Force -ErrorAction Stop
        Write-Host '  Silindi: Edge klasoru.'
    } catch {
        Write-Host "  Ilk deneme basarisiz ($($_.Exception.Message)), sahiplik/izin fallback deneniyor..."
        & takeown.exe /F $edgeDir /R /D Y >$null 2>&1
        & icacls.exe $edgeDir /grant "*S-1-5-32-544:(OI)(CI)F" /T /C /Q >$null 2>&1
        try {
            Remove-Item -LiteralPath $edgeDir -Recurse -Force -ErrorAction Stop
            Write-Host '  Fallback ile silindi: Edge klasoru.'
        } catch {
            Write-Host "  [HATA] Silinemedi (TrustedInstaller/aktif servis kilidi): $($_.Exception.Message)"
        }
    }
}
::#PS_CFG_END