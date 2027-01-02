# z2flowPC One-Liner Installer
# Usage: irm https://raw.githubusercontent.com/RiderFyCfy/z2flowPC/main/install.ps1 | iex

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$InstallDir = if ($env:Z2FLOWPC_DIR) { $env:Z2FLOWPC_DIR } else { "C:\z2flowPC" }
$RepoRaw    = "https://raw.githubusercontent.com/RiderFyCfy/z2flowPC/main"

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   z2flowPC — Установщик zapret2 Manager для Windows" -ForegroundColor White
Write-Host "   Репозиторий: https://github.com/RiderFyCfy/z2flowPC" -ForegroundColor DarkGray
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

# Ensure running as Administrator for clean install & service setup
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)
if (-not $isAdmin) {
    Write-Host "[*] Запрашиваю права администратора..." -ForegroundColor Yellow
    $cmd = "irm '$RepoRaw/install.ps1' | iex"
    if ($env:Z2FLOWPC_DIR) {
        $safeDir = $env:Z2FLOWPC_DIR.Replace("'", "''")
        $cmd = "`$env:Z2FLOWPC_DIR='$safeDir'; " + $cmd
    }
    Start-Process -FilePath "powershell.exe" -ArgumentList "-NoProfile -ExecutionPolicy Bypass -Command `"$cmd`"" -Verb RunAs
    exit 0
}

# Clean up any competing zapret / Flowseal / GoodbyeDPI processes, services, startup items & scheduled tasks
Write-Host "[*] Проверяю и отключаю другие сборки zapret / GoodbyeDPI из автозапуска..." -ForegroundColor Cyan
$ownNorm = $InstallDir.TrimEnd('\')
$isOwn = {
    param([string]$s)
    if (-not $s) { return $false }
    return ($s.IndexOf($ownNorm, [StringComparison]::OrdinalIgnoreCase) -ge 0 -or $s -match 'z2flowPC')
}

$cleaned = New-Object System.Collections.Generic.List[string]
$knownSvcs = @("zapret", "zapret2", "zapret-discord-youtube", "discordfix_zapret", "winws1", "winws2", "GoodbyeDPI", "gdpi", "byedpi", "ciadpi")
try {
    foreach ($svcKey in (Get-ChildItem "HKLM:\SYSTEM\CurrentControlSet\Services" -ErrorAction SilentlyContinue)) {
        $sn = $svcKey.PSChildName
        if ($sn -in @("WinDivert", "WinDivert14")) { continue }
        $ip = ""
        try { $ip = [string](Get-ItemProperty -Path $svcKey.PSPath -Name "ImagePath" -ErrorAction SilentlyContinue).ImagePath } catch {}
        if ($ip -and (& $isOwn $ip)) { continue }
        if (($knownSvcs -contains $sn) -or ($ip -and $ip -match '(winws2?\.exe|goodbyedpi\.exe|ciadpi\.exe|zapret-discord-youtube)')) {
            try { & sc.exe stop $sn *> $null } catch {}
            Start-Sleep -Milliseconds 300
            try { & sc.exe delete $sn *> $null } catch {}
            $cleaned.Add("Служба: $sn")
        }
    }
} catch {}

foreach ($pn in @("winws2", "winws", "goodbyedpi", "ciadpi")) {
    foreach ($pr in @(Get-Process -Name $pn -ErrorAction SilentlyContinue)) {
        try {
            $pp = ""
            try { $pp = $pr.Path } catch {}
            if ($pp -and (& $isOwn $pp)) { continue }
            Stop-Process -Id $pr.Id -Force -ErrorAction SilentlyContinue
            $cleaned.Add("Процесс: $pn.exe (PID $($pr.Id))")
        } catch {}
    }
}
try {
    foreach ($cp in @(Get-CimInstance Win32_Process -Filter "Name='cmd.exe'" -ErrorAction SilentlyContinue)) {
        $cl = [string]$cp.CommandLine
        if ($cl -and $cp.ProcessId -ne $PID -and -not (& $isOwn $cl) -and $cl -match '(zapret-discord-youtube|general\s*\([^)]*\)\.bat|winws2?\.exe|goodbyedpi)') {
            Stop-Process -Id $cp.ProcessId -Force -ErrorAction SilentlyContinue
            $cleaned.Add("Окно cmd: PID $($cp.ProcessId)")
        }
    }
} catch {}

foreach ($drv in @("WinDivert", "WinDivert14")) {
    $dp = "HKLM:\SYSTEM\CurrentControlSet\Services\$drv"
    if (Test-Path $dp) {
        $dip = ""
        try { $dip = [string](Get-ItemProperty -Path $dp -Name "ImagePath" -ErrorAction SilentlyContinue).ImagePath } catch {}
        if (-not (& $isOwn $dip)) {
            try { & sc.exe stop $drv *> $null } catch {}
            Start-Sleep -Milliseconds 250
            try { & sc.exe delete $drv *> $null } catch {}
            $cleaned.Add("Драйвер: $drv")
        }
    }
}

foreach ($rk in @(
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run",
    "HKLM:\Software\Microsoft\Windows\CurrentVersion\Run",
    "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run"
)) {
    if (-not (Test-Path $rk)) { continue }
    try {
        $item = Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue
        foreach ($prop in $item.PSObject.Properties) {
            if ($prop.Name -like "PS*") { continue }
            $val = [string]$prop.Value
            if ($val -and -not (& $isOwn $val) -and $val -match '(winws2?\.exe|goodbyedpi\.exe|ciadpi\.exe|zapret-discord-youtube|general\s*\([^)]*\)\.bat)') {
                Remove-ItemProperty -Path $rk -Name $prop.Name -ErrorAction SilentlyContinue
                $cleaned.Add("Автозапуск реестра: $($prop.Name)")
            }
        }
    } catch {}
}

$wshClean = $null
try { $wshClean = New-Object -ComObject WScript.Shell } catch {}
foreach ($sd in @([Environment]::GetFolderPath("Startup"), [Environment]::GetFolderPath("CommonStartup"))) {
    if (-not $sd -or -not (Test-Path -LiteralPath $sd)) { continue }
    foreach ($sf in @(Get-ChildItem -LiteralPath $sd -File -ErrorAction SilentlyContinue)) {
        if ($sf.Extension -notin @(".lnk", ".bat", ".cmd", ".vbs")) { continue }
        $blob = $sf.Name
        if ($sf.Extension -eq ".lnk" -and $wshClean) {
            try {
                $scTmp = $wshClean.CreateShortcut($sf.FullName)
                $blob += " $($scTmp.TargetPath) $($scTmp.Arguments) $($scTmp.WorkingDirectory)"
            } catch {}
        } else {
            try { $blob += " " + [System.IO.File]::ReadAllText($sf.FullName) } catch {}
        }
        if (-not (& $isOwn $blob) -and $blob -match '(winws2?\.exe|goodbyedpi|ciadpi|zapret-discord-youtube|general\s*\([^)]*\)\.bat|\bzapret\b)') {
            Remove-Item -LiteralPath $sf.FullName -Force -ErrorAction SilentlyContinue
            $cleaned.Add("Автозагрузка Startup: $($sf.Name)")
        }
    }
}

try {
    foreach ($tk in @(Get-ScheduledTask -ErrorAction SilentlyContinue)) {
        $actTxt = ($tk.Actions | ForEach-Object { "$($_.Execute) $($_.Arguments) $($_.WorkingDirectory)" }) -join " "
        $hay = "$($tk.TaskName) $actTxt"
        if (-not (& $isOwn $hay) -and $hay -match '(winws2?\.exe|goodbyedpi|ciadpi|zapret-discord-youtube|\bzapret2?\b)') {
            Stop-ScheduledTask -TaskName $tk.TaskName -TaskPath $tk.TaskPath -ErrorAction SilentlyContinue
            Unregister-ScheduledTask -TaskName $tk.TaskName -TaskPath $tk.TaskPath -Confirm:$false -ErrorAction SilentlyContinue
            $cleaned.Add("Планировщик задач: $($tk.TaskName)")
        }
    }
} catch {}

if ($cleaned.Count -gt 0) {
    Write-Host "[OK] Отключены и удалены из автозапуска сторонние сборки:" -ForegroundColor Yellow
    foreach ($c in $cleaned) { Write-Host "     - $c" -ForegroundColor DarkYellow }
} else {
    Write-Host "[OK] Сторонних сборок zapret / GoodbyeDPI не найдено." -ForegroundColor Green
}

New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $InstallDir "lua") -Force | Out-Null

$files = @(
    @{ Remote = "$RepoRaw/z2flowPC.ps1";          Local = (Join-Path $InstallDir "z2flowPC.ps1") },
    @{ Remote = "$RepoRaw/z2flowPC.bat";          Local = (Join-Path $InstallDir "z2flowPC.bat") },
    @{ Remote = "$RepoRaw/version.txt";           Local = (Join-Path $InstallDir "version.txt") },
    @{ Remote = "$RepoRaw/lua/wssize-noscale.lua"; Local = (Join-Path $InstallDir "lua\wssize-noscale.lua") }
)

foreach ($f in $files) {
    Write-Host ("[*] Скачиваю " + (Split-Path $f.Local -Leaf) + "...") -ForegroundColor Cyan
    $tmp = $f.Local + ".tmp"
    Invoke-WebRequest -Uri ($f.Remote + "?t=" + [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) -OutFile $tmp -UseBasicParsing -TimeoutSec 20
    if ($f.Local.EndsWith(".ps1")) {
        $rb = [System.IO.File]::ReadAllBytes($tmp)
        if ($rb.Length -lt 3 -or $rb[0] -ne 0xEF -or $rb[1] -ne 0xBB -or $rb[2] -ne 0xBF) {
            [System.IO.File]::WriteAllText($tmp, [System.Text.Encoding]::UTF8.GetString($rb), (New-Object System.Text.UTF8Encoding($true)))
        }
    }
    Move-Item -Path $tmp -Destination $f.Local -Force
    Unblock-File -LiteralPath $f.Local -ErrorAction SilentlyContinue
}

# Create Desktop shortcut
try {
    $desktop = [Environment]::GetFolderPath("Desktop")
    $lnkPath = Join-Path $desktop "z2flowPC.lnk"
    $ws = New-Object -ComObject WScript.Shell
    $sc = $ws.CreateShortcut($lnkPath)
    $sc.TargetPath = Join-Path $InstallDir "z2flowPC.bat"
    $sc.WorkingDirectory = $InstallDir
    $sc.Description = "z2flowPC — zapret2 Manager (Flowseal + bol-van/zapret2)"
    $sc.Save()
    Write-Host "[OK] Ярлык создан на рабочем столе: $lnkPath" -ForegroundColor Green
} catch {
    Write-Host "[!] Не удалось создать ярлык (не критично): $($_.Exception.Message)" -ForegroundColor Yellow
}

Write-Host "[OK] z2flowPC установлен в $InstallDir" -ForegroundColor Green
Write-Host "[*] Запускаю z2flowPC..." -ForegroundColor Cyan
$mainPs1 = Join-Path $InstallDir "z2flowPC.ps1"
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $mainPs1
