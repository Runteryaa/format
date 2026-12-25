@echo off
setlocal EnableExtensions
title Runterya - Format Sonrasi Kurulum ve Ayar Menusu

set "SCRIPT_PATH=%~f0"
set "DL_DIR=%USERPROFILE%\Desktop\Runterya_Apps"
set "PS_TMP=%TEMP%\runterya_ps.ps1"

net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [NOT] Yonetici yetkisi yok; indirme calisir, [2] ayarlar icin Terminali Yonetici ac.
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
echo   [0] Cikis
echo.
set "secim="
set /p secim="Secim yap: "

if "%secim%"=="1" goto UYGULAMA_INDIR
if "%secim%"=="2" goto SISTEM_AYARLARI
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
    try {
        Invoke-WebRequest -Uri $chosen.browser_download_url -OutFile $dest -Headers $headers -ErrorAction Stop
        Write-Host "  Kaydedildi: $dest"
    } catch {
        Write-Host "  Indirme hatasi: $($_.Exception.Message)"
    }
}

# --- League of Legends (Riot Client / Resmi TR Fallback) ---
Write-Host '======================================================'
Write-Host '[league-of-legends] -> Riot Resmi Indirme'
$lolDest = Join-Path $outDir 'Install-League-of-Legends-TR.exe'
$webHeaders = @{'User-Agent'='Mozilla/5.0 (Windows NT 10.0; Win64; x64)'; 'Referer'='https://www.leagueoflegends.com/'}

if (Test-AlreadyDownloaded -Path $lolDest) {
    Write-Host '  Zaten mevcut, atlaniyor: Install-League-of-Legends-TR.exe'
} else {
    $lolCandidates = @(
        'https://lol.secure.dyn.riotcdn.net/channels/public/x/installer/current/live.tr.exe',
        'https://riotgamespatcher-a.akamaihd.net/releases/live/installer/deploy/League%20of%20Legends%20TR.exe'
    )
    $lolDownloaded = $false
    foreach ($u in $lolCandidates) {
        try {
            Write-Host "  Deneniyor: $u"
            Invoke-WebRequest -Uri $u -OutFile $lolDest -Headers $webHeaders -MaximumRedirection 5 -ErrorAction Stop
            if (Test-AlreadyDownloaded -Path $lolDest) {
                Write-Host "  Kaydedildi: $lolDest"
                $lolDownloaded = $true
                break
            }
        } catch {
            if (Test-Path -LiteralPath $lolDest) { Remove-Item -LiteralPath $lolDest -Force -ErrorAction SilentlyContinue }
            Write-Host "  Basarisiz: $($_.Exception.Message)"
        }
    }
    if (-not $lolDownloaded) {
        Write-Host '  [UYARI] Otomatik LoL indirilemedi. Resmi TR sayfasina yonlendiriliyor...'
        Start-Process 'https://www.leagueoflegends.com/tr-tr/download/'
    }
}

# --- Quetta Browser (Sadece Canli Web: HTML + Framer .mjs Tarama) ---
Write-Host '======================================================'
Write-Host '[quetta] -> https://www.quetta.net/products/windows'
$quettaUrl = $null

try {
    $resp = Invoke-WebRequest -Uri 'https://www.quetta.net/products/windows' -UseBasicParsing -Headers $webHeaders -TimeoutSec 20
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
                $mResp = Invoke-WebRequest -Uri $mUrl -UseBasicParsing -Headers $webHeaders -TimeoutSec 15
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
        try {
            Invoke-WebRequest -Uri $quettaUrl -OutFile $quettaDest -Headers $webHeaders -ErrorAction Stop
            Write-Host "  Kaydedildi: $quettaDest"
        } catch {
            Write-Host "  Indirme hatasi: $($_.Exception.Message)"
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