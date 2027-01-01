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
