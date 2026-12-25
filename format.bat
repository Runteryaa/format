@echo off
setlocal EnableExtensions
title Runterya - Format Sonrasi Kurulum ve Ayar Menusu

set "SCRIPT_PATH=%~f0"
set "DL_DIR=%USERPROFILE%\Desktop\Runterya_Apps"
set "PS_TMP=%TEMP%\runterya_dl.ps1"

net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [NOT] Yonetici yetkisi yok; indirme calisir, reg/servis icin Terminali Yonetici ac.
    echo.
)

:MENU
cls
echo ======================================================
echo       RUNTERYA - FORMAT SONRASI MENUSU
echo ======================================================
echo.
echo   [1] Uygulamalari Indir (Son Release Secmeli)
echo   [0] Cikis
echo.
set "secim="
set /p secim="Secim yap: "

if "%secim%"=="1" goto UYGULAMA_INDIR
if "%secim%"=="0" goto END
goto MENU

:UYGULAMA_INDIR
echo.
if not exist "%DL_DIR%" mkdir "%DL_DIR%"

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$src = Get-Content -LiteralPath $env:SCRIPT_PATH -Encoding UTF8;" ^
  "$idx = [Array]::IndexOf($src, '::#PS_START');" ^
  "if ($idx -lt 0) { Write-Host '[HATA] PS blogu bulunamadi'; exit 1 };" ^
  "$code = ($src[($idx+1)..($src.Count-1)] -join [Environment]::NewLine);" ^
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

:END
endlocal
exit /b 0

::#PS_START
$ProgressPreference = 'SilentlyContinue'
$outDir = $env:DL_DIR
$headers = @{'User-Agent'='Runterya-Setup'; 'Accept'='application/vnd.github+json'}
if ($env:GITHUB_TOKEN) {
    $headers['Authorization'] = "Bearer $($env:GITHUB_TOKEN)"
}

$repos = [ordered]@{
    'rustyfiles' = 'gelenmedya/rustyfiles'
    'localsend'  = 'localsend/localsend'
    'zapfast'    = 'crmne/zapfast'
    'serein'     = 'ViceVerse-cz/Serein'
    'runmusic'   = 'Runteryaa/RunMusic'
}
$autoSelect = @{
    'rustyfiles' = '(?i)^rustyfiles-win-Setup\.exe$'
    'localsend'  = '(?i)^LocalSend-.*-windows-x86-64\.exe$'
    'zapfast'    = '(?i)^zapfast-.*-x86_64-pc-windows-msvc\.msi$'
    'serein'     = '(?i)^serein-.*-Windows-X64-Setup\.exe$'
}
$excludePattern = '(?i)(linux|darwin|macos|osx|android|ios|arm64|aarch64|armv7|\.dmg|\.pkg|\.appimage|\.deb|\.rpm|\.apk|\.ipa|\.tar\.gz|\.tgz|\.sig|\.asc|\.sha256|\.sha512|checksum|blockmap|latest\.yml|appx|msixbundle)'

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
    $assets = @($baseAssets | Where-Object { $_.name -match '(?i)\.(exe|msi)$' })
    if ($assets.Count -eq 0) {
        $assets = @($baseAssets | Where-Object { $_.name -match '(?i)\.zip$' })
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

    $dest = Join-Path $outDir $chosen.name
    Write-Host "  Indiriliyor: $($chosen.name)"
    try {
        Invoke-WebRequest -Uri $chosen.browser_download_url -OutFile $dest -Headers $headers -ErrorAction Stop
        Write-Host "  Kaydedildi: $dest"
    } catch {
        Write-Host "  Indirme hatasi: $($_.Exception.Message)"
    }
}

# --- Quetta Browser (Sadece Canli Web: HTML + Framer .mjs Tarama) ---
Write-Host '======================================================'
Write-Host '[quetta] -> https://www.quetta.net/products/windows'
$quettaUrl = $null
$webHeaders = @{'User-Agent'='Mozilla/5.0 (Windows NT 10.0; Win64; x64)'}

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
    Write-Host "  Indiriliyor: $quettaFile"
    try {
        Invoke-WebRequest -Uri $quettaUrl -OutFile $quettaDest -Headers $webHeaders -ErrorAction Stop
        Write-Host "  Kaydedildi: $quettaDest"
    } catch {
        Write-Host "  Indirme hatasi: $($_.Exception.Message)"
    }
} else {
    Write-Host '  [UYARI] Canli webden Quetta x64.exe linki bulunamadi (yedek link kullanilmadi).'
}