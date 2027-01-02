#Requires -Version 5.1
<#
.SYNOPSIS
    z2flowPC v1.3.2 — Flowseal + bol-van/zapret2 Windows Manager & Hybrid Builder
    Repository: https://github.com/RiderFyCfy/z2flowPC
.DESCRIPTION
    Полнофункциональный консольный менеджер zapret2 (winws2.exe) для Windows 10/11
    с автообновлением ядра zapret2 (bol-van/zapret2 + zapret-win-bundle),
    синхронизацией стратегий/листов/фейков Flowseal, сборкой гибридной стратегии,
    умными списками доменов/IP с авторазрешением конфликтов, тестами игр/Google/пробивом
    и полной диагностикой системы. Без внешних зависимостей (PowerShell 5.1+).
#>

param(
    [switch]$Auto,
    [switch]$FixYoutube,
    [switch]$FixDiscord,
    [switch]$FixSteam,
    [switch]$FixBoth,
    [switch]$FixAll,
    [switch]$ProbeFlags,
    [string]$Apply,
    [switch]$Hybrid,
    [string]$HybridMode = "quick",
    [switch]$Games,
    [switch]$Google,
    [string]$Probe,
    [string]$AddBypass,
    [string]$AddExclude,
    [switch]$UpdateZapret2,
    [switch]$UpdateFlowseal,
    [switch]$UpdateExclude,
    [switch]$UpdateSelf,
    [switch]$CleanOthers,
    [switch]$Doctor,
    [switch]$Status,
    [switch]$List,
    [switch]$Stop,
    [switch]$Restart,
    [switch]$Remove,
    [switch]$NoUpdateCheck,
    [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Continue"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

try {
    [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
    [Console]::InputEncoding  = New-Object System.Text.UTF8Encoding($false)
} catch {}

Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction SilentlyContinue

# ==============================================================================
# CONSTANTS & PATHS
# ==============================================================================
$script:Z2FLOWPC_VERSION  = "1.3.2"
$script:SELF_REPO_RAW     = "https://raw.githubusercontent.com/RiderFyCfy/z2flowPC/main"
$script:SELF_REPO_URL     = "https://github.com/RiderFyCfy/z2flowPC"
$script:USER_EXCLUDE_URL  = "https://raw.githubusercontent.com/RiderFyCfy/z2flow/refs/heads/main/zapret-hosts-user-exclude.txt"

$script:ZAPRET2_LATEST_URL     = "https://github.com/bol-van/zapret2/releases/latest"
$script:WIN_BUNDLE_RAW         = "https://raw.githubusercontent.com/bol-van/zapret-win-bundle/master/zapret-winws"
$script:FLOWSEAL_ZIP_URL       = "https://codeload.github.com/Flowseal/zapret-discord-youtube/zip/refs/heads/main"
$script:FLOWSEAL_VERSION_URL   = "https://raw.githubusercontent.com/Flowseal/zapret-discord-youtube/main/.service/version.txt"
$script:FLOWSEAL_IPSET_URL     = "https://raw.githubusercontent.com/Flowseal/zapret-discord-youtube/refs/heads/main/.service/ipset-service.txt"
$script:FLOWSEAL_HOSTS_URL     = "https://raw.githubusercontent.com/Flowseal/zapret-discord-youtube/refs/heads/main/.service/hosts"

$script:SERVICE_NAME      = "zapret"
$script:HYBRID_STRAT_NAME = "custom (HYBRID BEST).bat"
$script:UTF8_NOBOM        = New-Object System.Text.UTF8Encoding($false)

$script:RootDir     = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$script:BinDir      = Join-Path $script:RootDir "bin"
$script:LuaDir      = Join-Path $script:RootDir "lua"
$script:ListsDir    = Join-Path $script:RootDir "lists"
$script:StratDir    = Join-Path $script:RootDir "strategies"
$script:StateDir    = Join-Path $script:RootDir "state"
$script:BackupDir   = Join-Path $script:RootDir "backups"
$script:LogsDir     = Join-Path $script:RootDir "logs"
$script:TmpDir      = Join-Path $script:RootDir "tmp"

$script:Winws2Exe         = Join-Path $script:BinDir   "winws2.exe"
$script:SettingsFile      = Join-Path $script:StateDir "settings.json"
$script:ActiveArgsFile    = Join-Path $script:StateDir "active_args.txt"
$script:DebugLogFile      = Join-Path $script:LogsDir  "winws2.log"

$script:UserHostsFile     = Join-Path $script:ListsDir "list-general-user.txt"
$script:UserHostsExclFile = Join-Path $script:ListsDir "list-exclude-user.txt"
$script:UserIpFile        = Join-Path $script:ListsDir "ipset-general-user.txt"
$script:UserIpExclFile    = Join-Path $script:ListsDir "ipset-exclude-user.txt"
$script:IpsetAllFile      = Join-Path $script:ListsDir "ipset-all.txt"
$script:IpsetLoadedFile   = Join-Path $script:ListsDir "ipset-all.loaded.txt"

$script:YtQuicDropDomains = "youtube.com,googlevideo.com,ytimg.com,ggpht.com,youtu.be,youtubei.googleapis.com,youtube-nocookie.com,youtubekids.com,youtube.googleapis.com,wide-youtube.l.google.com,youtube-ui.l.google.com,yt-video-upload.l.google.com,jnn-pa.googleapis.com"

$script:Settings = [ordered]@{
    ActiveStrategy       = ""
    RunMode              = "service"     # service | window
    GameFilterMode       = "all"         # disabled | tcp | udp | all
    GameTcpRange         = "1024-65535"
    GameUdpRange         = "1024-65535"
    GameUdpStrategy      = "flowseal"    # flowseal | quic_ttl3 | stun_d2
    IpsetMode            = "any"         # any | loaded | none
    YoutubeWsMode        = "multisplit"  # multisplit | multidisorder | hostfakesplit | ws-hfs | ws-disorder | ws-disorder2 | ws-fake | disabled
    StripIpIdZero        = $false        # $false = оригинальные флаги Flowseal; $true = убирать :ip_id=zero (автоопределяется через -ProbeFlags / -Auto)
    TtlMode              = "off"         # off | ttl5 | autottl | custom
    TtlCustom            = 5
    AutoCheckUpdates     = $true
    DebugLog             = $false
    CachedZapret2Latest  = ""
    CachedFlowsealLatest = ""
    CachedSelfLatest     = ""
    LastUpdateCheckUtc   = ""
}

# ==============================================================================
# CORE HELPERS: IO, CONSOLE, ADMIN, HTTP
# ==============================================================================
function Write-Utf8NoBom {
    param([string]$Path, [string]$Content)
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    [System.IO.File]::WriteAllText($Path, $Content, $script:UTF8_NOBOM)
}

function Read-TextSafe {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return "" }
    try { return [System.IO.File]::ReadAllText($Path, $script:UTF8_NOBOM) } catch { return "" }
}

function Clear-ScreenSafe {
    try { Clear-Host } catch {}
}

function Wait-Enter {
    param([string]$Prompt = "Нажмите Enter для продолжения...")
    Write-Host ""
    Write-Host $Prompt -ForegroundColor DarkGray -NoNewline
    try { [void](Read-Host) } catch {}
}

function Read-Trimmed {
    param([string]$Prompt)
    if ($Prompt) { Write-Host $Prompt -NoNewline }
    try {
        $v = Read-Host
        if ($null -eq $v) { $script:InputEof = $true; return "" }
        return $v.Trim()
    } catch { $script:InputEof = $true; return "" }
}

$script:InputEof = $false

function Test-IsYes {
    param([string]$Val)
    return ($Val -match '^(y|yes|д|да)$')
}

function Test-IsNo {
    param([string]$Val)
    return ($Val -match '^(n|no|н|нет)$')
}

function Test-IsAdmin {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $pr = New-Object Security.Principal.WindowsPrincipal($id)
        return $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $false }
}

function Assert-Admin {
    param([string]$ActionName = "выполнения этой операции")
    if (Test-IsAdmin) { return $true }
    Write-Host "[!] Для $ActionName требуются права Администратора." -ForegroundColor Red
    Write-Host "    Запустите z2flowPC.bat от имени Администратора." -ForegroundColor Yellow
    return $false
}

function Initialize-Directories {
    foreach ($d in @($script:BinDir, $script:LuaDir, $script:ListsDir, $script:StratDir, $script:StateDir, $script:BackupDir, $script:LogsDir, $script:TmpDir)) {
        if (-not (Test-Path -LiteralPath $d)) {
            New-Item -ItemType Directory -Path $d -Force | Out-Null
        }
    }
    Ensure-WssizeNoscaleLua
    Ensure-UserLists
}

function Load-Settings {
    if (Test-Path -LiteralPath $script:SettingsFile) {
        try {
            $obj = (Read-TextSafe $script:SettingsFile) | ConvertFrom-Json
            foreach ($k in @($script:Settings.Keys)) {
                if ($null -ne $obj.PSObject.Properties[$k]) {
                    $script:Settings[$k] = $obj.$k
                }
            }
        } catch {}
    }
}

function Save-Settings {
    try {
        $json = ([PSCustomObject]$script:Settings) | ConvertTo-Json -Depth 4
        Write-Utf8NoBom -Path $script:SettingsFile -Content ($json + "`n")
    } catch {}
}

function Get-HttpString {
    param([string]$Url, [int]$TimeoutSec = 10)
    try {
        $req = [System.Net.HttpWebRequest]::Create($Url)
        $req.Method = "GET"
        $req.Timeout = $TimeoutSec * 1000
        $req.ReadWriteTimeout = $TimeoutSec * 1000
        $req.UserAgent = "z2flowPC/$($script:Z2FLOWPC_VERSION)"
        $req.Headers.Add("Cache-Control", "no-cache")
        $resp = $req.GetResponse()
        try {
            $sr = New-Object System.IO.StreamReader($resp.GetResponseStream(), [System.Text.Encoding]::UTF8)
            try { return $sr.ReadToEnd() } finally { $sr.Close() }
        } finally { $resp.Close() }
    } catch { return $null }
}

function Get-HttpRedirectLocation {
    param([string]$Url, [int]$TimeoutSec = 8)
    try {
        $req = [System.Net.HttpWebRequest]::Create($Url)
        $req.Method = "HEAD"
        $req.AllowAutoRedirect = $true
        $req.Timeout = $TimeoutSec * 1000
        $req.UserAgent = "z2flowPC/$($script:Z2FLOWPC_VERSION)"
        $resp = $req.GetResponse()
        try { return $resp.ResponseUri.AbsoluteUri } finally { $resp.Close() }
    } catch { return $null }
}

function Invoke-DownloadFile {
    param([string]$Url, [string]$OutFile, [int]$TimeoutSec = 30)
    $tmp = $OutFile + ".dl.tmp"
    try {
        $parent = Split-Path -Parent $OutFile
        if ($parent -and -not (Test-Path -LiteralPath $parent)) {
            New-Item -ItemType Directory -Path $parent -Force | Out-Null
        }
        $req = [System.Net.HttpWebRequest]::Create($Url)
        $req.Method = "GET"
        $req.Timeout = $TimeoutSec * 1000
        $req.ReadWriteTimeout = $TimeoutSec * 1000
        $req.UserAgent = "z2flowPC/$($script:Z2FLOWPC_VERSION)"
        $req.AllowAutoRedirect = $true
        $resp = $req.GetResponse()
        try {
            $inStream = $resp.GetResponseStream()
            $outStream = [System.IO.File]::Create($tmp)
            try {
                $buf = New-Object byte[] 65536
                while (($read = $inStream.Read($buf, 0, $buf.Length)) -gt 0) {
                    $outStream.Write($buf, 0, $read)
                }
            } finally { $outStream.Close() }
        } finally { $resp.Close() }

        if ((Test-Path -LiteralPath $tmp) -and (Get-Item -LiteralPath $tmp).Length -gt 0) {
            Move-Item -LiteralPath $tmp -Destination $OutFile -Force
            return $true
        }
    } catch {}
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
    return $false
}

function Ensure-WssizeNoscaleLua {
    $path = Join-Path $script:LuaDir "wssize-noscale.lua"
    $lua = @"
-- RFC 7323 clean unscaled window for GooglevideoWS:
-- Stripping TCP_KIND_SCALE from outgoing SYN forces the server to omit Window Scale
-- in SYN-ACK, so BOTH client and server negotiate scale=0 (64 KB unscaled).
function wssize_strip_scale(ctx, desync)
    local tcp = desync.dis and desync.dis.tcp
    if not tcp then
        if not desync.dis.icmp then instance_cutoff_shim(ctx, desync) end
        return
    end
    direction_cutoff_opposite(ctx, desync)
    if not desync.outgoing then return end
    local flags = bitand(tcp.th_flags, TH_SYN + TH_ACK + TH_RST)
    if flags == TH_SYN and tcp.options then
        local idx = find_tcp_option(tcp.options, TCP_KIND_SCALE)
        if idx then
            table.remove(tcp.options, idx)
            instance_cutoff_shim(ctx, desync)
            return VERDICT_MODIFY
        end
    end
    instance_cutoff_shim(ctx, desync)
end
"@
    Write-Utf8NoBom -Path $path -Content ($lua -replace "`r`n", "`n")
}

# ==============================================================================
# VERSION DETECTION & LIVE UPDATE CHECK (ZERO GITHUB API LIMITS)
# ==============================================================================
function Get-LocalZapret2Version {
    if (-not (Test-Path -LiteralPath $script:Winws2Exe)) { return "" }
    try {
        $bytes = [System.IO.File]::ReadAllBytes($script:Winws2Exe)
        $ascii = [System.Text.Encoding]::ASCII.GetString($bytes)
        # winws2 embeds NFQWS2_COMPAT_VER followed shortly by "vX.Y.Z"
        $idx = $ascii.IndexOf("NFQWS2_COMPAT_VER")
        if ($idx -ge 0) {
            $slice = $ascii.Substring($idx, [Math]::Min(256, $ascii.Length - $idx))
            if ($slice -match 'v\d+\.\d+\.\d+[a-z0-9\-\.]*') {
                return $Matches[0]
            }
        }
        if ($ascii -match 'v\d+\.\d+\.\d+') { return $Matches[0] }
        return "installed"
    } catch { return "installed" }
}

function Get-LatestZapret2Version {
    $eff = Get-HttpRedirectLocation -Url $script:ZAPRET2_LATEST_URL -TimeoutSec 6
    if ($eff -and $eff -match '/releases/tag/([^/?#]+)') {
        return $Matches[1]
    }
    return ""
}

function Get-LatestFlowsealVersion {
    $v = Get-HttpString -Url ($script:FLOWSEAL_VERSION_URL + "?t=" + [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) -TimeoutSec 5
    if ($v) { return $v.Trim() }
    return ""
}

function Get-LatestSelfVersion {
    $v = Get-HttpString -Url ($script:SELF_REPO_RAW + "/version.txt?t=" + [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) -TimeoutSec 5
    if ($v -and $v.Trim() -match '^\d+\.\d+\.\d+') { return $v.Trim() }
    return ""
}

function Compare-SemVer {
    param([string]$LocalVer, [string]$RemoteVer)
    # Returns 1 if Remote > Local, 0 if equal, -1 if Local > Remote
    if (-not $RemoteVer -or -not $LocalVer) { return 0 }
    $l = @(($LocalVer -replace '^[^0-9]*', '') -split '[^0-9]+')
    $r = @(($RemoteVer -replace '^[^0-9]*', '') -split '[^0-9]+')
    for ($i = 0; $i -lt 3; $i++) {
        $li = if ($i -lt $l.Count -and $l[$i] -match '^\d+$') { [int]$l[$i] } else { 0 }
        $ri = if ($i -lt $r.Count -and $r[$i] -match '^\d+$') { [int]$r[$i] } else { 0 }
        if ($ri -gt $li) { return 1 }
        if ($ri -lt $li) { return -1 }
    }
    return 0
}

function Update-VersionCacheIfStale {
    param([switch]$Force)
    if (-not $Force -and (-not $script:Settings.AutoCheckUpdates -or $NoUpdateCheck)) { return }
    $need = $Force.IsPresent
    if (-not $need) {
        if (-not $script:Settings.LastUpdateCheckUtc) {
            $need = $true
        } else {
            try {
                $last = [DateTime]::Parse($script:Settings.LastUpdateCheckUtc).ToUniversalTime()
                if (([DateTime]::UtcNow - $last).TotalHours -ge 6) { $need = $true }
            } catch { $need = $true }
        }
    }
    if (-not $need) { return }
    $z2 = Get-LatestZapret2Version
    if ($z2) { $script:Settings.CachedZapret2Latest = $z2 }
    $fs = Get-LatestFlowsealVersion
    if ($fs) { $script:Settings.CachedFlowsealLatest = $fs }
    $sf = Get-LatestSelfVersion
    if ($sf) { $script:Settings.CachedSelfLatest = $sf }
    $script:Settings.LastUpdateCheckUtc = [DateTime]::UtcNow.ToString("o")
    Save-Settings
}

function Read-YesNoStrict {
    param([string]$Prompt)
    while ($true) {
        $ans = Read-Trimmed $Prompt
        if ($script:InputEof) { return $false }
        if (Test-IsYes $ans) { return $true }
        if (Test-IsNo  $ans) { return $false }
        Write-Host "  Пожалуйста, введите y (да) или n (нет)." -ForegroundColor DarkGray
    }
}

function Invoke-StartupUpdateCheck {
    if ($NoUpdateCheck -or -not $script:Settings.AutoCheckUpdates) { return }
    Write-Host "[*] Проверяю обновления z2flowPC и ядра zapret2..." -ForegroundColor DarkGray

    $remoteSelf = Get-LatestSelfVersion
    if ($remoteSelf) { $script:Settings.CachedSelfLatest = $remoteSelf }

    $remoteZ2 = Get-LatestZapret2Version
    if ($remoteZ2) { $script:Settings.CachedZapret2Latest = $remoteZ2 }

    $script:Settings.LastUpdateCheckUtc = [DateTime]::UtcNow.ToString("o")
    Save-Settings

    # 1. Check z2flowPC self-update first
    if ($remoteSelf -and (Compare-SemVer $script:Z2FLOWPC_VERSION $remoteSelf) -gt 0) {
        Clear-ScreenSafe
        Write-Host "============================================================" -ForegroundColor Yellow
        Write-Host "   ДОСТУПНО ОБНОВЛЕНИЕ Z2FLOWPC!" -ForegroundColor Yellow
        Write-Host "   Установлена: v$($script:Z2FLOWPC_VERSION)  ->  Новая версия: v$remoteSelf" -ForegroundColor White
        Write-Host "============================================================" -ForegroundColor Yellow
        Write-Host ""
        if (Read-YesNoStrict "Обновить z2flowPC сейчас? [y/n]: ") {
            if (Update-SelfFromGitHub) {
                Write-Host "[*] Перезапускаю z2flowPC в новую версию v$remoteSelf..." -ForegroundColor Cyan
                Start-Sleep -Milliseconds 600
                $selfPath = Join-Path $script:RootDir "z2flowPC.ps1"
                & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $selfPath -NoUpdateCheck
                exit $LASTEXITCODE
            } else {
                Wait-Enter
            }
        }
    }

    # 2. Check bol-van/zapret2 core update if zapret2 is already installed
    $localZ2 = Get-LocalZapret2Version
    if ($remoteZ2 -and $localZ2 -and (Test-Zapret2CoreInstalled) -and (Compare-SemVer $localZ2 $remoteZ2) -gt 0) {
        Clear-ScreenSafe
        Write-Host "============================================================" -ForegroundColor Yellow
        Write-Host "   ДОСТУПНО ОБНОВЛЕНИЕ ЯДРА ZAPRET2 (bol-van/zapret2)!" -ForegroundColor Yellow
        Write-Host "   Установлено: $localZ2  ->  Новая версия: $remoteZ2" -ForegroundColor White
        Write-Host "============================================================" -ForegroundColor Yellow
        Write-Host ""
        if (Read-YesNoStrict "Обновить ядро zapret2 сейчас? [y/n]: ") {
            [void](Update-Zapret2Core)
            Wait-Enter
        }
    }
}

# ==============================================================================
# SERVICE & PROCESS STATE
# ==============================================================================
function Test-Zapret2CoreInstalled {
    return (
        (Test-Path -LiteralPath $script:Winws2Exe) -and
        (Test-Path -LiteralPath (Join-Path $script:BinDir "WinDivert.dll")) -and
        (Test-Path -LiteralPath (Join-Path $script:BinDir "WinDivert64.sys")) -and
        (Test-Path -LiteralPath (Join-Path $script:BinDir "cygwin1.dll")) -and
        (Test-Path -LiteralPath (Join-Path $script:LuaDir "zapret-lib.lua")) -and
        (Test-Path -LiteralPath (Join-Path $script:LuaDir "zapret-antidpi.lua"))
    )
}

function Get-ServiceStateSafe {
    param([string]$Name)
    try {
        $svc = Get-Service -Name $Name -ErrorAction SilentlyContinue
        if ($null -eq $svc) { return "NOT_INSTALLED" }
        return $svc.Status.ToString().ToUpper()
    } catch { return "NOT_INSTALLED" }
}

function Test-Winws2Running {
    $p = Get-Process -Name "winws2" -ErrorAction SilentlyContinue
    return ($null -ne $p)
}

function Get-ActiveServiceStrategy {
    $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$($script:SERVICE_NAME)"
    if (Test-Path $regPath) {
        try {
            $props = Get-ItemProperty -Path $regPath -ErrorAction SilentlyContinue
            if ($props.PSObject.Properties["z2flowPC"] -and $props.z2flowPC) { return [string]$props.z2flowPC }
            if ($props.PSObject.Properties["zapret-discord-youtube"] -and $props.'zapret-discord-youtube') {
                return ([string]$props.'zapret-discord-youtube')
            }
        } catch {}
    }
    if ($script:Settings.ActiveStrategy) { return $script:Settings.ActiveStrategy }
    return "не выбрана"
}

function Enable-TcpTimestamps {
    try {
        $out = (& netsh interface tcp show global 2>&1) | Out-String
        if ($out -notmatch 'timestamps\s*:\s*enabled' -and $out -notmatch 'RFC 1323[^\r\n]*enabled') {
            & netsh interface tcp set global timestamps=enabled *> $null
        }
    } catch {}
}

$script:ForeignZapretCleanedOnce = $false

function Test-IsOwnZ2FlowPath {
    param([string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) { return $false }
    $ownNorm = $script:RootDir.TrimEnd('\')
    return ($Text.IndexOf($ownNorm, [StringComparison]::OrdinalIgnoreCase) -ge 0 -or $Text -match 'z2flowPC')
}

function Find-ForeignZapretItems {
    # Read-only discovery of competing zapret / Flowseal / GoodbyeDPI services, processes, startup entries & scheduled tasks
    $found = New-Object System.Collections.Generic.List[object]
    $knownSvcs = @("zapret", "zapret2", "zapret-discord-youtube", "discordfix_zapret", "winws1", "winws2", "GoodbyeDPI", "gdpi", "byedpi", "ciadpi")

    # 1. Foreign Windows Services
    try {
        foreach ($svcKey in (Get-ChildItem "HKLM:\SYSTEM\CurrentControlSet\Services" -ErrorAction SilentlyContinue)) {
            $sn = $svcKey.PSChildName
            if ($sn -in @("WinDivert", "WinDivert14")) { continue }
            $ip = ""
            try { $ip = [string](Get-ItemProperty -Path $svcKey.PSPath -Name "ImagePath" -ErrorAction SilentlyContinue).ImagePath } catch {}
            if ($ip -and (Test-IsOwnZ2FlowPath $ip)) { continue }
            if (($knownSvcs -contains $sn) -or ($ip -and $ip -match '(winws2?\.exe|goodbyedpi\.exe|ciadpi\.exe|zapret-discord-youtube)')) {
                $found.Add([PSCustomObject]@{ Kind="Service"; Name=$sn; Detail=$ip })
            }
        }
    } catch {}

    # 2. Foreign WinDivert driver loaded from another folder
    foreach ($drv in @("WinDivert", "WinDivert14")) {
        $dp = "HKLM:\SYSTEM\CurrentControlSet\Services\$drv"
        if (Test-Path $dp) {
            $dip = ""
            try { $dip = [string](Get-ItemProperty -Path $dp -Name "ImagePath" -ErrorAction SilentlyContinue).ImagePath } catch {}
            if ($dip -and -not (Test-IsOwnZ2FlowPath $dip)) {
                $found.Add([PSCustomObject]@{ Kind="Driver"; Name=$drv; Detail=$dip })
            }
        }
    }

    # 3. Running foreign processes
    foreach ($pn in @("winws2", "winws", "goodbyedpi", "ciadpi")) {
        foreach ($pr in @(Get-Process -Name $pn -ErrorAction SilentlyContinue)) {
            $pp = ""
            try { $pp = [string]$pr.Path } catch {}
            if ($pp -and (Test-IsOwnZ2FlowPath $pp)) { continue }
            $found.Add([PSCustomObject]@{ Kind="Process"; Name="$pn.exe"; Detail="PID=$($pr.Id) $pp"; Pid=$pr.Id })
        }
    }
    try {
        foreach ($cp in @(Get-CimInstance Win32_Process -Filter "Name='cmd.exe'" -ErrorAction SilentlyContinue)) {
            $cl = [string]$cp.CommandLine
            if ($cl -and $cp.ProcessId -ne $PID -and -not (Test-IsOwnZ2FlowPath $cl) -and $cl -match '(zapret-discord-youtube|general\s*\([^)]*\)\.bat|winws2?\.exe|goodbyedpi)') {
                $found.Add([PSCustomObject]@{ Kind="Process"; Name="cmd.exe"; Detail="PID=$($cp.ProcessId) $cl"; Pid=$cp.ProcessId })
            }
        }
    } catch {}

    # 4. Registry Run autostart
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
                if ($val -and -not (Test-IsOwnZ2FlowPath $val) -and $val -match '(winws2?\.exe|goodbyedpi\.exe|ciadpi\.exe|zapret-discord-youtube|general\s*\([^)]*\)\.bat)') {
                    $found.Add([PSCustomObject]@{ Kind="RegRun"; Name=$prop.Name; Detail=$val; RegKey=$rk })
                }
            }
        } catch {}
    }

    # 5. Startup folders (User + Common)
    $wsh = $null
    try { $wsh = New-Object -ComObject WScript.Shell } catch {}
    foreach ($sd in @([Environment]::GetFolderPath("Startup"), [Environment]::GetFolderPath("CommonStartup"))) {
        if (-not $sd -or -not (Test-Path -LiteralPath $sd)) { continue }
        foreach ($sf in @(Get-ChildItem -LiteralPath $sd -File -ErrorAction SilentlyContinue)) {
            if ($sf.Extension -notin @(".lnk", ".bat", ".cmd", ".vbs")) { continue }
            $blob = $sf.Name
            if ($sf.Extension -eq ".lnk" -and $wsh) {
                try {
                    $scTmp = $wsh.CreateShortcut($sf.FullName)
                    $blob += " $($scTmp.TargetPath) $($scTmp.Arguments) $($scTmp.WorkingDirectory)"
                } catch {}
            } else {
                $blob += " " + (Read-TextSafe $sf.FullName)
            }
            if (-not (Test-IsOwnZ2FlowPath $blob) -and $blob -match '(winws2?\.exe|goodbyedpi|ciadpi|zapret-discord-youtube|general\s*\([^)]*\)\.bat|\bzapret\b)') {
                $found.Add([PSCustomObject]@{ Kind="Startup"; Name=$sf.Name; Detail=$sf.FullName })
            }
        }
    }

    # 6. Scheduled Tasks
    try {
        foreach ($tk in @(Get-ScheduledTask -ErrorAction SilentlyContinue)) {
            $actTxt = ($tk.Actions | ForEach-Object { "$($_.Execute) $($_.Arguments) $($_.WorkingDirectory)" }) -join " "
            $hay = "$($tk.TaskName) $actTxt"
            if (-not (Test-IsOwnZ2FlowPath $hay) -and $hay -match '(winws2?\.exe|goodbyedpi|ciadpi|zapret-discord-youtube|\bzapret2?\b)') {
                $found.Add([PSCustomObject]@{ Kind="Task"; Name=$tk.TaskName; Detail=$actTxt; TaskPath=$tk.TaskPath })
            }
        }
    } catch {}

    return ,$found
}

function Remove-ForeignZapretInstalls {
    param([switch]$Quiet, [switch]$Force)
    if (-not $Force -and $script:ForeignZapretCleanedOnce) { return ,@() }
    if (-not (Test-IsAdmin)) { return ,@() }

    $items = Find-ForeignZapretItems
    $removed = New-Object System.Collections.Generic.List[string]

    # Step 1: Stop & delete foreign services first so SCM does not respawn them
    foreach ($it in ($items | Where-Object { $_.Kind -eq "Service" })) {
        try { & sc.exe stop $it.Name *> $null } catch {}
        $sw = [Diagnostics.Stopwatch]::StartNew()
        while ($sw.ElapsedMilliseconds -lt 2500) {
            if ((Get-ServiceStateSafe $it.Name) -in @("STOPPED", "NOT_INSTALLED")) { break }
            Start-Sleep -Milliseconds 150
        }
        try { & sc.exe delete $it.Name *> $null } catch {}
        $removed.Add("Служба: $($it.Name)")
    }

    # Step 2: Kill foreign running processes (winws, winws2, goodbyedpi, ciadpi, foreign cmd)
    foreach ($it in ($items | Where-Object { $_.Kind -eq "Process" })) {
        try {
            Stop-Process -Id $it.Pid -Force -ErrorAction SilentlyContinue
            $removed.Add("Процесс: $($it.Name) (PID $($it.Pid))")
        } catch {}
    }
    if ($removed.Count -gt 0) { Start-Sleep -Milliseconds 250 }

    # Step 3: Unload stale WinDivert driver pointing outside our bin\ folder
    foreach ($it in ($items | Where-Object { $_.Kind -eq "Driver" })) {
        try { & sc.exe stop $it.Name *> $null } catch {}
        Start-Sleep -Milliseconds 250
        try { & sc.exe delete $it.Name *> $null } catch {}
        $removed.Add("Драйвер из другой папки: $($it.Name)")
    }

    # Step 4: Remove Registry Run autostart entries
    foreach ($it in ($items | Where-Object { $_.Kind -eq "RegRun" })) {
        try {
            Remove-ItemProperty -Path $it.RegKey -Name $it.Name -ErrorAction SilentlyContinue
            $removed.Add("Автозапуск реестра: $($it.Name)")
        } catch {}
    }

    # Step 5: Remove Startup folder shortcuts / scripts
    foreach ($it in ($items | Where-Object { $_.Kind -eq "Startup" })) {
        try {
            Remove-Item -LiteralPath $it.Detail -Force -ErrorAction SilentlyContinue
            $removed.Add("Автозагрузка Startup: $($it.Name)")
        } catch {}
    }

    # Step 6: Remove Scheduled Tasks
    foreach ($it in ($items | Where-Object { $_.Kind -eq "Task" })) {
        try {
            Stop-ScheduledTask -TaskName $it.Name -TaskPath $it.TaskPath -ErrorAction SilentlyContinue
            Unregister-ScheduledTask -TaskName $it.Name -TaskPath $it.TaskPath -Confirm:$false -ErrorAction SilentlyContinue
            $removed.Add("Планировщик задач: $($it.Name)")
        } catch {}
    }

    $script:ForeignZapretCleanedOnce = $true
    if (-not $Quiet -and $removed.Count -gt 0) {
        Write-Host "[*] Отключены и убраны из автозапуска другие сборки zapret / GoodbyeDPI:" -ForegroundColor Yellow
        foreach ($r in $removed) { Write-Host "    - $r" -ForegroundColor DarkYellow }
    }
    return ,$removed
}

function Stop-AllZapret {
    param([switch]$RemoveService, [switch]$RemoveDriver)
    $svcState = Get-ServiceStateSafe $script:SERVICE_NAME
    if ($svcState -ne "NOT_INSTALLED") {
        try { & sc.exe stop $script:SERVICE_NAME *> $null } catch {}
        $sw = [Diagnostics.Stopwatch]::StartNew()
        while ($sw.ElapsedMilliseconds -lt 4000) {
            if ((Get-ServiceStateSafe $script:SERVICE_NAME) -eq "STOPPED") { break }
            Start-Sleep -Milliseconds 150
        }
        if ($RemoveService) {
            try { & sc.exe delete $script:SERVICE_NAME *> $null } catch {}
        }
    }

    foreach ($pname in @("winws2", "winws", "goodbyedpi", "ciadpi")) {
        $procs = Get-Process -Name $pname -ErrorAction SilentlyContinue
        if ($procs) {
            foreach ($p in $procs) {
                try { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } catch {}
            }
        }
    }
    Start-Sleep -Milliseconds 250

    if ($RemoveDriver) {
        foreach ($drv in @("WinDivert", "WinDivert14")) {
            if ((Get-ServiceStateSafe $drv) -ne "NOT_INSTALLED") {
                try { & sc.exe stop $drv *> $null } catch {}
                Start-Sleep -Milliseconds 250
                try { & sc.exe delete $drv *> $null } catch {}
            }
        }
    }
}

# ==============================================================================
# USER LISTS & CONFLICT RESOLUTION (IDENTICAL TO OPENWRT Z2FLOW)
# ==============================================================================
function Ensure-UserLists {
    if (-not (Test-Path -LiteralPath $script:UserHostsFile)) {
        Write-Utf8NoBom -Path $script:UserHostsFile -Content "# Ваши домены для приоритетного обхода (по одному в строке)`ndomain.example.abc`n"
    }
    if (-not (Test-Path -LiteralPath $script:UserHostsExclFile)) {
        Write-Utf8NoBom -Path $script:UserHostsExclFile -Content "domain.example.abc`n"
    }
    if (-not (Test-Path -LiteralPath $script:UserIpFile)) {
        Write-Utf8NoBom -Path $script:UserIpFile -Content "203.0.113.113/32`n"
    }
    if (-not (Test-Path -LiteralPath $script:UserIpExclFile)) {
        Write-Utf8NoBom -Path $script:UserIpExclFile -Content "203.0.113.113/32`n"
    }
}

function Get-RealListEntries {
    param([string]$FilePath, [string]$Placeholder)
    $res = New-Object System.Collections.Generic.List[string]
    if (-not (Test-Path -LiteralPath $FilePath)) { return ,$res }
    foreach ($raw in [System.IO.File]::ReadAllLines($FilePath, $script:UTF8_NOBOM)) {
        $line = $raw.Trim()
        if (-not $line -or $line.StartsWith("#") -or $line -eq $Placeholder) { continue }
        $res.Add($line)
    }
    return ,$res
}

function Test-ListHasRealEntries {
    param([string]$FilePath, [string]$Placeholder)
    return (@(Get-RealListEntries -FilePath $FilePath -Placeholder $Placeholder).Count -gt 0)
}

function Apply-IpsetModeFile {
    switch ($script:Settings.IpsetMode) {
        "any" {
            Write-Utf8NoBom -Path $script:IpsetAllFile -Content ""
        }
        "none" {
            Write-Utf8NoBom -Path $script:IpsetAllFile -Content "203.0.113.113/32`n"
        }
        "loaded" {
            if ((Test-Path -LiteralPath $script:IpsetLoadedFile) -and (Get-Item -LiteralPath $script:IpsetLoadedFile).Length -gt 0) {
                Copy-Item -LiteralPath $script:IpsetLoadedFile -Destination $script:IpsetAllFile -Force
            } else {
                Write-Utf8NoBom -Path $script:IpsetAllFile -Content ""
            }
        }
    }
}

function Test-ValidIpv4 {
    param([string]$Ip)
    if ($Ip -notmatch '^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$') { return $false }
    for ($i = 1; $i -le 4; $i++) {
        $oct = [int]$Matches[$i]
        if ($oct -lt 0 -or $oct -gt 255) { return $false }
    }
    return $true
}

function Parse-UserEntry {
    param([string]$Raw)
    if ([string]::IsNullOrWhiteSpace($Raw)) { return $null }
    $clean = ($Raw.Trim().ToLower() -replace '^https?://', '' -replace '\s+', '')
    $clean = ($clean -replace '[\?#].*$', '')
    if (-not $clean -or $clean.StartsWith("-")) { return $null }

    # Exact IPv4/CIDR
    if ($clean -match '^(\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})/(\d{1,2})$') {
        $ipPart = $Matches[1]; $cidr = [int]$Matches[2]
        if ((Test-ValidIpv4 $ipPart) -and $cidr -ge 0 -and $cidr -le 32) {
            return [PSCustomObject]@{ Type = "ip"; Value = "$ipPart/$cidr" }
        }
        return $null
    }

    # Strip path & port before checking IPv4 vs domain (handles 1.2.3.4:443/path and 999.999.999.999)
    $hostOnly = ($clean -replace '/.*$', '' -replace ':.*$', '')
    if (-not $hostOnly) { return $null }

    if ($hostOnly -match '^\d+\.\d+\.\d+\.\d+$') {
        if (Test-ValidIpv4 $hostOnly) {
            return [PSCustomObject]@{ Type = "ip"; Value = "$hostOnly/32" }
        }
        return $null
    }

    $dom = ($hostOnly -replace '^www\.', '' -replace '^\.+', '' -replace '\.+$', '')
    if (-not $dom -or $dom -eq "domain.example.abc" -or $dom.StartsWith("-") -or $dom -match '[^a-z0-9.\-]') {
        return $null
    }
    return [PSCustomObject]@{ Type = "domain"; Value = $dom }
}

function Remove-ExactFromList {
    param([string]$FilePath, [string]$Val)
    if (-not (Test-Path -LiteralPath $FilePath)) { return $false }
    $bare = $Val -replace '/32$', ''
    $lines = [System.IO.File]::ReadAllLines($FilePath, $script:UTF8_NOBOM)
    $kept = New-Object System.Collections.Generic.List[string]
    $removed = $false
    foreach ($l in $lines) {
        $t = $l.Trim()
        if ($t -eq $Val -or $t -eq $bare) {
            $removed = $true
            continue
        }
        $kept.Add($l)
    }
    if ($removed) {
        Write-Utf8NoBom -Path $FilePath -Content (($kept -join "`n") + $(if ($kept.Count -gt 0) { "`n" } else { "" }))
    }
    return $removed
}

function Find-ParentExcludeHit {
    param([string]$Domain)
    $entries = Get-RealListEntries -FilePath $script:UserHostsExclFile -Placeholder "domain.example.abc"
    $set = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($e in $entries) { [void]$set.Add($e) }
    $cur = $Domain.ToLower()
    while ($cur) {
        if ($set.Contains($cur)) { return $cur }
        $dot = $cur.IndexOf('.')
        if ($dot -lt 0) { break }
        $cur = $cur.Substring($dot + 1)
    }
    return ""
}

function Add-UserBypassEntry {
    param([string]$Raw)
    Ensure-UserLists
    $entry = Parse-UserEntry $Raw
    if ($null -eq $entry) {
        Write-Host "[!] Некорректный домен или IP." -ForegroundColor Red
        return $false
    }
    if ($entry.Type -eq "ip") {
        if (Remove-ExactFromList -FilePath $script:UserIpExclFile -Val $entry.Value) {
            Write-Host "[!] Конфликт решён: $($entry.Value) удалён из списка ИСКЛЮЧЕНИЙ." -ForegroundColor Yellow
        }
        $cur = Get-RealListEntries -FilePath $script:UserIpFile -Placeholder "203.0.113.113/32"
        if (-not ($cur -contains $entry.Value)) {
            $txt = Read-TextSafe $script:UserIpFile
            if ($txt -and -not $txt.EndsWith("`n")) { $txt += "`n" }
            Write-Utf8NoBom -Path $script:UserIpFile -Content ($txt + $entry.Value + "`n")
        }
        Write-Host "[+] IP/подсеть добавлена в приоритетный ОБХОД: $($entry.Value)" -ForegroundColor Green
    } else {
        if (Remove-ExactFromList -FilePath $script:UserHostsExclFile -Val $entry.Value) {
            Write-Host "[!] Конфликт решён: '$($entry.Value)' удалён из списка ИСКЛЮЧЕНИЙ." -ForegroundColor Yellow
        }
        $parentHit = Find-ParentExcludeHit $entry.Value
        if ($parentHit) {
            Write-Host "[i] '$($entry.Value)' попадает под общее исключение ('$parentHit'), но приоритетный профиль User_Bypass перекроет его!" -ForegroundColor Cyan
        }
        $cur = Get-RealListEntries -FilePath $script:UserHostsFile -Placeholder "domain.example.abc"
        if (-not ($cur -contains $entry.Value)) {
            $txt = Read-TextSafe $script:UserHostsFile
            if ($txt -and -not $txt.EndsWith("`n")) { $txt += "`n" }
            Write-Utf8NoBom -Path $script:UserHostsFile -Content ($txt + $entry.Value + "`n")
        }
        Write-Host "[+] Домен добавлен в приоритетный ОБХОД: $($entry.Value)" -ForegroundColor Green
    }
    Invoke-SilentReapply
    return $true
}

function Add-UserExcludeEntry {
    param([string]$Raw)
    Ensure-UserLists
    $entry = Parse-UserEntry $Raw
    if ($null -eq $entry) {
        Write-Host "[!] Некорректный домен или IP." -ForegroundColor Red
        return $false
    }
    if ($entry.Type -eq "ip") {
        if (Remove-ExactFromList -FilePath $script:UserIpFile -Val $entry.Value) {
            Write-Host "[!] Конфликт решён: $($entry.Value) удалён из списка ОБХОДА." -ForegroundColor Yellow
        }
        $cur = Get-RealListEntries -FilePath $script:UserIpExclFile -Placeholder "203.0.113.113/32"
        if (-not ($cur -contains $entry.Value)) {
            $txt = Read-TextSafe $script:UserIpExclFile
            if ($txt -and -not $txt.EndsWith("`n")) { $txt += "`n" }
            Write-Utf8NoBom -Path $script:UserIpExclFile -Content ($txt + $entry.Value + "`n")
        }
        Write-Host "[+] IP/подсеть добавлена в ИСКЛЮЧЕНИЯ: $($entry.Value)" -ForegroundColor Green
    } else {
        if (Remove-ExactFromList -FilePath $script:UserHostsFile -Val $entry.Value) {
            Write-Host "[!] Конфликт решён: '$($entry.Value)' удалён из списка ОБХОДА." -ForegroundColor Yellow
        }
        $cur = Get-RealListEntries -FilePath $script:UserHostsExclFile -Placeholder "domain.example.abc"
        if (-not ($cur -contains $entry.Value)) {
            $txt = Read-TextSafe $script:UserHostsExclFile
            if ($txt -and -not $txt.EndsWith("`n")) { $txt += "`n" }
            Write-Utf8NoBom -Path $script:UserHostsExclFile -Content ($txt + $entry.Value + "`n")
        }
        Write-Host "[+] Домен добавлен в ИСКЛЮЧЕНИЯ: $($entry.Value)" -ForegroundColor Green
    }
    Invoke-SilentReapply
    return $true
}

# ==============================================================================
# ASSETS & CORE UPDATES (ZAPRET2 + FLOWSEAL + EXCLUDE + SELF)
# ==============================================================================
function Update-Zapret2Core {
    param([switch]$Quiet)
    if (-not (Assert-Admin "обновления ядра zapret2 (winws2.exe и WinDivert)")) { return $false }

    $curVer = Get-LocalZapret2Version
    $latestVer = Get-LatestZapret2Version
    if (-not $Quiet) {
        Write-Host "[*] Текущая версия zapret2 (winws2.exe): $(if ($curVer) { $curVer } else { 'не установлен' })" -ForegroundColor Cyan
        Write-Host "[*] Последний релиз bol-van/zapret2:     $(if ($latestVer) { $latestVer } else { 'не удалось определить' })" -ForegroundColor Cyan
        Write-Host "[*] Скачиваю официальную Windows-сборку из bol-van/zapret-win-bundle..." -ForegroundColor Cyan
    }

    $stageBin = Join-Path $script:TmpDir "z2core_bin"
    $stageLua = Join-Path $script:TmpDir "z2core_lua"
    if (Test-Path -LiteralPath $stageBin) { Remove-Item -LiteralPath $stageBin -Recurse -Force -ErrorAction SilentlyContinue }
    if (Test-Path -LiteralPath $stageLua) { Remove-Item -LiteralPath $stageLua -Recurse -Force -ErrorAction SilentlyContinue }
    New-Item -ItemType Directory -Path $stageBin -Force | Out-Null
    New-Item -ItemType Directory -Path $stageLua -Force | Out-Null

    $binFiles = @("winws2.exe", "WinDivert.dll", "WinDivert64.sys", "cygwin1.dll")
    $luaFiles = @("zapret-lib.lua", "zapret-antidpi.lua", "zapret-auto.lua", "zapret-obfs.lua")

    foreach ($bf in $binFiles) {
        $url = "$($script:WIN_BUNDLE_RAW)/$bf"
        $dst = Join-Path $stageBin $bf
        if (-not $Quiet) { Write-Host "    -> $bf" -ForegroundColor DarkGray }
        if (-not (Invoke-DownloadFile -Url $url -OutFile $dst -TimeoutSec 45)) {
            Write-Host "[!] Ошибка скачивания $bf с $url" -ForegroundColor Red
            return $false
        }
    }

    # Validate winws2.exe has valid PE MZ header
    $hdr = [System.IO.File]::ReadAllBytes((Join-Path $stageBin "winws2.exe"))
    if ($hdr.Length -lt 100000 -or $hdr[0] -ne 0x4D -or $hdr[1] -ne 0x5A) {
        Write-Host "[!] Скачанный winws2.exe повреждён (неверный PE-заголовок). Отмена." -ForegroundColor Red
        return $false
    }

    foreach ($lf in $luaFiles) {
        $url = "$($script:WIN_BUNDLE_RAW)/lua/$lf"
        $dst = Join-Path $stageLua $lf
        if (-not (Invoke-DownloadFile -Url $url -OutFile $dst -TimeoutSec 25)) {
            if ($lf -in @("zapret-lib.lua", "zapret-antidpi.lua")) {
                Write-Host "[!] Ошибка скачивания обязательного $lf" -ForegroundColor Red
                return $false
            }
        }
    }

    # Remember running state, stop service + driver to unlock winws2.exe & WinDivert64.sys
    $wasRunning = Test-Winws2Running
    $wasService = ((Get-ServiceStateSafe $script:SERVICE_NAME) -eq "RUNNING")
    Stop-AllZapret -RemoveDriver

    try {
        foreach ($bf in $binFiles) {
            Copy-Item -LiteralPath (Join-Path $stageBin $bf) -Destination (Join-Path $script:BinDir $bf) -Force
        }
        foreach ($lf in $luaFiles) {
            $src = Join-Path $stageLua $lf
            if (Test-Path -LiteralPath $src) {
                $txt = [System.IO.File]::ReadAllText($src) -replace "`r`n", "`n"
                Write-Utf8NoBom -Path (Join-Path $script:LuaDir $lf) -Content $txt
            }
        }
    } catch {
        Write-Host "[!] Не удалось заменить файлы ядра (возможно, файл занят антивирусом/процессом): $($_.Exception.Message)" -ForegroundColor Red
        return $false
    } finally {
        Remove-Item -LiteralPath $stageBin -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $stageLua -Recurse -Force -ErrorAction SilentlyContinue
    }

    $newVer = Get-LocalZapret2Version
    if ($latestVer) { $script:Settings.CachedZapret2Latest = $latestVer; Save-Settings }
    if (-not $Quiet) {
        Write-Host "[OK] Ядро zapret2 успешно обновлено: $newVer (winws2.exe + WinDivert + cygwin1.dll + core Lua)" -ForegroundColor Green
    }

    if ($wasService -or $wasRunning) {
        Invoke-SilentReapply
    }
    return $true
}

function Update-ExcludeFromRepo {
    param([switch]$Quiet)
    $raw = Get-HttpString -Url ($script:USER_EXCLUDE_URL + "?t=" + [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) -TimeoutSec 12
    if ($raw -and $raw.Length -gt 50) {
        Ensure-UserLists
        $bypassSet = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($b in (Get-RealListEntries $script:UserHostsFile "domain.example.abc")) { [void]$bypassSet.Add($b) }

        $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
        $merged = New-Object System.Collections.Generic.List[string]

        # 1. Downloaded curated exclude list from GitHub (skip anything user explicitly put in bypass)
        foreach ($l in (($raw -replace "`r", "") -split "`n")) {
            $t = $l.Trim()
            if (-not $t -or $t.StartsWith("#")) { continue }
            if ($bypassSet.Contains($t)) { continue }
            if ($seen.Add($t)) { $merged.Add($t) }
        }
        # 2. Preserve any extra user-added exclusions already in list-exclude-user.txt
        foreach ($ex in (Get-RealListEntries $script:UserHostsExclFile "domain.example.abc")) {
            if ($bypassSet.Contains($ex)) { continue }
            if ($seen.Add($ex)) { $merged.Add($ex) }
        }

        Write-Utf8NoBom -Path $script:UserHostsExclFile -Content (($merged -join "`n") + "`n")
        if (-not $Quiet) {
            Write-Host "  [OK] list-exclude-user.txt ($($merged.Count) строк, с сохранением ваших исключений) <- GitHub" -ForegroundColor Green
        }
        return $true
    }
    if (-not $Quiet) {
        Write-Host "  [!] Не удалось скачать список исключений с GitHub." -ForegroundColor Yellow
    }
    return $false
}

function Update-FlowsealAssets {
    param([switch]$Quiet)
    Initialize-Directories
    $zipPath = Join-Path $script:TmpDir "flowseal_main.zip"
    $extDir  = Join-Path $script:TmpDir "flowseal_extract"

    if (-not $Quiet) {
        Write-Host "[*] Скачиваю стратегии, листы, фейки и Lua Flowseal одним ZIP-архивом..." -ForegroundColor Cyan
    }
    if (-not (Invoke-DownloadFile -Url $script:FLOWSEAL_ZIP_URL -OutFile $zipPath -TimeoutSec 45)) {
        Write-Host "[!] Ошибка скачивания архива Flowseal." -ForegroundColor Red
        return $false
    }

    if (Test-Path -LiteralPath $extDir) { Remove-Item -LiteralPath $extDir -Recurse -Force -ErrorAction SilentlyContinue }
    try {
        [System.IO.Compression.ZipFile]::ExtractToDirectory($zipPath, $extDir)
    } catch {
        Write-Host "[!] Ошибка распаковки архива Flowseal: $($_.Exception.Message)" -ForegroundColor Red
        return $false
    } finally {
        Remove-Item -LiteralPath $zipPath -Force -ErrorAction SilentlyContinue
    }

    $srcRoot = Get-ChildItem -LiteralPath $extDir -Directory | Select-Object -First 1
    if ($null -eq $srcRoot) {
        Write-Host "[!] Неожиданная структура архива Flowseal." -ForegroundColor Red
        return $false
    }
    $root = $srcRoot.FullName

    # 1. Update general*.bat ONLY after verifying archive actually contains strategies (preserve custom*.bat)
    $newBats = @(Get-ChildItem -LiteralPath $root -Filter "general*.bat" -File -ErrorAction SilentlyContinue)
    $batCount = 0
    if ($newBats.Count -gt 0) {
        Get-ChildItem -LiteralPath $script:StratDir -Filter "general*.bat" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
        foreach ($bf in $newBats) {
            Copy-Item -LiteralPath $bf.FullName -Destination (Join-Path $script:StratDir $bf.Name) -Force
            $batCount++
        }
    }
    if (-not $Quiet) { Write-Host "  [OK] Стратегии Flowseal (.bat): $batCount шт." -ForegroundColor Green }

    # 2. Update Flowseal Lua helpers (preserve core zapret-*.lua from bol-van unless missing!)
    $luaSrc = Join-Path $root "lua"
    $luaCount = 0
    if (Test-Path -LiteralPath $luaSrc) {
        foreach ($lf in (Get-ChildItem -LiteralPath $luaSrc -Filter "*.lua" -File)) {
            $dstLua = Join-Path $script:LuaDir $lf.Name
            if ($lf.Name -like "zapret-*.lua" -and (Test-Path -LiteralPath $dstLua)) {
                continue
            }
            $txt = [System.IO.File]::ReadAllText($lf.FullName) -replace "`r`n", "`n"
            Write-Utf8NoBom -Path $dstLua -Content $txt
            $luaCount++
        }
    }
    Ensure-WssizeNoscaleLua
    if (-not $Quiet) { Write-Host "  [OK] Lua-скрипты Flowseal: $luaCount шт. (+ wssize-noscale.lua)" -ForegroundColor Green }

    # 3. Update fake .bin files (and seed winws2/WinDivert if user hasn't updated core yet)
    $binSrc = Join-Path $root "bin"
    $binCount = 0
    if (Test-Path -LiteralPath $binSrc) {
        foreach ($binf in (Get-ChildItem -LiteralPath $binSrc -Filter "*.bin" -File)) {
            $dstBin = Join-Path $script:BinDir $binf.Name
            # Preserve custom ACTIVE_* if user already customized them, else copy
            if ($binf.Name -like "ACTIVE_*" -and (Test-Path -LiteralPath $dstBin)) {
                $binCount++
                continue
            }
            Copy-Item -LiteralPath $binf.FullName -Destination $dstBin -Force
            $binCount++
        }
        # Fallback seed for core binaries if absent
        foreach ($core in @("winws2.exe", "WinDivert.dll", "WinDivert64.sys", "cygwin1.dll")) {
            $srcCore = Join-Path $binSrc $core
            $dstCore = Join-Path $script:BinDir $core
            if ((Test-Path -LiteralPath $srcCore) -and -not (Test-Path -LiteralPath $dstCore)) {
                Copy-Item -LiteralPath $srcCore -Destination $dstCore -Force
            }
        }
    }
    if (-not $Quiet) { Write-Host "  [OK] Фейковые .bin пакеты: $binCount шт." -ForegroundColor Green }

    # 4. Update lists
    $listsSrc = Join-Path $root "lists"
    if (Test-Path -LiteralPath $listsSrc) {
        foreach ($lst in @("list-general.txt", "list-google.txt", "ipset-exclude.txt")) {
            $s = Join-Path $listsSrc $lst
            if (Test-Path -LiteralPath $s) {
                $txt = [System.IO.File]::ReadAllText($s) -replace "`r`n", "`n"
                Write-Utf8NoBom -Path (Join-Path $script:ListsDir $lst) -Content $txt
            }
        }
        $ipAllSrc = Join-Path $listsSrc "ipset-all.txt"
        if (Test-Path -LiteralPath $ipAllSrc) {
            $txt = [System.IO.File]::ReadAllText($ipAllSrc) -replace "`r`n", "`n"
            Write-Utf8NoBom -Path $script:IpsetLoadedFile -Content $txt
        }
    }

    # 5. Curated exclude list from RiderFyCfy/z2flow (with Flowseal fallback)
    if (-not (Update-ExcludeFromRepo -Quiet:$Quiet)) {
        $fsEx = Join-Path $listsSrc "list-exclude.txt"
        if ((Test-Path -LiteralPath $fsEx) -and -not (Test-ListHasRealEntries $script:UserHostsExclFile "domain.example.abc")) {
            $txt = [System.IO.File]::ReadAllText($fsEx) -replace "`r`n", "`n"
            Write-Utf8NoBom -Path $script:UserHostsExclFile -Content $txt
        }
    }

    Remove-Item -LiteralPath $extDir -Recurse -Force -ErrorAction SilentlyContinue
    Ensure-UserLists
    Apply-IpsetModeFile
    if (-not $Quiet) { Write-Host "[OK] Все ресурсы Flowseal синхронизированы!" -ForegroundColor Green }
    return $true
}

function Update-SelfFromGitHub {
    Write-Host "[*] Проверяю обновление z2flowPC ($($script:SELF_REPO_URL))..." -ForegroundColor Cyan
    $remoteVer = Get-LatestSelfVersion
    if (-not $remoteVer) {
        Write-Host "[!] Не удалось получить version.txt из репозитория RiderFyCfy/z2flowPC." -ForegroundColor Yellow
        return $false
    }
    Write-Host "    Локальная версия: $($script:Z2FLOWPC_VERSION) | На GitHub: $remoteVer" -ForegroundColor Cyan
    if ((Compare-SemVer $script:Z2FLOWPC_VERSION $remoteVer) -le 0) {
        Write-Host "[OK] У вас уже установлена последняя версия z2flowPC ($($script:Z2FLOWPC_VERSION))." -ForegroundColor Green
        return $true
    }

    $tmpPs1 = Join-Path $script:TmpDir "z2flowPC.ps1.new"
    $tmpBat = Join-Path $script:TmpDir "z2flowPC.bat.new"
    $ts = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    if (-not (Invoke-DownloadFile -Url "$($script:SELF_REPO_RAW)/z2flowPC.ps1?t=$ts" -OutFile $tmpPs1 -TimeoutSec 20)) {
        Write-Host "[!] Не удалось скачать z2flowPC.ps1." -ForegroundColor Red
        return $false
    }

    # Ensure UTF-8 BOM so Windows PowerShell 5.1 parses Cyrillic reliably on any locale
    $rawBytes = [System.IO.File]::ReadAllBytes($tmpPs1)
    if ($rawBytes.Length -lt 3 -or $rawBytes[0] -ne 0xEF -or $rawBytes[1] -ne 0xBB -or $rawBytes[2] -ne 0xBF) {
        $utf8Bom = New-Object System.Text.UTF8Encoding($true)
        $txt = [System.Text.Encoding]::UTF8.GetString($rawBytes)
        [System.IO.File]::WriteAllText($tmpPs1, $txt, $utf8Bom)
    }

    # Validate PowerShell syntax before replacing self!
    $parseErrs = $null
    $tokens = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($tmpPs1, [ref]$tokens, [ref]$parseErrs)
    if ($parseErrs -and $parseErrs.Count -gt 0) {
        Write-Host "[!] Скачанный z2flowPC.ps1 содержит синтаксические ошибки — обновление отменено!" -ForegroundColor Red
        Remove-Item -LiteralPath $tmpPs1 -Force -ErrorAction SilentlyContinue
        return $false
    }

    Move-Item -LiteralPath $tmpPs1 -Destination (Join-Path $script:RootDir "z2flowPC.ps1") -Force
    Unblock-File -LiteralPath (Join-Path $script:RootDir "z2flowPC.ps1") -ErrorAction SilentlyContinue
    if (Invoke-DownloadFile -Url "$($script:SELF_REPO_RAW)/z2flowPC.bat?t=$ts" -OutFile $tmpBat -TimeoutSec 15) {
        Move-Item -LiteralPath $tmpBat -Destination (Join-Path $script:RootDir "z2flowPC.bat") -Force
        Unblock-File -LiteralPath (Join-Path $script:RootDir "z2flowPC.bat") -ErrorAction SilentlyContinue
    }
    Write-Utf8NoBom -Path (Join-Path $script:RootDir "version.txt") -Content ($remoteVer + "`n")
    $script:Settings.CachedSelfLatest = $remoteVer
    Save-Settings
    Write-Host "[OK] z2flowPC обновлён до v$remoteVer! Перезапустите z2flowPC.bat." -ForegroundColor Green
    return $true
}

function Ensure-AssetsPresent {
    $hasStrats = @(Get-ChildItem -LiteralPath $script:StratDir -Filter "general*.bat" -ErrorAction SilentlyContinue).Count -gt 0
    if (-not $hasStrats -or -not (Test-Path -LiteralPath (Join-Path $script:LuaDir "blobs.lua"))) {
        Write-Host "[*] Стратегии Flowseal ещё не загружены — скачиваю..." -ForegroundColor Yellow
        if (-not (Update-FlowsealAssets)) { return $false }
    }
    if (-not (Test-Zapret2CoreInstalled)) {
        Write-Host "[*] Ядро zapret2 (winws2.exe / WinDivert) ещё не установлено — скачиваю..." -ForegroundColor Yellow
        if (-not (Update-Zapret2Core)) { return $false }
    }
    Ensure-UserLists
    Apply-IpsetModeFile
    return $true
}

# ==============================================================================
# NATURAL STRATEGY SORTING
# ==============================================================================
function Get-SortedStrategies {
    $files = @(Get-ChildItem -LiteralPath $script:StratDir -Filter "*.bat" -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^(custom|general).*\.bat$' })
    $sorted = $files | Sort-Object {
        $name = $_.Name
        $key = $name -replace '\.bat$', ''
        if ($name -like 'custom*') { return "0000_0000_$name" }
        if ($key -eq 'general')    { return "0001_0000_$name" }
        $inner = $key -replace '^general \(', '' -replace '\)$', ''
        if ($inner -eq 'ALT') { return "0100_0001_$name" }
        if ($inner -match '^ALT(\d+)$') { return ("0100_{0:D4}_{1}" -f [int]$Matches[1], $name) }
        if ($inner -eq 'EXP') { return "0200_0000_$name" }
        if ($inner -match '^(.*)\s+ALT(\d+)$') { return ("0300_{0}_{1:D4}_{2}" -f $Matches[1], [int]$Matches[2], $name) }
        if ($inner -match '^(.*)\s+ALT$') { return ("0300_{0}_0001_{1}" -f $Matches[1], $name) }
        return "0300_${inner}_0000_$name"
    }
    return ,@($sorted | ForEach-Object { $_.Name })
}

# ==============================================================================
# STRATEGY .BAT -> WINWS2.EXE ARGUMENTS CONVERTER
# ==============================================================================
function Split-CmdTokens {
    param([string]$Line)
    $list = New-Object System.Collections.Generic.List[string]
    $cur = New-Object System.Text.StringBuilder
    $inQ = $false
    for ($i = 0; $i -lt $Line.Length; $i++) {
        $ch = $Line[$i]
        if ($ch -eq '"') {
            $inQ = -not $inQ
            continue
        }
        if (-not $inQ -and ($ch -eq ' ' -or $ch -eq "`t")) {
            if ($cur.Length -gt 0) {
                $list.Add($cur.ToString())
                [void]$cur.Clear()
            }
            continue
        }
        [void]$cur.Append($ch)
    }
    if ($cur.Length -gt 0) { $list.Add($cur.ToString()) }
    return ,$list
}

function Format-Winws2Token {
    param([string]$Tok)
    if ($Tok -match '[\s;()]') {
        return ('"' + ($Tok -replace '"', '\"') + '"')
    }
    return $Tok
}

function Convert-BatToWinws2Args {
    param([string]$StratName)
    $batPath = Join-Path $script:StratDir $StratName
    if (-not (Test-Path -LiteralPath $batPath)) { return $null }

    Ensure-UserLists
    Apply-IpsetModeFile

    $hasUserDom = Test-ListHasRealEntries $script:UserHostsFile "domain.example.abc"
    $hasUserIp  = Test-ListHasRealEntries $script:UserIpFile "203.0.113.113/32"

    $gfMode = $script:Settings.GameFilterMode
    $gfTcp = "12"; $gfUdp = "12"
    $wfTcpOut = "80,443,2053,2083,2087,2096,8443"
    $wfUdpOut = "443,19294-19344,50000-65535"

    switch ($gfMode) {
        "all" {
            $gfTcp = $script:Settings.GameTcpRange
            $gfUdp = $script:Settings.GameUdpRange
            $wfTcpOut = if ($gfTcp -eq "1024-65535") { "80,443,$gfTcp" } else { "80,443,2053,2083,2087,2096,8443,$gfTcp" }
            $wfUdpOut = if ($gfUdp -eq "1024-65535") { "443,$gfUdp" } else { "443,19294-19344,50000-65535,$gfUdp" }
        }
        "tcp" {
            $gfTcp = $script:Settings.GameTcpRange
            $wfTcpOut = if ($gfTcp -eq "1024-65535") { "80,443,$gfTcp" } else { "80,443,2053,2083,2087,2096,8443,$gfTcp" }
        }
        "udp" {
            $gfUdp = $script:Settings.GameUdpRange
            $wfUdpOut = if ($gfUdp -eq "1024-65535") { "443,$gfUdp" } else { "443,19294-19344,50000-65535,$gfUdp" }
        }
    }

    $ywsMode = $script:Settings.YoutubeWsMode
    $ywsGlobalTokens = New-Object System.Collections.Generic.List[string]
    $ywsProfileTokens = New-Object System.Collections.Generic.List[string]

    $hasWsRetry = Test-Path -LiteralPath (Join-Path $script:LuaDir "wssize-retry.lua")
    $hasWsComp  = Test-Path -LiteralPath (Join-Path $script:LuaDir "wssize-compensate.lua")

    $uExclTokens = @(
        "--hostlist-exclude=..\lists\list-exclude-user.txt",
        "--ipset-exclude=..\lists\ipset-exclude-user.txt"
    )
    $ytQuicTokens = @(
        "--name=Youtube_Quic_Drop",
        "--filter-udp=443",
        "--filter-l7=quic",
        "--hostlist-domains=$($script:YtQuicDropDomains)",
        "--hostlist-exclude=..\lists\list-exclude-user.txt",
        "--ipset-exclude=..\lists\ipset-exclude-user.txt",
        "--payload=quic_initial",
        "--lua-desync=drop",
        "--new"
    )

    switch ($ywsMode) {
        "multidisorder" {
            foreach ($t in $ytQuicTokens) { $ywsProfileTokens.Add($t) }
            foreach ($t in @(
                "--name=Googlevideo", "--filter-tcp=443", "--hostlist-domains=googlevideo.com",
                $uExclTokens[0], $uExclTokens[1],
                "--payload=tls_client_hello",
                "--lua-desync=multidisorder:pos=1,midsld",
                "--new"
            )) { $ywsProfileTokens.Add($t) }
        }
        "multisplit" {
            foreach ($t in $ytQuicTokens) { $ywsProfileTokens.Add($t) }
            foreach ($t in @(
                "--name=Googlevideo", "--filter-tcp=443", "--hostlist-domains=googlevideo.com",
                $uExclTokens[0], $uExclTokens[1],
                "--payload=tls_client_hello",
                "--lua-desync=multisplit:pos=1,midsld:seqovl=1",
                "--new"
            )) { $ywsProfileTokens.Add($t) }
        }
        "multisplit-ipid" {
            # Internal A/B probe profile: multisplit WITH :ip_id=zero to detect ISP IP-ID=0 filtering
            foreach ($t in $ytQuicTokens) { $ywsProfileTokens.Add($t) }
            foreach ($t in @(
                "--name=Googlevideo", "--filter-tcp=443", "--hostlist-domains=googlevideo.com",
                $uExclTokens[0], $uExclTokens[1],
                "--payload=tls_client_hello",
                "--lua-desync=multisplit:pos=1,midsld:seqovl=1:ip_id=zero",
                "--new"
            )) { $ywsProfileTokens.Add($t) }
        }
        "ws-hfs" {
            Ensure-WssizeNoscaleLua
            foreach ($t in $ytQuicTokens) { $ywsProfileTokens.Add($t) }
            if ($hasWsRetry) {
                foreach ($t in @("--wf-tcp-empty=1", "--ipcache-hostname=1", "--lua-init=@..\lua\wssize-noscale.lua", "--lua-init=@..\lua\wssize-retry.lua")) {
                    $ywsGlobalTokens.Add($t)
                }
                foreach ($t in @(
                    "--name=GooglevideoWS", "--filter-tcp=443", "--hostlist-domains=googlevideo.com",
                    $uExclTokens[0], $uExclTokens[1],
                    "--payload=all", "--in-range=-s1",
                    "--lua-desync=wssize_first_retry", "--lua-desync=wssize_strip_scale",
                    "--in-range=x", "--lua-desync=wssize:wsize=1",
                    "--payload=tls_client_hello",
                    "--lua-desync=hostfakesplit:host=www.google.com:nofake2:tcp_ts=-600000:ip_id=zero:repeats=4",
                    "--new"
                )) { $ywsProfileTokens.Add($t) }
            } else {
                # Fallback if wssize-retry.lua is missing
                foreach ($t in @(
                    "--name=Googlevideo_HFS", "--filter-tcp=443", "--hostlist-domains=googlevideo.com",
                    $uExclTokens[0], $uExclTokens[1],
                    "--payload=tls_client_hello",
                    "--lua-desync=hostfakesplit:host=www.google.com:nofake2:tcp_ts=-600000:ip_id=zero:repeats=4",
                    "--new"
                )) { $ywsProfileTokens.Add($t) }
            }
        }
        "hostfakesplit" {
            foreach ($t in $ytQuicTokens) { $ywsProfileTokens.Add($t) }
            foreach ($t in @(
                "--name=Googlevideo_HFS", "--filter-tcp=443", "--hostlist-domains=googlevideo.com",
                $uExclTokens[0], $uExclTokens[1],
                "--payload=tls_client_hello",
                "--lua-desync=hostfakesplit:host=www.google.com:nofake2:tcp_ts=-600000:ip_id=zero:repeats=4",
                "--new"
            )) { $ywsProfileTokens.Add($t) }
        }
        { $_ -in @("ws-disorder", "ws-disorder2", "ws-fake") } {
            foreach ($t in $ytQuicTokens) { $ywsProfileTokens.Add($t) }
            if ($hasWsRetry -and $hasWsComp) {
                $wsTail = @()
                $wsBlob = @()
                switch ($ywsMode) {
                    "ws-disorder"  { $wsTail = @("--lua-desync=multidisorder:pos=1,midsld-1:ip_id=zero") }
                    "ws-disorder2" { $wsTail = @("--lua-desync=multidisorder:pos=1,sld+2,midsld+2,endhost-3:ip_id=zero") }
                    "ws-fake" {
                        $wsBlob = @("--blob=gz:0x00000000")
                        $wsTail = @(
                            "--lua-desync=fake:blob=gz:tcp_seq=-10000:tcp_ack=-66000:ip_id=zero:repeats=5",
                            "--lua-desync=multidisorder:pos=1,midsld:ip_id=zero"
                        )
                    }
                }
                foreach ($t in (@("--wf-tcp-empty=1", "--ipcache-hostname=1") + $wsBlob + @("--lua-init=@..\lua\wssize-compensate.lua", "--lua-init=@..\lua\wssize-retry.lua"))) {
                    $ywsGlobalTokens.Add($t)
                }
                foreach ($t in (@(
                    "--name=GooglevideoWS", "--filter-tcp=443", "--hostlist-domains=googlevideo.com",
                    $uExclTokens[0], $uExclTokens[1],
                    "--payload=all", "--in-range=-s1",
                    "--lua-desync=wssize_first_retry", "--lua-desync=wssize_compensate",
                    "--in-range=x", "--lua-desync=wssize:wsize=1:scale=1",
                    "--payload=tls_client_hello"
                ) + $wsTail + @("--new"))) { $ywsProfileTokens.Add($t) }
            } else {
                foreach ($t in @(
                    "--name=Googlevideo_HFS", "--filter-tcp=443", "--hostlist-domains=googlevideo.com",
                    $uExclTokens[0], $uExclTokens[1],
                    "--payload=tls_client_hello",
                    "--lua-desync=hostfakesplit:host=www.google.com:nofake2:tcp_ts=-600000:ip_id=zero:repeats=4",
                    "--new"
                )) { $ywsProfileTokens.Add($t) }
            }
        }
    }

    $outTokens = New-Object System.Collections.Generic.List[string]
    $outTokens.Add("--chdir")
    $outTokens.Add("--wf-tcp-out=$wfTcpOut")
    $outTokens.Add("--wf-udp-out=$wfUdpOut")
    if ($script:Settings.DebugLog) {
        $outTokens.Add("--debug=@..\logs\winws2.log")
    }
    foreach ($t in $ywsGlobalTokens) { $outTokens.Add($t) }

    $lines = [System.IO.File]::ReadAllLines($batPath, $script:UTF8_NOBOM)
    $started = $false
    $proto = "tcp"
    $curName = ""
    $skipMode = ""
    $inDtls = $false
    $dtlsAll = New-Object System.Collections.Generic.List[string]
    $dtlsDesync = New-Object System.Collections.Generic.List[string]
    $seenExcl = New-Object 'System.Collections.Generic.HashSet[string]'
    $seenInit = New-Object 'System.Collections.Generic.HashSet[string]'
    $seenImport = New-Object 'System.Collections.Generic.HashSet[string]'
    $profileCount = 0

    $flushDomainTls = {
        if ($hasUserDom -and $dtlsDesync.Count -gt 0) {
            foreach ($t in @(
                "--name=User_Bypass_Domains", "--filter-tcp=80,443",
                "--hostlist=..\lists\list-general-user.txt",
                "--ipset-exclude=..\lists\ipset-exclude.txt",
                "--ipset-exclude=..\lists\ipset-exclude-user.txt"
            )) { $outTokens.Add($t) }
            foreach ($t in $dtlsDesync) { $outTokens.Add($t) }
            $outTokens.Add("--new")
        }
        if ($hasUserIp -and $dtlsDesync.Count -gt 0) {
            foreach ($t in @(
                "--name=User_Bypass_IPs", "--filter-tcp=80,443,8443",
                "--ipset=..\lists\ipset-general-user.txt",
                "--hostlist-exclude=..\lists\list-exclude-user.txt",
                "--ipset-exclude=..\lists\ipset-exclude.txt",
                "--ipset-exclude=..\lists\ipset-exclude-user.txt"
            )) { $outTokens.Add($t) }
            foreach ($t in $dtlsDesync) { $outTokens.Add($t) }
            $outTokens.Add("--new")
        }
        foreach ($t in $dtlsAll) { $outTokens.Add($t) }
        $dtlsAll.Clear()
        $dtlsDesync.Clear()
        $inDtls = $false
    }

    foreach ($raw in $lines) {
        $line = $raw.Trim()
        if (-not $started) {
            if ($line -match 'winws2\.exe') { $started = $true }
            continue
        }
        $line = ($line -replace '\s*\^\s*$', '').Trim()
        if (-not $line) { continue }

        if ($skipMode) {
            if ($line -eq "--new") {
                if ($skipMode -eq "emit_new") { $outTokens.Add("--new") }
                $skipMode = ""
                $proto = "tcp"; $curName = ""; $seenExcl.Clear(); $seenImport.Clear()
            }
            continue
        }

        if ($line -eq "%YoutubeWSProfile%") {
            foreach ($t in $ywsProfileTokens) {
                $tOut = $t
                if ($script:Settings.StripIpIdZero -and $tOut -match '^--lua-desync=') {
                    $tOut = ($tOut -replace ':ip_id=zero', '' -replace 'ip_id=zero:', '')
                }
                $outTokens.Add($tOut)
                if ($tOut -like '--name=*') { $profileCount++ }
            }
            $proto = "tcp"; $curName = ""; $seenExcl.Clear(); $seenImport.Clear()
            continue
        }

        # Substitute Flowseal placeholders -> Windows relative paths from bin\ (--chdir)
        $line = $line.Replace("%LISTS%list-exclude.txt", "..\lists\list-exclude-user.txt")
        $line = $line.Replace("%LISTS%", "..\lists\")
        $line = $line.Replace("%BIN%", ".\")
        $line = $line.Replace("%LUA%", "..\lua\")
        $line = $line.Replace("%GameFilterTCP%", $gfTcp)
        $line = $line.Replace("%GameFilterUDP%", $gfUdp)
        $line = $line.Replace("%GameFilter%", $gfTcp)
        $line = $line.Replace("%YoutubeWSOptions%", "")

        $tokens = Split-CmdTokens $line
        foreach ($tok in $tokens) {
            if (-not $tok) { continue }
            if ($tok -match '^--wf-(tcp|udp|l3|raw)') { continue }

            if ($tok -eq "--new") {
                # Strip :ip_id=zero when ISP IP-ID=0 filtering protection is enabled
            if ($script:Settings.StripIpIdZero -and $tok -match '^--lua-desync=') {
                $tok = ($tok -replace ':ip_id=zero', '' -replace 'ip_id=zero:', '')
            }

            if ($inDtls) { & $flushDomainTls }
                $proto = "tcp"; $curName = ""; $seenExcl.Clear(); $seenImport.Clear()
                $outTokens.Add("--new")
                continue
            }

            if ($tok -match '^--lua-init=') {
                if ($seenInit.Add($tok)) { $outTokens.Add($tok) }
                continue
            }

            if ($tok -match '^--import=') {
                if (-not $seenImport.Add($tok)) { continue }
            }

            if ($tok -match '^--filter-udp=' -or $tok -match '^--filter-l7=.*(quic|discord|stun|wireguard|dht)' -or $tok -match '^--payload=.*(quic|discord|stun)') {
                $proto = "udp"
            }
            if ($tok -match '^--filter-tcp=' -or $tok -match '^--filter-l7=.*(tls|http)' -or $tok -match '^--payload=.*(tls_client_hello|http_req)') {
                $proto = "tcp"
            }

            if ($tok -match '^--name=(.+)$') {
                # Strip :ip_id=zero when ISP IP-ID=0 filtering protection is enabled
            if ($script:Settings.StripIpIdZero -and $tok -match '^--lua-desync=') {
                $tok = ($tok -replace ':ip_id=zero', '' -replace 'ip_id=zero:', '')
            }

            if ($inDtls) { & $flushDomainTls }
                $nm = ($Matches[1] -replace '[^A-Za-z0-9_.\-]', '_')
                $curName = $nm

                if ($nm -eq "Googlevideo" -and $ywsProfileTokens.Count -gt 0) {
                    $skipMode = "swallow_new"
                    break
                }

                if ($nm -eq "GameFilter_UDP" -and $script:Settings.GameUdpStrategy -in @("stun_d2", "quic_ttl3")) {
                    $skipMode = "emit_new"
                    $profileCount++
                    $outTokens.Add("--name=GameFilter_UDP")
                    $outTokens.Add("--filter-udp=$gfUdp")
                    if ($script:Settings.IpsetMode -ne "any") {
                        $outTokens.Add("--ipset=..\lists\ipset-all.txt")
                    }
                    $outTokens.Add("--import=i")
                    if ($script:Settings.GameUdpStrategy -eq "quic_ttl3") {
                        $outTokens.Add("--out-range=-n4")
                        $outTokens.Add("--payload=all")
                        $outTokens.Add("--lua-desync=fake:blob=quic_4pda:ip_ttl=3:repeats=4:payload=all")
                        $outTokens.Add("--lua-desync=fake:blob=ACTIVE_GAME:ip_ttl=3:repeats=4:payload=all")
                    } else {
                        $outTokens.Add("--out-range=-d2")
                        $outTokens.Add("--payload=all")
                        $ttlPart = switch ($script:Settings.TtlMode) {
                            "custom"  { ":ip_ttl=$($script:Settings.TtlCustom)" }
                            "autottl" { ":ip_ttl=$($script:Settings.TtlCustom)" }
                            "ttl5"    { ":ip_ttl=5" }
                            default   { ":ip_ttl=5" }
                        }
                        $outTokens.Add("--lua-desync=fake:blob=stun${ttlPart}:repeats=6:payload=all")
                    }
                    break
                }

                if ($nm -eq "Domain_TLS" -and ($hasUserDom -or $hasUserIp)) {
                    $inDtls = $true
                    $profileCount++
                    $dtlsAll.Add("--name=Domain_TLS")
                    continue
                }

                $profileCount++
                $outTokens.Add("--name=$nm")
                if ($nm -in @("Youtube", "Googlevideo", "Discord_Media")) {
                    foreach ($ex in $uExclTokens) {
                        if ($seenExcl.Add($ex)) { $outTokens.Add($ex) }
                    }
                }
                continue
            }

            if ($script:Settings.IpsetMode -eq "any" -and $tok -match '^--ipset=.*ipset-all\.txt$') {
                continue
            }

            # Deduplicate exclude flags within same profile
            if ($tok -in $uExclTokens) {
                if (-not $seenExcl.Add($tok)) { continue }
            }

            # Ensure Youtube hostfakesplit has repeats=4 when ws-hfs/hostfakesplit active
            if ($curName -eq "Youtube" -and $ywsMode -in @("ws-hfs", "hostfakesplit") -and $tok -match '^--lua-desync=hostfakesplit:' -and $tok -notmatch 'repeats=') {
                $tok = "${tok}:repeats=4"
            }

            # Optional TTL injection for fake packets
            if ($tok -match '^--lua-desync=fake:' -and $tok -notmatch 'ip_ttl=' -and $tok -notmatch 'ip_autottl=') {
                switch ($script:Settings.TtlMode) {
                    "ttl5"    { $tok = "${tok}:ip_ttl=5" }
                    "custom"  { $tok = "${tok}:ip_ttl=$($script:Settings.TtlCustom)" }
                    "autottl" {
                        if ($proto -eq "udp") { $tok = "${tok}:ip_ttl=$($script:Settings.TtlCustom)" }
                        else { $tok = "${tok}:ip_autottl=-2,3-20" }
                    }
                }
            }

            # Strip :ip_id=zero when ISP IP-ID=0 filtering protection is enabled
            if ($script:Settings.StripIpIdZero -and $tok -match '^--lua-desync=') {
                $tok = ($tok -replace ':ip_id=zero', '' -replace 'ip_id=zero:', '')
            }

            if ($inDtls) {
                $dtlsAll.Add($tok)
                if ($tok -match '^--(out-range|in-range|payload|lua-desync)=') {
                    $dtlsDesync.Add($tok)
                }
            } else {
                $outTokens.Add($tok)
            }
        }
    }

    if ($inDtls) { & $flushDomainTls }
    while ($outTokens.Count -gt 0 -and $outTokens[$outTokens.Count - 1] -eq "--new") {
        $outTokens.RemoveAt($outTokens.Count - 1)
    }
    if ($profileCount -eq 0) { return $null }

    return ,$outTokens
}

# ==============================================================================
# APPLY STRATEGY (WINDOWS SERVICE OR BACKGROUND WINDOW)
# ==============================================================================
function Start-Winws2Temporary {
    param([string]$StratName)
    $tokens = Convert-BatToWinws2Args -StratName $StratName
    if ($null -eq $tokens -or $tokens.Count -lt 5) { return $false }

    [void](Remove-ForeignZapretInstalls)
    Stop-AllZapret
    Enable-TcpTimestamps

    $argLine = ($tokens | ForEach-Object { Format-Winws2Token $_ }) -join " "
    try {
        $proc = Start-Process -FilePath $script:Winws2Exe -ArgumentList $argLine -WorkingDirectory $script:BinDir -WindowStyle Hidden -PassThru -ErrorAction Stop
        $sw = [Diagnostics.Stopwatch]::StartNew()
        while ($sw.ElapsedMilliseconds -lt 2500) {
            if ($proc.HasExited) { return $false }
            if (Test-Winws2Running) {
                Start-Sleep -Milliseconds 350
                return (-not $proc.HasExited)
            }
            Start-Sleep -Milliseconds 150
        }
        return (Test-Winws2Running)
    } catch { return $false }
}

function Apply-Strategy {
    param([string]$StratName, [switch]$Quiet, [string]$ModeOverride = "")
    if (-not (Assert-Admin "запуска службы zapret2")) { return $false }
    if (-not (Ensure-AssetsPresent)) { return $false }

    $tokens = Convert-BatToWinws2Args -StratName $StratName
    if ($null -eq $tokens -or $tokens.Count -lt 5) {
        if (-not $Quiet) { Write-Host "[!] Ошибка конвертации стратегии '$StratName'." -ForegroundColor Red }
        return $false
    }

    $argLine = ($tokens | ForEach-Object { Format-Winws2Token $_ }) -join " "
    Write-Utf8NoBom -Path $script:ActiveArgsFile -Content ($argLine + "`n")
    [void](Remove-ForeignZapretInstalls -Force -Quiet:$Quiet)
    Enable-TcpTimestamps

    $mode = if ($ModeOverride) { $ModeOverride } else { $script:Settings.RunMode }
    if ($mode -eq "window") {
        if (Start-Winws2Temporary -StratName $StratName) {
            $script:Settings.ActiveStrategy = $StratName
            Save-Settings
            if (-not $Quiet) { Write-Host "[OK] Стратегия '$StratName' запущена в фоновом процессе winws2.exe!" -ForegroundColor Green }
            return $true
        }
        if (-not $Quiet) { Write-Host "[!] winws2.exe не смог запуститься на '$StratName'." -ForegroundColor Red }
        return $false
    }

    # Windows Service installation/reinstallation (autostart)
    Stop-AllZapret -RemoveService

    # Build clean ImagePath: "C:\z2flowPC\bin\winws2.exe" --chdir ...
    $binPath = "`"$($script:Winws2Exe)`" $argLine"
    $scBinArg = $binPath.Replace('"', '\"')
    & sc.exe create $script:SERVICE_NAME binPath= $scBinArg DisplayName= "zapret (z2flowPC)" start= auto *> $null
    & sc.exe description $script:SERVICE_NAME "zapret2 DPI bypass managed by z2flowPC" *> $null

    # Ensure exact ImagePath directly in Registry (immune to sc.exe quote mangling!)
    $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$($script:SERVICE_NAME)"
    if (Test-Path $regPath) {
        Set-ItemProperty -Path $regPath -Name "ImagePath" -Value $binPath -ErrorAction SilentlyContinue
        Set-ItemProperty -Path $regPath -Name "z2flowPC" -Value $StratName -ErrorAction SilentlyContinue
        Set-ItemProperty -Path $regPath -Name "zapret-discord-youtube" -Value ($StratName -replace '\.bat$', '') -ErrorAction SilentlyContinue
    }

    & sc.exe start $script:SERVICE_NAME *> $null
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $ok = $false
    while ($sw.ElapsedMilliseconds -lt 4000) {
        if ((Get-ServiceStateSafe $script:SERVICE_NAME) -eq "RUNNING" -and (Test-Winws2Running)) {
            $ok = $true
            break
        }
        Start-Sleep -Milliseconds 200
    }

    if ($ok) {
        $script:Settings.ActiveStrategy = $StratName
        Save-Settings
        if (-not $Quiet) { Write-Host "[OK] Служба '$($script:SERVICE_NAME)' установлена и запущена со стратегией '$StratName'!" -ForegroundColor Green }
        return $true
    } else {
        if (-not $Quiet) {
            Write-Host "[!] Служба zapret не запустилась на '$StratName'. Включите Debug-лог (п.5 -> п.9) для просмотра причины." -ForegroundColor Red
        }
        return $false
    }
}

function Invoke-SilentReapply {
    Save-Settings
    Apply-IpsetModeFile
    if (-not (Test-IsAdmin)) { return }
    if ($script:Settings.ActiveStrategy -and (Test-Path -LiteralPath (Join-Path $script:StratDir $script:Settings.ActiveStrategy))) {
        if ((Get-ServiceStateSafe $script:SERVICE_NAME) -ne "NOT_INSTALLED" -or (Test-Winws2Running)) {
            [void](Apply-Strategy -StratName $script:Settings.ActiveStrategy -Quiet)
        }
    }
}

# ==============================================================================
# NETWORK TEST ENGINE (CURL + .NET UDP STUN + TCP SYN PROBE)
# ==============================================================================
$script:CurlExe = Join-Path $env:SystemRoot "System32\curl.exe"

function Test-OneUrl {
    param([string]$Url, [int]$MinBytes = 0, [int]$TimeoutSec = 4)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    if (Test-Path -LiteralPath $script:CurlExe) {
        try {
            $psi = New-Object System.Diagnostics.ProcessStartInfo
            $psi.FileName = $script:CurlExe
            $psi.Arguments = "-4 -sS --no-keepalive --ssl-no-revoke -o NUL -w `"%{http_code} %{size_download} %{time_total}`" --connect-timeout 3 --max-time $TimeoutSec `"$Url`""
            $psi.UseShellExecute = $false
            $psi.RedirectStandardOutput = $true
            $psi.RedirectStandardError = $true
            $psi.CreateNoWindow = $true
            $p = [System.Diagnostics.Process]::Start($psi)
            $out = $p.StandardOutput.ReadToEnd()
            [void]$p.WaitForExit(($TimeoutSec + 2) * 1000)
            if (-not $p.HasExited) { try { $p.Kill() } catch {} }
            $parts = @($out.Trim() -split '\s+')
            if ($parts.Count -ge 3) {
                $code = $parts[0]
                $bytes = [int64]($parts[1] -replace '[^0-9]', '')
                $secStr = $parts[2].Replace(',', '.')
                $ms = [int]([double]$secStr * 1000)
                $ok = ($code -ne "000" -and $code -match '^\d{3}$' -and $bytes -ge $MinBytes)
                return [PSCustomObject]@{ Ok = $ok; Code = $code; Bytes = $bytes; Ms = $ms }
            }
        } catch {}
    }
    # Fallback via .NET HttpWebRequest
    try {
        $req = [System.Net.HttpWebRequest]::Create($Url)
        $req.Timeout = $TimeoutSec * 1000
        $req.ReadWriteTimeout = $TimeoutSec * 1000
        $req.UserAgent = "Mozilla/5.0"
        $resp = $req.GetResponse()
        $ms = [int]$sw.ElapsedMilliseconds
        $bytes = 0
        try {
            $st = $resp.GetResponseStream()
            $buf = New-Object byte[] 16384
            while (($r = $st.Read($buf, 0, $buf.Length)) -gt 0) { $bytes += $r }
        } finally { $resp.Close() }
        return [PSCustomObject]@{ Ok = ($bytes -ge $MinBytes); Code = [int]$resp.StatusCode; Bytes = $bytes; Ms = $ms }
    } catch [System.Net.WebException] {
        $ms = [int]$sw.ElapsedMilliseconds
        if ($_.Exception.Response) {
            $code = [int]$_.Exception.Response.StatusCode
            return [PSCustomObject]@{ Ok = ($MinBytes -eq 0); Code = $code; Bytes = 0; Ms = $ms }
        }
        return [PSCustomObject]@{ Ok = $false; Code = "000"; Bytes = 0; Ms = ($TimeoutSec * 1000) }
    } catch {
        return [PSCustomObject]@{ Ok = $false; Code = "000"; Bytes = 0; Ms = ($TimeoutSec * 1000) }
    }
}

function Test-UdpStunSingle {
    param([string]$HostIp, [int]$Port, [int]$TimeoutMs = 1500)
    $udp = $null
    try {
        $udp = New-Object System.Net.Sockets.UdpClient
        $udp.Client.ReceiveTimeout = $TimeoutMs
        $req = [byte[]](0x00,0x01, 0x00,0x00, 0x21,0x12,0xA4,0x42, 1,2,3,4,5,6,7,8,9,10,11,12)
        $sw = [Diagnostics.Stopwatch]::StartNew()
        [void]$udp.Send($req, $req.Length, $HostIp, $Port)
        $ep = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Any, 0)
        $resp = $udp.Receive([ref]$ep)
        $ms = [int]$sw.ElapsedMilliseconds
        if ($resp -and $resp.Length -ge 20) {
            return [PSCustomObject]@{ Ok = $true; Ms = $ms }
        }
    } catch {} finally {
        if ($udp) { $udp.Close() }
    }
    return [PSCustomObject]@{ Ok = $false; Ms = $TimeoutMs }
}

function Test-UdpStunAny {
    $r1 = Test-UdpStunSingle "162.159.207.0" 3478 1500
    if ($r1.Ok) { return $r1 }
    return (Test-UdpStunSingle "74.125.250.129" 19302 1500)
}

function Test-TcpPortConnect {
    param([string]$TargetHost, [int]$Port, [int]$TimeoutMs = 3000)
    $tcp = $null
    try {
        $tcp = New-Object System.Net.Sockets.TcpClient
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $ar = $tcp.BeginConnect($TargetHost, $Port, $null, $null)
        if ($ar.AsyncWaitHandle.WaitOne($TimeoutMs, $false)) {
            $tcp.EndConnect($ar)
            return [PSCustomObject]@{ Ok = $true; Ms = [int]$sw.ElapsedMilliseconds }
        }
    } catch {} finally {
        if ($tcp) { $tcp.Close() }
    }
    return [PSCustomObject]@{ Ok = $false; Ms = $TimeoutMs }
}

# ==============================================================================
# BENCHMARK ENGINE & HYBRID STRATEGY BUILDER (11 TARGETS: +VIDEO +UDP)
# ==============================================================================
$script:BenchGgcHost = ""

function Initialize-BenchGgcHost {
    if ($script:BenchGgcHost) { return $script:BenchGgcHost }
    $ggcs = Get-LiveGgcHosts
    if ($ggcs -and $ggcs.Count -gt 0) {
        $script:BenchGgcHost = $ggcs[0]
    } else {
        $script:BenchGgcHost = "rr1---sn-4g5ednsz.googlevideo.com"
    }
    return $script:BenchGgcHost
}

function Invoke-EvaluateStrategy {
    param([string]$StratName)
    $ok = 0; $totalMs = 0
    $ytOk = 0; $ytMs = 0
    $dcOk = 0; $dcMs = 0
    $wbOk = 0; $wbMs = 0
    $det = New-Object System.Collections.Generic.List[string]
    $ggc = Initialize-BenchGgcHost

    $tests = @(
        @{ Tag="YT";  Grp="yt"; Kind="http"; Url="https://www.youtube.com"; Min=10000 },
        @{ Tag="IMG"; Grp="yt"; Kind="http"; Url="https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg"; Min=1000 },
        @{ Tag="VID"; Grp="yt"; Kind="http"; Url="https://${ggc}/generate_204"; Min=0 },
        @{ Tag="DC";  Grp="dc"; Kind="http"; Url="https://discord.com"; Min=10000 },
        @{ Tag="CDN"; Grp="dc"; Kind="http"; Url="https://cdn.discordapp.com"; Min=0 },
        @{ Tag="FIL"; Grp="dc"; Kind="http"; Url="https://discord-attachments-uploads-prd.storage.googleapis.com"; Min=0 },
        @{ Tag="UDP"; Grp="dc"; Kind="udp";  Url=""; Min=0 },
        @{ Tag="CF";  Grp="wb"; Kind="http"; Url="https://cdnjs.cloudflare.com/ajax/libs/jquery/3.7.1/jquery.min.js"; Min=80000 },
        @{ Tag="PW";  Grp="wb"; Kind="http"; Url="https://portwatch-vi.xyz/"; Min=25000 },
        @{ Tag="EU";  Grp="wb"; Kind="http"; Url="https://fsn1-speed.hetzner.com/"; Min=100 },
        @{ Tag="RU";  Grp="wb"; Kind="http"; Url="https://ya.ru"; Min=0 }
    )

    foreach ($t in $tests) {
        if ($t.Kind -eq "udp") {
            $r = Test-UdpStunAny
            $failPen = 2000
        } else {
            $r = Test-OneUrl -Url $t.Url -MinBytes $t.Min -TimeoutSec 4
            $failPen = 4000
        }
        if ($r.Ok) {
            $ok++; $totalMs += $r.Ms; $det.Add("$($t.Tag)+")
            switch ($t.Grp) {
                "yt" { $ytOk++; $ytMs += $r.Ms }
                "dc" { $dcOk++; $dcMs += $r.Ms }
                "wb" { $wbOk++; $wbMs += $r.Ms }
            }
        } else {
            $totalMs += $failPen; $det.Add("$($t.Tag)-")
            switch ($t.Grp) {
                "yt" { $ytMs += $failPen }
                "dc" { $dcMs += $failPen }
                "wb" { $wbMs += $failPen }
            }
        }
    }

    $sortKey = ($ok * 1000000) - $totalMs
    $color = if ($ok -ge 10) { "Green" } elseif ($ok -ge 7) { "Yellow" } else { "Red" }
    Write-Host ("{0,-34} | " -f $StratName) -NoNewline
    Write-Host ("{0,2} / 11 " -f $ok) -ForegroundColor $color -NoNewline
    Write-Host ("| {0,5}ms | {1}" -f $totalMs, ($det -join " "))

    return [PSCustomObject]@{
        SortKey = $sortKey
        Score   = $ok
        TotalMs = $totalMs
        Strat   = $StratName
        Detail  = ($det -join " ")
        YtOk    = $ytOk; YtMs = $ytMs
        DcOk    = $dcOk; DcMs = $dcMs
        WbOk    = $wbOk; WbMs = $wbMs
        Crashed = $false
    }
}

function Get-QuickBenchList {
    $all = Get-SortedStrategies | Where-Object { $_ -like 'general*' }
    $preferred = @(
        "general (EXP).bat",
        "general (SIMPLE FAKE ALT2).bat",
        "general (SIMPLE FAKE ALT).bat",
        "general (ALT).bat",
        "general (ALT4).bat",
        "general (ALT11).bat",
        "general (FAKE TLS AUTO).bat",
        "general (FAKE TLS AUTO ALT2).bat"
    )
    $list = @($preferred | Where-Object { $all -contains $_ })
    if ($list.Count -eq 0) { $list = @($all | Select-Object -First 8) }
    return ,$list
}

function Extract-BatSection {
    param([string]$BatPath, [string]$SectionName)
    $lines = [System.IO.File]::ReadAllLines($BatPath, $script:UTF8_NOBOM)
    $out = New-Object System.Collections.Generic.List[string]
    $inSec = $false
    $endedWithNew = $false
    $target = "--name=`"$SectionName`""
    foreach ($raw in $lines) {
        $l = ($raw.Trim() -replace '\s*\^\s*$', '').Trim()
        if (-not $l) { continue }
        if (-not $inSec) {
            if ($l -eq $target) {
                $inSec = $true
                $out.Add("$l ^")
            }
            continue
        }
        if ($l -eq "--new") {
            $out.Add("--new ^")
            $endedWithNew = $true
            break
        }
        $out.Add("$l ^")
    }
    if ($inSec -and -not $endedWithNew) {
        $out.Add("--new ^")
    }
    return ,$out
}

function Extract-BatDomainTlsDesync {
    param([string]$BatPath)
    $lines = [System.IO.File]::ReadAllLines($BatPath, $script:UTF8_NOBOM)
    $out = New-Object System.Collections.Generic.List[string]
    $inSec = $false
    foreach ($raw in $lines) {
        $l = ($raw.Trim() -replace '\s*\^\s*$', '').Trim()
        if (-not $l) { continue }
        if (-not $inSec) {
            if ($l -eq '--name="Domain TLS"') { $inSec = $true }
            continue
        }
        if ($l -eq "--new") { break }
        if ($l -match '^--(payload|lua-desync|out-range|in-range)=') {
            $out.Add("$l ^")
        }
    }
    return ,$out
}

function New-HybridBat {
    param([string]$YtStrat, [string]$DcStrat, [string]$WebStrat)
    $ytFile  = Join-Path $script:StratDir $YtStrat
    $dcFile  = Join-Path $script:StratDir $DcStrat
    $webFile = Join-Path $script:StratDir $WebStrat
    if (-not ((Test-Path -LiteralPath $ytFile) -and (Test-Path -LiteralPath $dcFile) -and (Test-Path -LiteralPath $webFile))) {
        return $false
    }

    $shortYt  = ($YtStrat  -replace '^general\s*', '' -replace '\.bat$', '')
    $shortDc  = ($DcStrat  -replace '^general\s*', '' -replace '\.bat$', '')
    $shortWeb = ($WebStrat -replace '^general\s*', '' -replace '\.bat$', '')

    # Collect unique --blob=, --lua-init=, and --ipcache-* globals from all 3 sources
    $seenBlobs = New-Object 'System.Collections.Generic.HashSet[string]'
    $seenInits = New-Object 'System.Collections.Generic.HashSet[string]'
    $seenCache = New-Object 'System.Collections.Generic.HashSet[string]'
    $globals = New-Object System.Collections.Generic.List[string]
    foreach ($f in @($ytFile, $dcFile, $webFile)) {
        foreach ($raw in [System.IO.File]::ReadAllLines($f, $script:UTF8_NOBOM)) {
            $l = ($raw.Trim() -replace '\s*\^\s*$', '').Trim()
            if ($l -match '^--blob=([^:]+):') {
                if ($seenBlobs.Add($Matches[1])) { $globals.Add("$l ^") }
            } elseif ($l -match '^--lua-init=') {
                if ($seenInits.Add($l)) { $globals.Add("$l ^") }
            } elseif ($l -match '^--ipcache-[a-z0-9\-]+') {
                if ($seenCache.Add($l)) { $globals.Add("$l ^") }
            }
        }
    }

    $out = New-Object System.Collections.Generic.List[string]
    $out.Add("@echo off")
    $out.Add(":: Z2FLOW_HYBRID: YT=$shortYt | DC=$shortDc+hyb_ttl4 | CDN=$shortWeb | GAME=quic_ttl3")
    $out.Add('start "zapret: hybrid" /min "%BIN%winws2.exe" --wf-tcp-out=80,443,2053,2083,2087,2096,8443,%GameFilterTCP% --wf-udp-out=443,19294-19344,50000-65535,%GameFilterUDP% %YoutubeWSOptions% ^')
    foreach ($g in $globals) { $out.Add($g) }
    $out.Add("--template=i ^")
    $out.Add('--ipset-exclude="%LISTS%ipset-exclude.txt" --ipset-exclude="%LISTS%ipset-exclude-user.txt" ^')
    $out.Add("--new ^")
    $out.Add("--template=h ^")
    $out.Add('--hostlist-exclude="%LISTS%list-exclude-user.txt" ^')
    $out.Add("--import=i ^")
    $out.Add("--new ^")
    $out.Add("%YoutubeWSProfile% ^")

    # 1. Domain Quic from WEB winner
    foreach ($l in (Extract-BatSection $webFile "Domain Quic")) { $out.Add($l) }

    # 2. Proven low-loss Discord Voice (19294-19344,50000-65535, quic_4pda+ACTIVE_DISCORD+quic_google2 ip_ttl=4)
    foreach ($l in @(
        '--name="Discord Voice" ^',
        '--filter-udp=19294-19344,50000-65535 ^',
        '--out-range=-n4 ^',
        '--payload=all ^',
        '--lua-desync=fake:blob=quic_4pda:ip_ttl=4:repeats=4:payload=all ^',
        '--lua-desync=fake:blob=ACTIVE_DISCORD:ip_ttl=4:repeats=4:payload=all ^',
        '--lua-desync=fake:blob=quic_google2:ip_ttl=4:repeats=2:payload=all ^',
        '--new ^'
    )) { $out.Add($l) }

    # 3. Discord Media from DC winner
    foreach ($l in (Extract-BatSection $dcFile "Discord Media")) { $out.Add($l) }

    # 4. Googlevideo & Youtube from YT winner
    foreach ($l in (Extract-BatSection $ytFile "Googlevideo")) { $out.Add($l) }
    foreach ($l in (Extract-BatSection $ytFile "Youtube"))     { $out.Add($l) }

    # 5. Dedicated Discord TLS (Web + CDN + Gateway + Updates + Status + Attachments)
    $dcTlsLines = Extract-BatDomainTlsDesync $dcFile
    if ($dcTlsLines.Count -eq 0) { $dcTlsLines = Extract-BatDomainTlsDesync $webFile }
    if ($dcTlsLines.Count -gt 0) {
        $out.Add('--name="Discord TLS" ^')
        $out.Add('--filter-tcp=80,443 ^')
        $out.Add('--hostlist-domains=discord.com,discordapp.com,discordapp.net,discord.gg,discord.media,discord.new,discord.gift,discordstatus.com,gateway.discord.gg,updates.discord.com,status.discord.com,discord-attachments-uploads-prd.storage.googleapis.com ^')
        $out.Add('--import=h ^')
        foreach ($l in $dcTlsLines) { $out.Add($l) }
        $out.Add('--new ^')
    }

    # 6. Domain TLS, IP Quic, IP TLS, GameFilter TCP from WEB winner
    foreach ($l in (Extract-BatSection $webFile "Domain TLS"))     { $out.Add($l) }
    foreach ($l in (Extract-BatSection $webFile "IP Quic"))        { $out.Add($l) }
    foreach ($l in (Extract-BatSection $webFile "IP TLS"))         { $out.Add($l) }
    foreach ($l in (Extract-BatSection $webFile "GameFilter TCP")) { $out.Add($l) }

    # 7. Clean GameFilter UDP (quic_4pda + ACTIVE_GAME, ip_ttl=3 -> 0% loss on 4-hop STUN!)
    foreach ($l in @(
        '--name="GameFilter UDP" ^',
        '--filter-udp=%GameFilterUDP% ^',
        '--ipset="%LISTS%ipset-all.txt" ^',
        '--import=i ^',
        '--out-range=-n4 ^',
        '--payload=all ^',
        '--lua-desync=fake:blob=quic_4pda:ip_ttl=3:repeats=4:payload=all ^',
        '--lua-desync=fake:blob=ACTIVE_GAME:ip_ttl=3:repeats=4:payload=all'
    )) { $out.Add($l) }

    $outPath = Join-Path $script:StratDir $script:HYBRID_STRAT_NAME
    Write-Utf8NoBom -Path $outPath -Content (($out -join "`r`n") + "`r`n")
    return (Test-Path -LiteralPath $outPath)
}

function Select-CategoryWinners {
    param([array]$Results)
    $valid = @($Results | Where-Object { -not $_.Crashed -and $_.Strat -notlike 'custom*' })
    if ($valid.Count -eq 0) { return $null }

    $ytWin = $valid | Sort-Object -Descending { $_.YtOk * 100000000L + $_.Score * 150000L - $_.YtMs * 100L } | Select-Object -First 1
    $dcWin = $valid | Sort-Object -Descending { $_.DcOk * 100000000L + $_.Score * 150000L - $_.DcMs * 100L } | Select-Object -First 1
    $wbWin = $valid | Sort-Object -Descending { $_.WbOk * 100000000L + $_.Score * 150000L - $_.WbMs * 100L } | Select-Object -First 1

    return [PSCustomObject]@{
        YtStrat = $ytWin.Strat; YtInfo = "$($ytWin.YtOk)/3, $($ytWin.YtMs) мс, общий $($ytWin.Score)/11"
        DcStrat = $dcWin.Strat; DcInfo = "$($dcWin.DcOk)/4, $($dcWin.DcMs) мс, общий $($dcWin.Score)/11"
        WbStrat = $wbWin.Strat; WbInfo = "$($wbWin.WbOk)/4, $($wbWin.WbMs) мс, общий $($wbWin.Score)/11"
    }
}

function Invoke-BenchBatch {
    param([string[]]$StratList)
    $results = New-Object System.Collections.Generic.List[object]
    $script:BenchGgcHost = ""
    [void](Initialize-BenchGgcHost)
    Write-Host "Цели (11 шт.): YT, IMG, VID(видео), DC, CDN, FIL, UDP(голос/игры), CF-87K, PW, EU, RU" -ForegroundColor Cyan
    Write-Host "  Видеосервер YouTube (VID): $($script:BenchGgcHost)" -ForegroundColor DarkGray
    Write-Host ("{0,-34} | {1,-7} | {2,-7} | {3}" -f "Стратегия", "Итог", "Время", "Детали")
    Write-Host ("-" * 108)

    foreach ($st in $StratList) {
        if (-not (Start-Winws2Temporary -StratName $st)) {
            Write-Host ("{0,-34} | " -f $st) -NoNewline
            Write-Host "CRASH   " -ForegroundColor Red -NoNewline
            Write-Host "|       - | winws2.exe не запустился"
            $results.Add([PSCustomObject]@{ SortKey=-1; Score=0; TotalMs=99999; Strat=$st; Detail="CRASH"; YtOk=0; YtMs=9999; DcOk=0; DcMs=9999; WbOk=0; WbMs=9999; Crashed=$true })
            continue
        }
        $results.Add((Invoke-EvaluateStrategy -StratName $st))
    }
    return ,@($results | Sort-Object -Descending SortKey)
}

function Invoke-AssembleAndTestHybrid {
    param([array]$SortedResults, [switch]$AutoApply)
    $w = Select-CategoryWinners $SortedResults
    if ($null -eq $w) {
        Write-Host "[!] Недостаточно данных для сборки гибридной стратегии." -ForegroundColor Red
        return $false
    }
    $top = $SortedResults | Where-Object { -not $_.Crashed -and $_.Strat -notlike 'custom*' } | Select-Object -First 1

    Write-Host ""
    Write-Host "=== СБОРКА ГИБРИДНОЙ СТРАТЕГИИ: $($script:HYBRID_STRAT_NAME) ===" -ForegroundColor Cyan
    Write-Host ("  • YouTube и видео (YT/IMG/VID): из {0,-32} [{1}]" -f $w.YtStrat, $w.YtInfo) -ForegroundColor Green
    Write-Host ("  • Discord и голос (DC/CDN/UDP): из {0,-32} [{1}]" -f $w.DcStrat, $w.DcInfo) -ForegroundColor Green
    Write-Host ("  • Сайты, CDN >16КБ, EU/Игры:    из {0,-32} [{1}]" -f $w.WbStrat, $w.WbInfo) -ForegroundColor Green
    Write-Host ""

    if (-not (New-HybridBat -YtStrat $w.YtStrat -DcStrat $w.DcStrat -WebStrat $w.WbStrat)) {
        Write-Host "[!] Ошибка генерации $($script:HYBRID_STRAT_NAME)." -ForegroundColor Red
        return $false
    }

    Write-Host "[*] Проверяю собранный гибрид на всех 11 целях (видео + UDP + сайты)..." -ForegroundColor Cyan
    if (-not (Start-Winws2Temporary -StratName $script:HYBRID_STRAT_NAME)) {
        Write-Host "[!] winws2.exe не запустился на гибридной стратегии." -ForegroundColor Red
        return $false
    }
    $hr = Invoke-EvaluateStrategy -StratName $script:HYBRID_STRAT_NAME

    # Self-healing if hybrid regressed below top single strategy
    if ($top -and $hr.Score -lt $top.Score) {
        Write-Host "[*] Усиливаю просевший блок из '$($top.Strat)' ($($hr.Score)/11 -> $($top.Score)/11)..." -ForegroundColor Yellow
        $yt = if ($hr.YtOk -lt 3) { $top.Strat } else { $w.YtStrat }
        $dc = if ($hr.DcOk -lt 4) { $top.Strat } else { $w.DcStrat }
        $wb = if ($hr.WbOk -lt 4) { $top.Strat } else { $w.WbStrat }
        if ((New-HybridBat $yt $dc $wb) -and (Start-Winws2Temporary $script:HYBRID_STRAT_NAME)) {
            $hr = Invoke-EvaluateStrategy -StratName $script:HYBRID_STRAT_NAME
        }
    }

    if ($AutoApply) {
        return (Apply-Strategy -StratName $script:HYBRID_STRAT_NAME)
    }

    Write-Host ""
    $yn = Read-Trimmed "Оставить активной собранную гибридную стратегию ($($hr.Score)/11, $($hr.TotalMs) мс)? [Y/n]: "
    if (Test-IsNo $yn) { return $false }
    return (Apply-Strategy -StratName $script:HYBRID_STRAT_NAME)
}

# ==============================================================================
# GAMES CHECK, GOOGLE CHECK, TARGET PROBE, DIAGNOSTICS
# ==============================================================================
function Invoke-GamesCheck {
    Write-Host "=== ПРОВЕРКА ИГР, EU-УЗЛОВ, ВЫСОКИХ ПОРТОВ И UDP STUN ===" -ForegroundColor Cyan
    Write-Host "  GameFilter: $($script:Settings.GameFilterMode) ($($script:Settings.GameUdpStrategy)) | IPSet: $($script:Settings.IpsetMode) | Стратегия: $(Get-ActiveServiceStrategy)`n" -ForegroundColor DarkGray
    Write-Host ("{0,-44} | {1,-6} | {2}" -f "Игровой узел / Протокол", "Статус", "Отклик / Диагноз")
    Write-Host ("-" * 78)

    $ok = 0; $total = 0
    $targets = @(
        @{ Name="EU Germany #1 (Falkenstein)";       Url="https://fsn1-speed.hetzner.com/"; Min=100 },
        @{ Name="EU Germany #2 (Nuremberg)";         Url="https://nbg1-speed.hetzner.com/"; Min=100 },
        @{ Name="EU Netherlands (Amsterdam)";        Url="https://mirror.nl.leaseweb.net/"; Min=100 },
        @{ Name="EU North (Helsinki / Ping)";        Url="https://europe-north1-5tkroniexa-lz.a.run.app/api/ping"; Min=0 },
        @{ Name="EU Central (Frankfurt / Ping)";     Url="https://europe-west3-5tkroniexa-ey.a.run.app/api/ping"; Min=0 },
        @{ Name="High-Port TLS (:8443 Cloudflare)";  Url="https://www.cloudflare.com:8443/"; Min=0 },
        @{ Name="Cloudflare CDN (87 KB, анти-16КБ)"; Url="https://cdnjs.cloudflare.com/ajax/libs/jquery/3.7.1/jquery.min.js"; Min=80000 }
    )

    foreach ($t in $targets) {
        $total++
        $r = Test-OneUrl -Url $t.Url -MinBytes $t.Min -TimeoutSec 4
        if (-not $r.Ok) { $r = Test-OneUrl -Url $t.Url -MinBytes $t.Min -TimeoutSec 4 }
        Write-Host ("{0,-44} | " -f $t.Name) -NoNewline
        if ($r.Ok) {
            $ok++
            Write-Host "  OK  " -ForegroundColor Green -NoNewline
            Write-Host (" | {0,4} мс" -f $r.Ms)
        } else {
            Write-Host " FAIL " -ForegroundColor Red -NoNewline
            Write-Host " | таймаут"
        }
    }

    # UDP STUN
    $total++
    $stun = Test-UdpStunAny
    Write-Host ("{0,-44} | " -f "UDP STUN (3478/19302 NAT/Voice/P2P)") -NoNewline
    if ($stun.Ok) {
        $ok++
        Write-Host "  OK  " -ForegroundColor Green -NoNewline
        Write-Host (" | {0,4} мс (UDP OK)" -f $stun.Ms)
    } else {
        Write-Host " FAIL " -ForegroundColor Red -NoNewline
        Write-Host " | UDP блок"
    }

    # ICMP EU route
    $total++
    Write-Host ("{0,-44} | " -f "ICMP EU маршрут (88.198.52.17)") -NoNewline
    try {
        $ping = New-Object System.Net.NetworkInformation.Ping
        $pr = $ping.Send("88.198.52.17", 2000)
        if ($pr.Status -eq "Success") {
            $ok++
            Write-Host "  OK  " -ForegroundColor Green -NoNewline
            Write-Host (" | {0,4} мс (ICMP)" -f $pr.RoundtripTime)
        } else {
            Write-Host " FAIL " -ForegroundColor Red -NoNewline
            Write-Host " | нет ICMP"
        }
    } catch {
        Write-Host " FAIL " -ForegroundColor Red -NoNewline
        Write-Host " | нет ICMP"
    }

    Write-Host ""
    $c = if ($ok -eq $total) { "Green" } elseif ($ok -ge 7) { "Yellow" } else { "Red" }
    Write-Host "Итог теста игр: $ok / $total" -ForegroundColor $c
}

function Invoke-GoogleCheck {
    Write-Host "=== ПРОВЕРКА СЕРВИСОВ GOOGLE И *.GOOGLEVIDEO.COM ===" -ForegroundColor Cyan
    Write-Host "  Режим YouTube/Googlevideo: $($script:Settings.YoutubeWsMode) | Стратегия: $(Get-ActiveServiceStrategy)`n" -ForegroundColor DarkGray
    Write-Host ("{0,-44} | {1,-6} | {2}" -f "Сервис / Видеосервер", "Статус", "Отклик")
    Write-Host ("-" * 70)

    $targets = @(
        @{ Name="Google Search (www.google.com)";           Url="https://www.google.com/generate_204" },
        @{ Name="Google Auth (accounts.google.com)";        Url="https://accounts.google.com" },
        @{ Name="Google Play (play.google.com)";            Url="https://play.google.com" },
        @{ Name="Google Static (www.gstatic.com)";          Url="https://www.gstatic.com/generate_204" },
        @{ Name="Google Fonts (fonts.googleapis.com)";      Url="https://fonts.googleapis.com/css?family=Roboto" },
        @{ Name="YouTube Web (www.youtube.com)";            Url="https://www.youtube.com/generate_204" },
        @{ Name="YouTube API (youtubei.googleapis.com)";    Url="https://youtubei.googleapis.com/generate_204" },
        @{ Name="YouTube Images (i.ytimg.com)";             Url="https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg" },
        @{ Name="YouTube Avatars (yt3.ggpht.com)";          Url="https://yt3.ggpht.com" },
        @{ Name="Googlevideo Redirector";                   Url="https://redirector.googlevideo.com/report_mapping" },
        @{ Name="Googlevideo CDN (*.googlevideo.com)";      Url="https://rr1---sn-4g5ednsz.googlevideo.com/generate_204" }
    )
    $ok = 0
    foreach ($t in $targets) {
        $r = Test-OneUrl -Url $t.Url -MinBytes 0 -TimeoutSec 4
        if (-not $r.Ok) { $r = Test-OneUrl -Url $t.Url -MinBytes 0 -TimeoutSec 4 }
        Write-Host ("{0,-44} | " -f $t.Name) -NoNewline
        if ($r.Ok) {
            $ok++
            Write-Host "  OK  " -ForegroundColor Green -NoNewline
            Write-Host (" | {0,4} мс" -f $r.Ms)
        } else {
            Write-Host " FAIL " -ForegroundColor Red -NoNewline
            Write-Host " | таймаут"
        }
    }
    Write-Host ""
    Write-Host "Итог Google / YouTube: $ok / $($targets.Count)" -ForegroundColor $(if ($ok -eq $targets.Count) { "Green" } else { "Yellow" })
}

function Invoke-ProbeTarget {
    param([string]$RawTarget, [switch]$Interactive)
    if (-not $RawTarget) {
        Write-Host "[!] Укажите домен или IP[:порт] для проверки." -ForegroundColor Red
        return
    }
    $clean = ($RawTarget.Trim() -replace '^https?://', '' -replace '/.*$', '')
    $port = 443
    $probeHost = $clean
    if ($clean -match '^([^:]+):(\d+)$') {
        $probeHost = $Matches[1]
        $port = [int]$Matches[2]
    }
    $scheme = if ($port -eq 80) { "http" } else { "https" }
    $probeUrl = "${scheme}://${probeHost}:${port}/"

    Write-Host "=== ПРОБИВ ЦЕЛИ: $probeHost (порт $port) ===" -ForegroundColor Cyan
    try {
        $addrs = [System.Net.Dns]::GetHostAddresses($probeHost) | Where-Object { $_.AddressFamily -eq "InterNetwork" }
        $ip = if ($addrs) { $addrs[0].IPAddressToString } else { "" }
    } catch { $ip = "" }

    if (-not $ip) {
        Write-Host "[!] DNS не смог разрешить '$probeHost'." -ForegroundColor Red
        return
    }
    Write-Host "  IP: $ip | URL: $probeUrl" -ForegroundColor DarkGray
    try {
        $pr = (New-Object System.Net.NetworkInformation.Ping).Send($ip, 2000)
        if ($pr.Status -eq "Success") { Write-Host "  ICMP ping: OK ($($pr.RoundtripTime) мс)`n" -ForegroundColor Green }
        else { Write-Host "  ICMP ping: нет ответа`n" -ForegroundColor DarkGray }
    } catch {}

    $doProbe = {
        $tcp = Test-TcpPortConnect -TargetHost $ip -Port $port -TimeoutMs 3000
        if ($port -in @(80, 443, 8080, 8443, 2053, 2083, 2087, 2096)) {
            $http = Test-OneUrl -Url $probeUrl -MinBytes 0 -TimeoutSec 4
            return [PSCustomObject]@{ Ok=$http.Ok; Tcp=$(if($tcp.Ok){"OK"}else{"FAIL"}); Http=$http.Code; Bytes=$http.Bytes; Ms=$http.Ms }
        }
        return [PSCustomObject]@{ Ok=$tcp.Ok; Tcp=$(if($tcp.Ok){"OK"}else{"FAIL"}); Http="TCP-ONLY"; Bytes=0; Ms=$tcp.Ms }
    }

    if (-not (Test-IsAdmin)) {
        Write-Host "[!] Для переключения режимов zapret2 нужны права Администратора — проверяю только текущий режим:" -ForegroundColor Yellow
        $r = & $doProbe
        Write-Host ("  Текущий режим: TCP={0} | HTTP={1} | {2}B | {3} мс" -f $r.Tcp, $r.Http, $r.Bytes, $r.Ms)
        return
    }

    $savedGf = $script:Settings.GameFilterMode
    $savedGudp = $script:Settings.GameUdpStrategy
    $savedIp = $script:Settings.IpsetMode
    $savedStrat = $script:Settings.ActiveStrategy
    $wasRunning = Test-Winws2Running
    $wasSvc = ((Get-ServiceStateSafe $script:SERVICE_NAME) -eq "RUNNING")
    $testStrat = if ($savedStrat -and (Test-Path -LiteralPath (Join-Path $script:StratDir $savedStrat))) { $savedStrat } else { "general (EXP).bat" }

    Write-Host ("{0,-34} | {1,-5} | {2,-9} | {3,-9} | {4}" -f "Режим проверки", "TCP", "HTTP/TLS", "Размер", "Время")
    Write-Host ("-" * 76)

    $d = $null; $n = $null; $g = $null
    try {
        Stop-AllZapret
        Start-Sleep -Milliseconds 400
        $d = & $doProbe
        Write-Host ("{0,-34} | {1,-5} | {2,-9} | {3,8}B | {4,4} мс" -f "1. Напрямую (без zapret2)", $d.Tcp, $d.Http, $d.Bytes, $d.Ms)

        if (Ensure-AssetsPresent) {
            $script:Settings.GameFilterMode = "disabled"
            $script:Settings.IpsetMode = "any"
            [void](Start-Winws2Temporary -StratName $testStrat)
            $n = & $doProbe
            Write-Host ("{0,-34} | {1,-5} | {2,-9} | {3,8}B | {4,4} мс" -f "2. Обычная (GameFilter=disabled)", $n.Tcp, $n.Http, $n.Bytes, $n.Ms)

            $script:Settings.GameFilterMode = "all"
            $script:Settings.GameUdpStrategy = "quic_ttl3"
            $script:Settings.IpsetMode = "any"
            [void](Start-Winws2Temporary -StratName $testStrat)
            $g = & $doProbe
            Write-Host ("{0,-34} | {1,-5} | {2,-9} | {3,8}B | {4,4} мс" -f "3. Игровая (GameFilter=all+quic)", $g.Tcp, $g.Http, $g.Bytes, $g.Ms)
        }
    } finally {
        $script:Settings.GameFilterMode = $savedGf
        $script:Settings.GameUdpStrategy = $savedGudp
        $script:Settings.IpsetMode = $savedIp
        $script:Settings.ActiveStrategy = $savedStrat
        Save-Settings
        Stop-AllZapret
        if ($wasSvc -and $savedStrat) { [void](Apply-Strategy -StratName $savedStrat -Quiet -ModeOverride "service") }
        elseif ($wasRunning -and $savedStrat) { [void](Start-Winws2Temporary -StratName $savedStrat) }
    }

    Write-Host ""
    $rec = ""
    if ($d.Tcp -eq "FAIL" -and $n -and $n.Tcp -eq "FAIL" -and $g -and $g.Tcp -eq "FAIL") {
        Write-Host "Диагноз: не проходит даже TCP SYN до ${ip}:${port} (блокировка по IP или порт закрыт)." -ForegroundColor Yellow
    } elseif ($g -and $g.Ok -and (-not $n -or -not $n.Ok)) {
        $rec = "game"
        Write-Host "Рекомендация: работает ИГРОВАЯ стратегия (GameFilter=all + quic_ttl3)." -ForegroundColor Green
    } elseif ($n -and $n.Ok -and (-not $g -or -not $g.Ok)) {
        $rec = "normal"
        Write-Host "Рекомендация: работает ОБЫЧНАЯ стратегия (GameFilter=disabled)." -ForegroundColor Green
    } elseif ($d.Ok -and (-not $n -or -not $n.Ok) -and (-not $g -or -not $g.Ok)) {
        $rec = "exclude"
        Write-Host "Рекомендация: напрямую работает, а zapret2 мешает — добавьте '$probeHost' в ИСКЛЮЧЕНИЯ." -ForegroundColor Yellow
    } elseif ($n -and $n.Ok) {
        Write-Host "Рекомендация: адрес успешно доступен в текущих стратегиях." -ForegroundColor Green
    } else {
        Write-Host "Диагноз: ответ не получен ни в одном режиме. Попробуйте другую базовую стратегию." -ForegroundColor Red
    }

    if ($Interactive) {
        Write-Host "`n  Действия:"
        if ($rec -eq "game")   { Write-Host "    1. Включить ИГРОВУЮ стратегию (GameFilter=all, quic_ttl3, IPSet=any)" }
        if ($rec -eq "normal") { Write-Host "    1. Включить ОБЫЧНУЮ стратегию (GameFilter=disabled, IPSet=any)" }
        Write-Host "    2. Добавить '$probeHost' в список ОБХОДА"
        Write-Host "    3. Добавить '$probeHost' в список ИСКЛЮЧЕНИЙ"
        Write-Host "    0. Ничего не менять"
        $act = Read-Trimmed "  Выбор: "
        switch ($act) {
            "1" {
                if ($rec -eq "game") {
                    $script:Settings.GameFilterMode = "all"; $script:Settings.GameUdpStrategy = "quic_ttl3"; $script:Settings.IpsetMode = "any"
                    Invoke-SilentReapply
                    Write-Host "[OK] Игровая стратегия включена." -ForegroundColor Green
                } elseif ($rec -eq "normal") {
                    $script:Settings.GameFilterMode = "disabled"; $script:Settings.IpsetMode = "any"
                    Invoke-SilentReapply
                    Write-Host "[OK] Обычная стратегия включена." -ForegroundColor Green
                }
            }
            "2" { [void](Add-UserBypassEntry $probeHost) }
            "3" { [void](Add-UserExcludeEntry $probeHost) }
        }
    }
}

function Invoke-SystemDiagnostics {
    param([switch]$Interactive)
    Write-Host "=== ПОЛНАЯ ДИАГНОСТИКА ПК И СОВМЕСТИМОСТИ ZAPRET2 ===" -ForegroundColor Cyan
    Write-Host "  Папка установки: $($script:RootDir)`n" -ForegroundColor DarkGray

    # 1. Core files & versions
    $z2Ver = Get-LocalZapret2Version
    Write-Host "1. Ядро zapret2 и служба:" -ForegroundColor White
    if (Test-Zapret2CoreInstalled) {
        Write-Host "   [OK] winws2.exe ($z2Ver), WinDivert64.sys, WinDivert.dll, cygwin1.dll, core Lua" -ForegroundColor Green
    } else {
        Write-Host "   [X] Не хватает файлов ядра zapret2 — выполните обновление ядра (п.7 -> п.1)" -ForegroundColor Red
    }
    Write-Host "   Служба zapret: $(Get-ServiceStateSafe $script:SERVICE_NAME) | Процесс winws2.exe: $(if(Test-Winws2Running){'ЗАПУЩЕН'}else{'НЕ ЗАПУЩЕН'}) | WinDivert: $(Get-ServiceStateSafe 'WinDivert')"

    # 2. Path checks (Cyrillic / OneDrive)
    Write-Host "`n2. Проверка пути и прав:" -ForegroundColor White
    if ($script:RootDir -match '[\u0400-\u04FF]') {
        Write-Host "   [!] В пути есть кириллица ($($script:RootDir)) — рекомендуется C:\z2flowPC" -ForegroundColor Yellow
    } else {
        Write-Host "   [OK] Путь без кириллицы" -ForegroundColor Green
    }
    if ($env:OneDrive -and $script:RootDir.StartsWith($env:OneDrive, [StringComparison]::OrdinalIgnoreCase)) {
        Write-Host "   [X] Установка внутри OneDrive может ломать WinDivert — перенесите в C:\z2flowPC" -ForegroundColor Red
    } else {
        Write-Host "   [OK] Папка вне OneDrive" -ForegroundColor Green
    }

    # 3. BFE & TCP Timestamps
    Write-Host "`n3. Сетевой стек Windows:" -ForegroundColor White
    if ((Get-ServiceStateSafe "BFE") -eq "RUNNING") {
        Write-Host "   [OK] Base Filtering Engine (BFE) работает" -ForegroundColor Green
    } else {
        Write-Host "   [X] Служба BFE не запущена — требуется для работы WinDivert!" -ForegroundColor Red
    }
    $tcpOut = (& netsh interface tcp show global 2>&1) | Out-String
    if ($tcpOut -match 'timestamps\s*:\s*enabled' -or $tcpOut -match 'RFC 1323[^\r\n]*enabled') {
        Write-Host "   [OK] TCP Timestamps (RFC 1323) включены" -ForegroundColor Green
    } else {
        Write-Host "   [!] TCP Timestamps выключены — включаю..." -ForegroundColor Yellow
        Enable-TcpTimestamps
    }

    # 4. System Proxy & Secure DNS (DoH)
    try {
        $inet = Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings" -ErrorAction SilentlyContinue
        if ($inet.ProxyEnable -eq 1) {
            Write-Host "   [!] Включён системный прокси: $($inet.ProxyServer)" -ForegroundColor Yellow
        } else {
            Write-Host "   [OK] Системный прокси выключен" -ForegroundColor Green
        }
    } catch {}

    try {
        $dohCount = @(Get-ChildItem -Recurse -Path "HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\InterfaceSpecificParameters\" -ErrorAction SilentlyContinue |
            Get-ItemProperty -ErrorAction SilentlyContinue | Where-Object { $_.PSObject.Properties["DohFlags"] -and $_.DohFlags -gt 0 }).Count
        if ($dohCount -gt 0) {
            Write-Host "   [OK] Зашифрованный DNS (DoH) в Windows настроен" -ForegroundColor Green
        } else {
            Write-Host "   [i] DoH на уровне Windows не обнаружен (убедитесь, что Secure DNS включён в браузере)" -ForegroundColor Yellow
        }
    } catch {}

    # 5. hosts file check
    $hostsPath = Join-Path $env:SystemRoot "System32\drivers\etc\hosts"
    if (Test-Path -LiteralPath $hostsPath) {
        $hTxt = Read-TextSafe $hostsPath
        if ($hTxt -match '(?m)^\s*[^#].*(youtube\.com|youtu\.be)') {
            Write-Host "   [!] В файле hosts найдены записи для youtube.com/youtu.be — они могут мешать!" -ForegroundColor Yellow
        } else {
            Write-Host "   [OK] Файл hosts не конфликтует с YouTube" -ForegroundColor Green
        }
    }

    # 6. Conflicting services, startup entries, scheduled tasks & software
    Write-Host "`n4. Проверка конфликтующих сборок zapret, служб и ПО:" -ForegroundColor White
    $allSvcs = @(Get-Service -ErrorAction SilentlyContinue)
    $foreignItems = Find-ForeignZapretItems
    if ($foreignItems.Count -gt 0) {
        Write-Host "   [X] Найдены сторонние сборки zapret / GoodbyeDPI ($($foreignItems.Count) шт.):" -ForegroundColor Red
        foreach ($fi in $foreignItems) {
            Write-Host ("       • [{0}] {1} ({2})" -f $fi.Kind, $fi.Name, $fi.Detail) -ForegroundColor Yellow
        }
        if ($Interactive -and (Test-IsAdmin)) {
            $yn = Read-Trimmed "   Закрыть их и удалить из автозапуска сейчас? [Y/n]: "
            if (-not (Test-IsNo $yn)) {
                [void](Remove-ForeignZapretInstalls -Force)
                Write-Host "   [OK] Сторонние сборки отключены и удалены из автозапуска." -ForegroundColor Green
            }
        }
    } else {
        Write-Host "   [OK] Сторонних сборок zapret / GoodbyeDPI в процессах и автозапуске нет" -ForegroundColor Green
    }

    foreach ($chk in @(
        @{ Label="AdGuard";  Found=($null -ne (Get-Process -Name "AdguardSvc" -ErrorAction SilentlyContinue)) },
        @{ Label="Killer Network"; Found=(@($allSvcs | Where-Object { $_.Name -match 'Killer' -or $_.DisplayName -match 'Killer' }).Count -gt 0) },
        @{ Label="Intel Connectivity"; Found=(@($allSvcs | Where-Object { $_.DisplayName -match 'Intel.*Connectivity.*Network' }).Count -gt 0) },
        @{ Label="Check Point"; Found=(@($allSvcs | Where-Object { $_.Name -in @("TracSrvWrapper","EPWD") }).Count -gt 0) },
        @{ Label="SmartByte"; Found=(@($allSvcs | Where-Object { $_.Name -match 'SmartByte' -or $_.DisplayName -match 'SmartByte' }).Count -gt 0) }
    )) {
        if ($chk.Found) {
            Write-Host "   [!] Обнаружен возможный конфликт: $($chk.Label)" -ForegroundColor Yellow
        }
    }

    $vpns = @($allSvcs | Where-Object { ($_.Name -match 'VPN|HappService' -or $_.DisplayName -match 'VPN') -and $_.Status -eq 'Running' })
    if ($vpns.Count -gt 0) {
        Write-Host ("   [!] Запущены VPN-службы: " + (($vpns | ForEach-Object { $_.Name }) -join ", ")) -ForegroundColor Yellow
    }

    # Stale WinDivert lock check
    if (-not (Test-Winws2Running) -and (Get-ServiceStateSafe "WinDivert") -in @("RUNNING", "STOP_PENDING")) {
        Write-Host "   [!] winws2.exe не запущен, но драйвер WinDivert завис в памяти!" -ForegroundColor Yellow
        if ($Interactive -and (Test-IsAdmin)) {
            Stop-AllZapret -RemoveDriver
            Write-Host "   [OK] Драйвер WinDivert очищен." -ForegroundColor Green
        }
    }

    # Optional Discord cache cleaner (interactive)
    if ($Interactive) {
        Write-Host ""
        $ynDc = Read-Trimmed "Очистить кэш Discord (Stable/PTB/Canary) при проблемах с медиа? [y/N]: "
        if (Test-IsYes $ynDc) {
            foreach ($dc in @(
                @{ Proc="Discord";            Dir=(Join-Path $env:APPDATA "discord") },
                @{ Proc="DiscordPTB";         Dir=(Join-Path $env:APPDATA "discordptb") },
                @{ Proc="DiscordCanary";      Dir=(Join-Path $env:APPDATA "discordcanary") }
            )) {
                if (Test-Path -LiteralPath $dc.Dir) {
                    Get-Process -Name $dc.Proc -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
                    Start-Sleep -Milliseconds 300
                    foreach ($sub in @("Cache", "Code Cache", "GPUCache")) {
                        $p = Join-Path $dc.Dir $sub
                        if (Test-Path -LiteralPath $p) {
                            Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue
                        }
                    }
                    Write-Host "   [OK] Кэш очищен: $($dc.Dir)" -ForegroundColor Green
                }
            }
        }
    }
}

# ==============================================================================
# AUTO-DETECT ISP DPI FLAGS (:ip_id=zero AND wssize) BEFORE STRIPPING
# ==============================================================================
function Test-DpiFlag4Targets {
    param([string]$GgcHost)
    $ok = 0; $vidOk = $false; $ms = 0
    $det = New-Object System.Collections.Generic.List[string]
    $checks = @(
        @{ Tag="YT";  Url="https://www.youtube.com"; Min=10000; IsVid=$false },
        @{ Tag="VID"; Url="https://${GgcHost}/generate_204"; Min=0; IsVid=$true },
        @{ Tag="DC";  Url="https://discord.com"; Min=10000; IsVid=$false },
        @{ Tag="PW";  Url="https://portwatch-vi.xyz/"; Min=25000; IsVid=$false }
    )
    foreach ($c in $checks) {
        $r = Test-OneUrl -Url $c.Url -MinBytes $c.Min -TimeoutSec 4
        if ($r.Ok) {
            $ok++; $ms += $r.Ms; $det.Add("$($c.Tag)+")
            if ($c.IsVid) { $vidOk = $true }
        } else {
            $ms += 4000; $det.Add("$($c.Tag)-")
        }
    }
    return [PSCustomObject]@{ Ok = $ok; VidOk = $vidOk; Ms = $ms; Detail = ($det -join " ") }
}

function Invoke-ProbeDpiFlags {
    param([switch]$NoClear)
    if (-not $NoClear) { Clear-ScreenSafe }
    if (-not (Assert-Admin "проверки флагов провайдера")) { return $false }
    if (-not (Ensure-AssetsPresent)) { return $false }

    $baseStrat = $script:Settings.ActiveStrategy
    if (-not $baseStrat -or -not (Test-Path -LiteralPath (Join-Path $script:StratDir $baseStrat))) {
        $expPath = Join-Path $script:StratDir "general (EXP).bat"
        if (Test-Path -LiteralPath $expPath) { $baseStrat = "general (EXP).bat" }
        else { $baseStrat = @(Get-SortedStrategies | Where-Object { $_ -like 'general*' }) | Select-Object -First 1 }
    }
    if (-not $baseStrat) {
        Write-Host "[!] Нет стратегий для проверки флагов." -ForegroundColor Red
        return $false
    }

    $origYt = $script:Settings.YoutubeWsMode
    $script:BenchGgcHost = ""
    $ggc = Initialize-BenchGgcHost

    Write-Host "=== АВТОПРОВЕРКА ФЛАГОВ ПРОВАЙДЕРА (:ip_id=zero И wssize) ===" -ForegroundColor Cyan
    Write-Host "  Базовая стратегия: $baseStrat | Видеосервер: $ggc`n" -ForegroundColor DarkGray

    # Variant A: WITH :ip_id=zero
    $script:Settings.StripIpIdZero = $false
    $script:Settings.YoutubeWsMode = "multisplit-ipid"
    $withRes = [PSCustomObject]@{ Ok = 0; VidOk = $false; Ms = 16000; Detail = "ERR" }
    if (Start-Winws2Temporary -StratName $baseStrat) {
        $withRes = Test-DpiFlag4Targets -GgcHost $ggc
    }
    Write-Host ("  1) С флагом :ip_id=zero:     {0}/4 ({1,5}ms)  [{2}]" -f $withRes.Ok, $withRes.Ms, $withRes.Detail)

    # Variant B: WITHOUT :ip_id=zero
    $script:Settings.StripIpIdZero = $true
    $script:Settings.YoutubeWsMode = "multisplit"
    $withoutRes = [PSCustomObject]@{ Ok = 0; VidOk = $false; Ms = 16000; Detail = "ERR" }
    if (Start-Winws2Temporary -StratName $baseStrat) {
        $withoutRes = Test-DpiFlag4Targets -GgcHost $ggc
    }
    Write-Host ("  2) Без флага :ip_id=zero:    {0}/4 ({1,5}ms)  [{2}]" -f $withoutRes.Ok, $withoutRes.Ms, $withoutRes.Detail)

    if ($withoutRes.Ok -gt $withRes.Ok -or ($withoutRes.VidOk -and -not $withRes.VidOk)) {
        $script:Settings.StripIpIdZero = $true
        Write-Host "`n  [!] Вывод: провайдер РЕЖЕТ пакеты с :ip_id=zero -> автообрезка :ip_id=zero ВКЛЮЧЕНА." -ForegroundColor Yellow
    } else {
        $script:Settings.StripIpIdZero = $false
        Write-Host "`n  [OK] Вывод: провайдер ПРОПУСКАЕТ :ip_id=zero нормально -> оставляем оригинальные флаги (обрезка ВЫКЛ)." -ForegroundColor Green
    }

    # Variant C: Check wssize (ws-hfs) vs clean multisplit/multidisorder on YouTube + Video GGC
    $wsOk = 0; $wsVid = $false; $wsMs = 0
    $script:Settings.YoutubeWsMode = "ws-hfs"
    if (Start-Winws2Temporary -StratName $baseStrat) {
        $ry = Test-OneUrl -Url "https://www.youtube.com" -MinBytes 10000 -TimeoutSec 4
        if ($ry.Ok) { $wsOk++; $wsMs += $ry.Ms } else { $wsMs += 4000 }
        $rv = Test-OneUrl -Url "https://${ggc}/generate_204" -MinBytes 0 -TimeoutSec 4
        if ($rv.Ok) { $wsOk++; $wsVid = $true; $wsMs += $rv.Ms } else { $wsMs += 4000 }
    }

    $chosenYt = "multisplit"
    if ($withoutRes.VidOk) {
        $chosenYt = "multisplit"
        if (-not $wsVid) {
            Write-Host "  [!] Сжатие окна wssize на видео YouTube: РЕЖЕТСЯ ($wsOk/2) -> выбран чистый профиль 'multisplit'." -ForegroundColor Yellow
        } else {
            Write-Host "  [OK] Сжатие окна wssize: работает ($wsOk/2, ${wsMs} мс), но чистый 'multisplit' быстрее и универсальнее — выбран 'multisplit'." -ForegroundColor Green
        }
    } elseif ($wsVid) {
        $chosenYt = "ws-hfs"
        Write-Host "  [OK] На вашем провайдере видео YouTube лучше идёт через 'ws-hfs' ($wsOk/2, ${wsMs} мс) -> выбран 'ws-hfs'." -ForegroundColor Green
    } else {
        $script:Settings.YoutubeWsMode = "multidisorder"
        if (Start-Winws2Temporary -StratName $baseStrat) {
            $rmd = Test-OneUrl -Url "https://${ggc}/generate_204" -MinBytes 0 -TimeoutSec 4
            if ($rmd.Ok) {
                $chosenYt = "multidisorder"
                Write-Host "  [OK] Видеосервер YouTube ответил на 'multidisorder' -> выбран 'multidisorder'." -ForegroundColor Green
            } else {
                $chosenYt = if ($origYt -and $origYt -ne "multisplit-ipid") { $origYt } else { "multisplit" }
                Write-Host "  [!] Видеосервер не ответил ни на один базовый профиль — оставлен '$chosenYt'." -ForegroundColor Yellow
            }
        }
    }

    $script:Settings.YoutubeWsMode = $chosenYt
    Save-Settings
    if (-not $NoClear) {
        [void](Apply-Strategy -StratName $baseStrat -Quiet)
    }
    return $true
}

# ==============================================================================
# AUTO-CHECK & AUTO-FIX STEAM (11 DOMAINS: AUTO BYPASS / EXCLUDE SWITCHING)
# ==============================================================================
$script:LastSteamOk  = 0
$script:LastSteamTot = 11

function Get-SteamDomainMode {
    param([string]$Domain)
    $bList = Get-RealListEntries -FilePath $script:UserHostsFile -Placeholder "domain.example.abc"
    if ($bList -contains $Domain) { return "BYPASS" }
    if (Find-ParentExcludeHit $Domain) { return "EXCLUDE" }
    return "BYPASS(IP)"
}

function Set-SteamDomainModeSilent {
    param([string]$Domain, [string]$Mode)
    Ensure-UserLists
    if ($Mode -eq "BYPASS") {
        [void](Remove-ExactFromList -FilePath $script:UserHostsExclFile -Val $Domain)
        $cur = Get-RealListEntries -FilePath $script:UserHostsFile -Placeholder "domain.example.abc"
        if (-not ($cur -contains $Domain)) {
            $txt = Read-TextSafe $script:UserHostsFile
            if ($txt -and -not $txt.EndsWith("`n")) { $txt += "`n" }
            Write-Utf8NoBom -Path $script:UserHostsFile -Content ($txt + $Domain + "`n")
        }
    } elseif ($Mode -eq "EXCLUDE") {
        [void](Remove-ExactFromList -FilePath $script:UserHostsFile -Val $Domain)
        if (-not (Find-ParentExcludeHit $Domain)) {
            $txt = Read-TextSafe $script:UserHostsExclFile
            if ($txt -and -not $txt.EndsWith("`n")) { $txt += "`n" }
            Write-Utf8NoBom -Path $script:UserHostsExclFile -Content ($txt + $Domain + "`n")
        }
    } else {
        # Restore BYPASS(IP): remove exact entries from both lists
        [void](Remove-ExactFromList -FilePath $script:UserHostsFile -Val $Domain)
        [void](Remove-ExactFromList -FilePath $script:UserHostsExclFile -Val $Domain)
    }
}

function Test-SteamTargetWithRetry {
    param([string]$Url, [int]$MinBytes)
    $r = Test-OneUrl -Url $Url -MinBytes $MinBytes -TimeoutSec 4
    if ($r.Ok) { return $r }
    Start-Sleep -Milliseconds 600
    return (Test-OneUrl -Url $Url -MinBytes $MinBytes -TimeoutSec 4)
}

function Test-SteamTargetStable {
    param([string]$Url, [int]$MinBytes)
    $r1 = Test-OneUrl -Url $Url -MinBytes $MinBytes -TimeoutSec 4
    if (-not $r1.Ok) { return $r1 }
    $r2 = Test-OneUrl -Url $Url -MinBytes $MinBytes -TimeoutSec 4
    if (-not $r2.Ok) { return $r2 }
    return [PSCustomObject]@{ Ok = $true; Ms = [int](($r1.Ms + $r2.Ms) / 2) }
}

function Invoke-FixSteam {
    param([switch]$NoClear)
    if (-not $NoClear) { Clear-ScreenSafe }
    Ensure-UserLists

    Write-Host "=== ПРОВЕРКА И АВТОПОЧИНКА STEAM (МАГАЗИН, ПРОФИЛИ, КАРТИНКИ, CDN) ===" -ForegroundColor Cyan
    Write-Host "  Стратегия: $(Get-ActiveServiceStrategy)`n" -ForegroundColor DarkGray
    Write-Host ("{0,-34} | {1,-10} | {2,-6} | {3}" -f "Домен Steam", "Режим", "Статус", "Отклик / Раздел")
    Write-Host ("-" * 82)

    $steamTargets = @(
        @{ Dom="store.steampowered.com";           Min=20000; Lbl="Магазин";           Url="https://store.steampowered.com/about/" },
        @{ Dom="steamcommunity.com";               Min=18000; Lbl="Сообщество/Профили";Url="https://steamcommunity.com/" },
        @{ Dom="api.steampowered.com";             Min=20;    Lbl="Steam API";         Url="https://api.steampowered.com/ISteamWebAPIUtil/GetServerInfo/v1/" },
        @{ Dom="login.steampowered.com";           Min=0;     Lbl="Авторизация";       Url="https://login.steampowered.com/" },
        @{ Dom="cdn.cloudflare.steamstatic.com";   Min=18000; Lbl="Cloudflare CDN";    Url="https://cdn.cloudflare.steamstatic.com/steam/apps/730/header.jpg" },
        @{ Dom="shared.fastly.steamstatic.com";    Min=18000; Lbl="Обложки Fastly";    Url="https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/730/header.jpg" },
        @{ Dom="avatars.fastly.steamstatic.com";   Min=1000;  Lbl="Аватары Fastly";    Url="https://avatars.fastly.steamstatic.com/fef49e7fa7e1997310d705b2a6158ff8dc1cdfeb_full.jpg" },
        @{ Dom="community.fastly.steamstatic.com"; Min=18000; Lbl="CSS/JS Сообщества"; Url="https://community.fastly.steamstatic.com/public/shared/css/shared_global.css" },
        @{ Dom="store.fastly.steamstatic.com";     Min=18000; Lbl="CSS/JS Магазина";   Url="https://store.fastly.steamstatic.com/public/shared/css/shared_global.css" },
        @{ Dom="steamcdn-a.akamaihd.net";          Min=18000; Lbl="Akamai CDN";        Url="https://steamcdn-a.akamaihd.net/steam/apps/730/header.jpg" },
        @{ Dom="images.steamusercontent.com";      Min=0;     Lbl="Мастерская/Скрины"; Url="https://images.steamusercontent.com/" }
    )

    $okCnt = 0
    $flips = New-Object System.Collections.Generic.List[object]

    foreach ($t in $steamTargets) {
        $curMode = Get-SteamDomainMode $t.Dom
        $r = Test-SteamTargetWithRetry -Url $t.Url -MinBytes $t.Min
        Write-Host ("{0,-34} | {1,-10} | " -f $t.Dom, $curMode) -NoNewline
        if ($r.Ok) {
            $okCnt++
            Write-Host "OK    " -ForegroundColor Green -NoNewline
            Write-Host (" | {0,4} мс ({1})" -f $r.Ms, $t.Lbl)
        } else {
            Write-Host "FAIL  " -ForegroundColor Red -NoNewline
            Write-Host (" | таймаут ({0})" -f $t.Lbl)
            $flips.Add([PSCustomObject]@{ Dom=$t.Dom; OldMode=$curMode; OldOk=$false; OldMs=4000; Min=$t.Min; Url=$t.Url })
        }
    }

    $script:LastSteamOk  = $okCnt
    $script:LastSteamTot = $steamTargets.Count

    if ($flips.Count -eq 0) {
        Write-Host "`n[OK] Steam полностью исправен ($okCnt/$($steamTargets.Count) доменов работают) — правки не требуются!" -ForegroundColor Green
        return $true
    }

    if (-not (Test-IsAdmin)) {
        Write-Host "`n[!] Найдены неработающие домены Steam, но для перезапуска службы нужны права Администратора." -ForegroundColor Yellow
        return $false
    }

    Write-Host "`n[*] Найдено неработающих доменов Steam ($($flips.Count)) — проверяю переключение (ОБХОД <-> ИСКЛЮЧЕНИЯ)..." -ForegroundColor Cyan
    foreach ($f in $flips) {
        $newMode = if ($f.OldMode -eq "EXCLUDE") { "BYPASS" } else { "EXCLUDE" }
        Set-SteamDomainModeSilent -Domain $f.Dom -Mode $newMode
    }
    Invoke-SilentReapply
    Start-Sleep -Seconds 2

    $needRollback = $false
    $fixedCnt = 0
    foreach ($f in $flips) {
        $newMode = if ($f.OldMode -eq "EXCLUDE") { "BYPASS" } else { "EXCLUDE" }
        $r2 = Test-SteamTargetStable -Url $f.Url -MinBytes $f.Min
        if ($r2.Ok) {
            $okCnt++
            $fixedCnt++
            Write-Host ("  [+] {0}: {1} -> {2} (OK x2, {3} мс)" -f $f.Dom, $f.OldMode, $newMode, $r2.Ms) -ForegroundColor Green
        } else {
            Set-SteamDomainModeSilent -Domain $f.Dom -Mode $f.OldMode
            $needRollback = $true
            Write-Host ("  [-] {0}: переключение в {1} не помогло — возвращён в {2}" -f $f.Dom, $newMode, $f.OldMode) -ForegroundColor Yellow
        }
    }

    if ($needRollback) { Invoke-SilentReapply }

    $script:LastSteamOk  = $okCnt
    $script:LastSteamTot = $steamTargets.Count

    if ($okCnt -eq $steamTargets.Count) {
        Write-Host "`n[OK] Steam починен! Доступно $okCnt/$($steamTargets.Count) доменов (изменено правил: $fixedCnt)." -ForegroundColor Green
        return $true
    } else {
        Write-Host "`n[!] Steam: доступно $okCnt/$($steamTargets.Count) доменов (изменено правил: $fixedCnt). Для оставшихся попробуйте сменить стратегию." -ForegroundColor Yellow
        return $false
    }
}

# ==============================================================================
# AUTO SETUP (ONE-CLICK: INSTALL + FLAGS PROBE + HYBRID + YT/VIDEO + DISCORD + STEAM)
# ==============================================================================
function Invoke-AutoSetup {
    Clear-ScreenSafe
    if (-not (Assert-Admin "автоматической настройки")) { return }
    Write-Host "=== АВТОНАСТРОЙКА Z2FLOWPC В 1 КЛИК (ГИБРИД + YOUTUBE + DISCORD + STEAM) ===`n" -ForegroundColor Cyan
    [void](Remove-ForeignZapretInstalls -Force)

    Write-Host "[1/6] Проверяю и обновляю ядро zapret2 (bol-van/zapret2)..." -ForegroundColor Cyan
    $localZ2 = Get-LocalZapret2Version
    $latestZ2 = Get-LatestZapret2Version
    if (-not (Test-Zapret2CoreInstalled) -or ($latestZ2 -and (Compare-SemVer $localZ2 $latestZ2) -gt 0)) {
        if (-not (Update-Zapret2Core)) { return }
    } else {
        Write-Host "  [OK] Ядро zapret2 актуально ($localZ2)." -ForegroundColor Green
    }

    Write-Host "`n[2/6] Синхронизирую Flowseal и включаю оптимальные параметры (TCP Timestamps, Game=all, IP=any)..." -ForegroundColor Cyan
    if (-not (Update-FlowsealAssets)) { return }
    Enable-TcpTimestamps
    $script:Settings.IpsetMode = "any"
    $script:Settings.GameFilterMode = "all"
    $script:Settings.GameUdpStrategy = "flowseal"
    Save-Settings
    Apply-IpsetModeFile

    Write-Host "`n[3/6] Проверяю флаги вашего провайдера (:ip_id=zero и wssize) перед тестом стратегий..." -ForegroundColor Cyan
    [void](Invoke-ProbeDpiFlags -NoClear)

    Write-Host "`n[4/6] Тестирую стратегии (11 целей: YouTube + видео + Discord + UDP + сайты) и собираю ГИБРИД..." -ForegroundColor Cyan
    $quick = Get-QuickBenchList
    $sorted = Invoke-BenchBatch -StratList $quick
    $best = $sorted | Select-Object -First 1

    if ($best -and $best.Score -lt 10) {
        Write-Host "`n[*] В быстром наборе лучший результат $($best.Score)/11 — проверяю остальные стратегии..." -ForegroundColor Yellow
        $rest = @(Get-SortedStrategies | Where-Object { $_ -like 'general*' -and ($quick -notcontains $_) })
        if ($rest.Count -gt 0) {
            $more = Invoke-BenchBatch -StratList $rest
            $sorted = @($sorted + $more | Sort-Object -Descending SortKey)
            $best = $sorted | Select-Object -First 1
        }
    }

    $chosen = if ($best) { $best.Strat } else { "general (EXP).bat" }
    $chosenScore = if ($best) { $best.Score } else { 0 }
    $chosenMs = if ($best) { $best.TotalMs } else { 0 }

    # ALWAYS build Hybrid strategy from category winners + enhanced Discord Voice (hyb_ttl4) + Game UDP!
    $w = Select-CategoryWinners $sorted
    if ($w) {
        Write-Host "`n[*] Собираю вашу гибридную стратегию $($script:HYBRID_STRAT_NAME) из лучших блоков..." -ForegroundColor Cyan
        Write-Host "    • YouTube + видео: $($w.YtStrat) ($($w.YtInfo))"
        Write-Host "    • Discord + голос: $($w.DcStrat) ($($w.DcInfo))"
        Write-Host "    • Сайты / CDN / Игры: $($w.WbStrat) ($($w.WbInfo))"
        if ((New-HybridBat $w.YtStrat $w.DcStrat $w.WbStrat) -and (Start-Winws2Temporary $script:HYBRID_STRAT_NAME)) {
            $hr = Invoke-EvaluateStrategy -StratName $script:HYBRID_STRAT_NAME
            if ($best -and $hr.Score -lt $best.Score) {
                $rYt = if ($hr.YtOk -lt 3) { $best.Strat } else { $w.YtStrat }
                $rDc = if ($hr.DcOk -lt 4) { $best.Strat } else { $w.DcStrat }
                $rWb = if ($hr.WbOk -lt 4) { $best.Strat } else { $w.WbStrat }
                if ((New-HybridBat $rYt $rDc $rWb) -and (Start-Winws2Temporary $script:HYBRID_STRAT_NAME)) {
                    $hr = Invoke-EvaluateStrategy -StratName $script:HYBRID_STRAT_NAME
                }
            }
            if ($hr.Score -ge $chosenScore) {
                $chosen = $script:HYBRID_STRAT_NAME
                $chosenScore = $hr.Score
                $chosenMs = $hr.TotalMs
            }
        }
    }

    if (-not (Apply-Strategy -StratName $chosen -Quiet)) {
        Write-Host "[!] Ошибка запуска выбранной стратегии '$chosen'." -ForegroundColor Red
        return
    }

    Write-Host "`n[5/6] Финальная проверка YouTube + видеосерверов (*.googlevideo.com) и Discord + UDP..." -ForegroundColor Cyan
    $dcOk = 0
    if ((Test-OneUrl "https://discord.com" 10000 4).Ok) { $dcOk++ }
    if ((Test-OneUrl "https://cdn.discordapp.com" 0 4).Ok) { $dcOk++ }
    if ((Test-OneUrl "https://discord-attachments-uploads-prd.storage.googleapis.com" 0 4).Ok) { $dcOk++ }
    if ((Test-UdpStunAny).Ok) { $dcOk++ }
    Write-Host "  Discord (Web/CDN/Файлы/Голос UDP): $dcOk/4"
    if ($dcOk -lt 4) {
        if (Invoke-FixDiscord -NoClear) { $dcOk = 4 }
    }

    $ggcs = Get-LiveGgcHosts
    $ytTargets = @("www.youtube.com", "youtubei.googleapis.com", "i.ytimg.com") + @($ggcs)
    $ytOk = 0
    foreach ($h in $ytTargets) {
        if ((Test-OneUrl "https://${h}/generate_204" 0 4).Ok) { $ytOk++ }
    }
    Write-Host "  YouTube + видео (*.googlevideo.com): $ytOk/$($ytTargets.Count) (режим: $($script:Settings.YoutubeWsMode))"
    if ($ytOk -lt $ytTargets.Count) {
        if (Invoke-FixYoutube -NoClear) { $ytOk = $ytTargets.Count }
    }

    Write-Host "`n[6/6] Финальная проверка и автопочинка Steam (11 доменов)..." -ForegroundColor Cyan
    [void](Invoke-FixSteam -NoClear)

    Write-Host "`n=== АВТОНАСТРОЙКА ЗАВЕРШЕНА ===" -ForegroundColor Green
    Write-Host "  zapret2:    $(Get-LocalZapret2Version)"
    Write-Host "  Стратегия:  $(Get-ActiveServiceStrategy) ($chosenScore/11, ${chosenMs} мс)"
    Write-Host "  Флаги ТСПУ: Без :ip_id=zero=$(if($script:Settings.StripIpIdZero){'ВКЛ'}else{'ВЫКЛ'}) | Видео YouTube=$($script:Settings.YoutubeWsMode)"
    Write-Host "  Проверки:   YouTube+видео=$ytOk/$($ytTargets.Count) | Discord+UDP=$dcOk/4 | Steam=$($script:LastSteamOk)/$($script:LastSteamTot)"
}

# ==============================================================================
# MENUS (6 COMPACT SECTIONS — IDENTICAL TO OPENWRT Z2FLOW)
# ==============================================================================
function Show-MenuSelectStrategy {
    while ($true) {
        Clear-ScreenSafe
        if (-not (Ensure-AssetsPresent)) { Wait-Enter; return }
        $strats = Get-SortedStrategies
        $cur = $script:Settings.ActiveStrategy

        Write-Host "=== УПРАВЛЕНИЕ СЛУЖБОЙ И ВЫБОР СТРАТЕГИИ ===" -ForegroundColor Cyan
        Write-Host "  Режим запуска: $($script:Settings.RunMode) | Служба: $(Get-ServiceStateSafe $script:SERVICE_NAME) | winws2.exe: $(if(Test-Winws2Running){'ЗАПУЩЕН'}else{'ОСТАНОВЛЕН'})`n" -ForegroundColor DarkGray

        for ($i = 0; $i -lt $strats.Count; $i++) {
            $s = $strats[$i]
            $meta = ""
            if ($s -like 'custom*') {
                $m = (Read-TextSafe (Join-Path $script:StratDir $s)) -split "`n" | Where-Object { $_ -match '^:: Z2FLOW_HYBRID:' } | Select-Object -First 1
                if ($m) { $meta = " [" + ($m -replace '^:: Z2FLOW_HYBRID:\s*', '').Trim() + "]" }
            }
            $num = $i + 1
            if ($s -eq $cur) {
                Write-Host ("  {0,2}. * {1}{2}" -f $num, $s, $meta) -ForegroundColor Green
            } elseif ($meta) {
                Write-Host ("  {0,2}.   {1}{2}" -f $num, $s, $meta) -ForegroundColor Cyan
            } else {
                Write-Host ("  {0,2}.   {1}" -f $num, $s)
            }
        }
        Write-Host ""
        Write-Host "  R. Перезапустить текущую службу | S. Остановить | M. Сменить режим (service/window) | 0. Назад" -ForegroundColor Yellow
        $ch = Read-Trimmed "`nВыберите номер стратегии (1-$($strats.Count)) или команду: "
        if (-not $ch -or $ch -eq "0") { return }

        switch ($ch.ToUpper()) {
            "R" {
                if ($cur) { [void](Apply-Strategy -StratName $cur) }
                else { Write-Host "[!] Сначала выберите стратегию." -ForegroundColor Yellow }
                Wait-Enter
            }
            "S" {
                if (Assert-Admin "остановки службы") {
                    Stop-AllZapret
                    Write-Host "[OK] zapret2 остановлен." -ForegroundColor Green
                }
                Wait-Enter
            }
            "M" {
                $script:Settings.RunMode = if ($script:Settings.RunMode -eq "service") { "window" } else { "service" }
                Save-Settings
                Write-Host "[OK] Режим запуска изменён на: $($script:Settings.RunMode)" -ForegroundColor Green
                if ($cur -and (Test-IsAdmin)) { [void](Apply-Strategy -StratName $cur) }
                Wait-Enter
            }
            default {
                if ($ch -match '^\d+$') {
                    $idx = [int]$ch - 1
                    if ($idx -ge 0 -and $idx -lt $strats.Count) {
                        Clear-ScreenSafe
                        Write-Host "[*] Применяю стратегию: $($strats[$idx])..." -ForegroundColor Cyan
                        [void](Apply-Strategy -StratName $strats[$idx])
                        Wait-Enter
                    }
                }
            }
        }
    }
}

function Show-MenuBenchmark {
    Clear-ScreenSafe
    if (-not (Assert-Admin "тестирования стратегий")) { Wait-Enter; return }
    if (-not (Ensure-AssetsPresent)) { Wait-Enter; return }
    $allGen = @(Get-SortedStrategies | Where-Object { $_ -like 'general*' })

    Write-Host "=== ТЕСТ И РЕЙТИНГ СТРАТЕГИЙ FLOWSEAL (11 ЦЕЛЕЙ: ВИДЕО + UDP + САЙТЫ) ===`n" -ForegroundColor Cyan
    Write-Host "  1. Быстрый тест (8 популярных стратегий, ~1 мин)"
    Write-Host "  2. Полный тест ВСЕХ стратегий Flowseal ($($allGen.Count) шт., ~3-5 мин)"
    Write-Host "  0. Назад"
    $mode = Read-Trimmed "`nВыбор: "
    $list = switch ($mode) {
        "1" { Get-QuickBenchList }
        "2" { $allGen }
        default { return }
    }

    $savedStrat = $script:Settings.ActiveStrategy
    $wasSvc = ((Get-ServiceStateSafe $script:SERVICE_NAME) -eq "RUNNING")
    $wasRun = Test-Winws2Running
    $applied = $false

    Clear-ScreenSafe
    [void](Remove-ForeignZapretInstalls -Force)
    try {
        $sorted = Invoke-BenchBatch -StratList $list
        Write-Host "`n=== РЕЙТИНГ СТРАТЕГИЙ (ЛУЧШИЕ СВЕРХУ) ===" -ForegroundColor Cyan
        foreach ($r in ($sorted | Select-Object -First 10)) {
            Write-Host ("  {0,2}/11 ({1,5}ms)  {2,-34}  {3}" -f $r.Score, $r.TotalMs, $r.Strat, $r.Detail) -ForegroundColor $(if($r.Score -ge 10){"Green"}elseif($r.Score -ge 7){"Yellow"}else{"Red"})
        }
        $w = Select-CategoryWinners $sorted
        if ($w) {
            Write-Host "`nЛучшие блоки по направлениям:" -ForegroundColor White
            Write-Host "  • YouTube и видео: $($w.YtStrat) ($($w.YtInfo))"
            Write-Host "  • Discord и голос: $($w.DcStrat) ($($w.DcInfo))"
            Write-Host "  • Сайты и CDN:     $($w.WbStrat) ($($w.WbInfo))"
        }
        $best = $sorted | Select-Object -First 1
        if ($best -and $best.Score -gt 0) {
            Write-Host "`nЧто применить?" -ForegroundColor White
            Write-Host "  1. Лучшую готовую стратегию: $($best.Strat) ($($best.Score)/11, $($best.TotalMs) мс)" -ForegroundColor Green
            Write-Host "  2. Собрать СВОЮ гибридную стратегию [$($script:HYBRID_STRAT_NAME)]" -ForegroundColor Cyan
            Write-Host "  0. Отмена (вернуть предыдущую)"
            $act = Read-Trimmed "Выбор [1/2/0, Enter=1]: "
            if (-not $act -or $act -eq "1" -or (Test-IsYes $act)) {
                $applied = Apply-Strategy -StratName $best.Strat
            } elseif ($act -eq "2") {
                $applied = Invoke-AssembleAndTestHybrid -SortedResults $sorted
            }
        }
    } finally {
        if (-not $applied) {
            Stop-AllZapret
            if ($wasSvc -and $savedStrat) { [void](Apply-Strategy -StratName $savedStrat -Quiet -ModeOverride "service") }
            elseif ($wasRun -and $savedStrat) { [void](Start-Winws2Temporary -StratName $savedStrat) }
            Write-Host "[*] Восстановлена предыдущая конфигурация ($savedStrat)." -ForegroundColor Yellow
        }
    }
    Wait-Enter
}

function Show-MenuHybridBuilder {
    Clear-ScreenSafe
    if (-not (Assert-Admin "сборки гибридной стратегии")) { Wait-Enter; return }
    if (-not (Ensure-AssetsPresent)) { Wait-Enter; return }
    $allGen = @(Get-SortedStrategies | Where-Object { $_ -like 'general*' })

    Write-Host "=== КОНСТРУКТОР СВОЕЙ ГИБРИДНОЙ СТРАТЕГИИ ===" -ForegroundColor Cyan
    Write-Host "Берёт лучший блок для YouTube, лучший для Discord (+ усиленный голос TTL4) и лучший для сайтов/CDN/игр.`n" -ForegroundColor DarkGray
    Write-Host "  1. Быстрая сборка гибрида (из 8 популярных стратегий, ~1 мин)"
    Write-Host "  2. Максимальная сборка гибрида (из ВСЕХ $($allGen.Count) стратегий, ~3-5 мин)"
    Write-Host "  0. Назад"
    $mode = Read-Trimmed "`nВыбор: "
    $list = switch ($mode) {
        "1" { Get-QuickBenchList }
        "2" { $allGen }
        default { return }
    }

    $savedStrat = $script:Settings.ActiveStrategy
    $wasSvc = ((Get-ServiceStateSafe $script:SERVICE_NAME) -eq "RUNNING")
    $wasRun = Test-Winws2Running
    $applied = $false
    Clear-ScreenSafe
    [void](Remove-ForeignZapretInstalls -Force)
    try {
        $sorted = Invoke-BenchBatch -StratList $list
        $applied = Invoke-AssembleAndTestHybrid -SortedResults $sorted
    } finally {
        if (-not $applied) {
            Stop-AllZapret
            if ($wasSvc -and $savedStrat) { [void](Apply-Strategy -StratName $savedStrat -Quiet -ModeOverride "service") }
            elseif ($wasRun -and $savedStrat) { [void](Start-Winws2Temporary -StratName $savedStrat) }
            Write-Host "[*] Восстановлена предыдущая конфигурация ($savedStrat)." -ForegroundColor Yellow
        }
    }
    Wait-Enter
}

# ==============================================================================
# QUICK REPAIR: FIX YOUTUBE / FIX DISCORD / FIX BOTH
# ==============================================================================
function Get-LiveGgcHosts {
    $found = New-Object System.Collections.Generic.List[string]
    $seen  = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $html = Get-HttpString -Url "https://www.youtube.com/watch?v=dQw4w9WgXcQ" -TimeoutSec 8
    if ($html) {
        foreach ($m in [regex]::Matches($html, 'rr\d+---sn-[a-z0-9\-]+\.googlevideo\.com')) {
            if ($seen.Add($m.Value)) {
                $found.Add($m.Value)
                if ($found.Count -ge 3) { break }
            }
        }
    }
    foreach ($fb in @("rr1---sn-4g5ednsz.googlevideo.com", "rr4---sn-4g5lznl6.googlevideo.com", "rr3---sn-4g5ednks.googlevideo.com")) {
        if ($seen.Add($fb) -and $found.Count -lt 5) { $found.Add($fb) }
    }
    return ,$found
}

function Invoke-FixYoutube {
    param([switch]$NoClear)
    if (-not $NoClear) { Clear-ScreenSafe }
    if (-not (Assert-Admin "починки YouTube")) { return $false }
    if (-not (Ensure-AssetsPresent)) { return $false }

    $curStrat = $script:Settings.ActiveStrategy
    if (-not $curStrat -or -not (Test-Path -LiteralPath (Join-Path $script:StratDir $curStrat))) {
        $curStrat = "general (EXP).bat"
    }

    Write-Host "=== БЫСТРАЯ ПОЧИНКА YOUTUBE И ВИДЕОСЕРВЕРОВ (*.googlevideo.com) ===" -ForegroundColor Cyan
    Write-Host "  Стратегия: $curStrat | Текущий режим YouTube: $($script:Settings.YoutubeWsMode) | Без ip_id=0: $(if($script:Settings.StripIpIdZero){'ВКЛ'}else{'ВЫКЛ'})`n" -ForegroundColor DarkGray
    Write-Host "[*] Определяю живые видеосерверы *.googlevideo.com..." -ForegroundColor Cyan
    $ggcs = Get-LiveGgcHosts
    $targets = @("www.youtube.com", "youtubei.googleapis.com", "i.ytimg.com") + @($ggcs)
    Write-Host ("  Цели: " + ($targets -join ", ") + "`n") -ForegroundColor DarkGray

    $origMode = $script:Settings.YoutubeWsMode
    $origStrip = $script:Settings.StripIpIdZero
    $bestMode = ""; $bestStrip = $origStrip; $bestOk = -1; $bestMs = 999999
    $modes = @("multisplit", "multidisorder", "hostfakesplit", "ws-hfs", "ws-disorder", "ws-fake", "disabled")

    Write-Host ("{0,-16} | {1,-6} | {2,-7} | {3}" -f "Режим YouTube", "Итог", "Время", "Детали")
    Write-Host ("-" * 72)

    foreach ($m in $modes) {
        $script:Settings.YoutubeWsMode = $m
        if (-not (Start-Winws2Temporary -StratName $curStrat)) {
            Write-Host ("{0,-16} | FAIL   |       - | winws2.exe не запустился" -f $m) -ForegroundColor Red
            continue
        }
        $ok = 0; $ms = 0; $det = New-Object System.Collections.Generic.List[string]
        foreach ($h in $targets) {
            $r = Test-OneUrl -Url "https://${h}/generate_204" -MinBytes 0 -TimeoutSec 4
            if ($r.Ok) { $ok++; $ms += $r.Ms; $det.Add("+") } else { $ms += 4000; $det.Add("-") }
        }
        $col = if ($ok -eq $targets.Count) { "Green" } elseif ($ok -gt ($targets.Count / 2)) { "Yellow" } else { "Red" }
        Write-Host ("{0,-16} | " -f $m) -NoNewline
        Write-Host ("{0,2}/{1,-2}  " -f $ok, $targets.Count) -ForegroundColor $col -NoNewline
        Write-Host ("| {0,5}ms | {1}" -f $ms, ($det -join " "))

        if ($ok -gt $bestOk -or ($ok -eq $bestOk -and $ms -lt $bestMs)) {
            $bestOk = $ok; $bestMs = $ms; $bestMode = $m; $bestStrip = $script:Settings.StripIpIdZero
        }
        if ($ok -eq $targets.Count) { break }
    }

    if ($bestOk -lt $targets.Count -and -not $origStrip) {
        Write-Host "[*] Пробую убрать :ip_id=zero (возможно, провайдер начал его резать)..." -ForegroundColor Yellow
        $script:Settings.StripIpIdZero = $true
        foreach ($m in @("multisplit", "multidisorder")) {
            $script:Settings.YoutubeWsMode = $m
            if (Start-Winws2Temporary -StratName $curStrat) {
                $ok = 0; $ms = 0; $det = New-Object System.Collections.Generic.List[string]
                foreach ($h in $targets) {
                    $r = Test-OneUrl -Url "https://${h}/generate_204" -MinBytes 0 -TimeoutSec 4
                    if ($r.Ok) { $ok++; $ms += $r.Ms; $det.Add("+") } else { $ms += 4000; $det.Add("-") }
                }
                Write-Host ("{0,-16} | {1,2}/{2,-2}  | {3,5}ms | {4} (без ip_id=0)" -f $m, $ok, $targets.Count, $ms, ($det -join " "))
                if ($ok -gt $bestOk -or ($ok -eq $bestOk -and $ms -lt $bestMs)) {
                    $bestOk = $ok; $bestMs = $ms; $bestMode = $m; $bestStrip = $true
                }
                if ($ok -eq $targets.Count) { break }
            }
        }
    }

    if (-not $bestMode -or $bestOk -le 0) {
        $script:Settings.YoutubeWsMode = $origMode
        $script:Settings.StripIpIdZero = $origStrip
        Save-Settings
        [void](Apply-Strategy -StratName $curStrat -Quiet)
        Write-Host "`n[!] Ни один профиль YouTube не ответил." -ForegroundColor Red
        return $false
    }

    $script:Settings.YoutubeWsMode = $bestMode
    $script:Settings.StripIpIdZero = $bestStrip
    Save-Settings
    [void](Apply-Strategy -StratName $curStrat -Quiet)
    Write-Host "`n[OK] YouTube починен! Включён режим '$bestMode' ($bestOk/$($targets.Count), ${bestMs} мс, без ip_id=0=$(if($bestStrip){'ВКЛ'}else{'ВЫКЛ'})) на стратегии '$curStrat'." -ForegroundColor Green
    return $true
}

function Invoke-FixDiscord {
    param([switch]$NoClear)
    if (-not $NoClear) { Clear-ScreenSafe }
    if (-not (Assert-Admin "починки Discord")) { return $false }
    if (-not (Ensure-AssetsPresent)) { return $false }

    $origStrat = $script:Settings.ActiveStrategy
    Write-Host "=== БЫСТРАЯ ПОЧИНКА DISCORD (WEB + CDN + ФАЙЛЫ + ГОЛОС UDP) ===" -ForegroundColor Cyan
    Write-Host "  Текущая стратегия: $(Get-ActiveServiceStrategy)`n" -ForegroundColor DarkGray

    $cands = New-Object System.Collections.Generic.List[string]
    $seen  = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($s in @($origStrat, $script:HYBRID_STRAT_NAME, "general (EXP).bat", "general (ALT13).bat", "general (ALT9).bat", "general (ALT3).bat", "general (SIMPLE FAKE).bat", "general (ALT11).bat")) {
        if ($s -and (Test-Path -LiteralPath (Join-Path $script:StratDir $s)) -and $seen.Add($s)) {
            $cands.Add($s)
        }
    }

    Write-Host ("{0,-32} | {1,-5} | {2,-7} | {3}" -f "Стратегия", "Итог", "Время", "Детали")
    Write-Host ("-" * 78)

    $bestS = ""; $bestOk = -1; $bestMs = 999999
    foreach ($s in $cands) {
        if (-not (Start-Winws2Temporary -StratName $s)) {
            Write-Host ("{0,-32} | FAIL  |       - | ошибка запуска" -f $s) -ForegroundColor Red
            continue
        }
        $ok = 0; $ms = 0; $det = New-Object System.Collections.Generic.List[string]
        $r1 = Test-OneUrl -Url "https://discord.com" -MinBytes 10000 -TimeoutSec 4
        if ($r1.Ok) { $ok++; $ms += $r1.Ms; $det.Add("Web+") } else { $ms += 4000; $det.Add("Web-") }
        $r2 = Test-OneUrl -Url "https://cdn.discordapp.com" -MinBytes 0 -TimeoutSec 4
        if ($r2.Ok) { $ok++; $ms += $r2.Ms; $det.Add("CDN+") } else { $ms += 4000; $det.Add("CDN-") }
        $r3 = Test-OneUrl -Url "https://discord-attachments-uploads-prd.storage.googleapis.com" -MinBytes 0 -TimeoutSec 4
        if ($r3.Ok) { $ok++; $ms += $r3.Ms; $det.Add("Files+") } else { $ms += 4000; $det.Add("Files-") }
        $r4 = Test-UdpStunAny
        if ($r4.Ok) { $ok++; $ms += $r4.Ms; $det.Add("VoiceUDP+") } else { $ms += 2000; $det.Add("VoiceUDP-") }

        $col = if ($ok -eq 4) { "Green" } elseif ($ok -eq 3) { "Yellow" } else { "Red" }
        Write-Host ("{0,-32} | " -f $s) -NoNewline
        Write-Host ("{0}/4   " -f $ok) -ForegroundColor $col -NoNewline
        Write-Host ("| {0,5}ms | {1}" -f $ms, ($det -join " "))

        if ($ok -gt $bestOk -or ($ok -eq $bestOk -and $ms -lt $bestMs)) {
            $bestOk = $ok; $bestMs = $ms; $bestS = $s
        }
        if ($ok -eq 4) { break }
    }

    if (-not $bestS -or $bestOk -le 0) {
        if ($origStrat) { [void](Apply-Strategy -StratName $origStrat -Quiet) }
        Write-Host "`n[!] Не удалось подобрать рабочую стратегию для Discord." -ForegroundColor Red
        return $false
    }

    [void](Apply-Strategy -StratName $bestS -Quiet)
    Write-Host "`n[OK] Discord починен! Активная стратегия: '$bestS' ($bestOk/4, ${bestMs} мс)." -ForegroundColor Green
    return $true
}

function Invoke-FixBoth {
    Clear-ScreenSafe
    Write-Host "=== КОМПЛЕКСНАЯ ПОЧИНКА: DISCORD + YOUTUBE ===`n" -ForegroundColor Cyan
    $dcOk = Invoke-FixDiscord -NoClear
    Write-Host "`n------------------------------------------------------------`n" -ForegroundColor Cyan
    $ytOk = Invoke-FixYoutube -NoClear
    Write-Host "`n=== ИТОГ ПОЧИНКИ ===" -ForegroundColor Green
    Write-Host "  Стратегия:     $(Get-ActiveServiceStrategy)"
    Write-Host "  Режим YouTube: $($script:Settings.YoutubeWsMode)"
    Write-Host "  Статус:        Discord=$(if($dcOk){'OK'}else{'WARN'}) | YouTube=$(if($ytOk){'OK'}else{'WARN'})"
    return ($dcOk -and $ytOk)
}

function Invoke-FixAll {
    Clear-ScreenSafe
    Write-Host "=== КОМПЛЕКСНАЯ ПОЧИНКА: DISCORD + YOUTUBE + STEAM (ВСЁ СРАЗУ) ===`n" -ForegroundColor Cyan
    $dcOk = Invoke-FixDiscord -NoClear
    Write-Host "`n------------------------------------------------------------`n" -ForegroundColor Cyan
    $ytOk = Invoke-FixYoutube -NoClear
    Write-Host "`n------------------------------------------------------------`n" -ForegroundColor Cyan
    $stOk = Invoke-FixSteam -NoClear
    Write-Host "`n=== ИТОГ КОМПЛЕКСНОЙ ПОЧИНКИ ===" -ForegroundColor Green
    Write-Host "  Стратегия:     $(Get-ActiveServiceStrategy)"
    Write-Host "  Видео YouTube: $($script:Settings.YoutubeWsMode) | Без :ip_id=zero: $(if($script:Settings.StripIpIdZero){'ВКЛ'}else{'ВЫКЛ'})"
    Write-Host "  Статус:        Discord=$(if($dcOk){'OK'}else{'WARN'}) | YouTube=$(if($ytOk){'OK'}else{'WARN'}) | Steam=$(if($stOk){'OK'}else{'WARN'}) ($($script:LastSteamOk)/$($script:LastSteamTot))"
    return ($dcOk -and $ytOk -and $stOk)
}

function Show-MenuQuickFix {
    while ($true) {
        Clear-ScreenSafe
        Write-Host "=== БЫСТРАЯ ПОЧИНКА: YOUTUBE / DISCORD / STEAM / ВСЁ ===" -ForegroundColor Cyan
        Write-Host "  Стратегия: $(Get-ActiveServiceStrategy) | Видео YouTube: $($script:Settings.YoutubeWsMode) | Без ip_id=0: $(if($script:Settings.StripIpIdZero){'ВКЛ'}else{'ВЫКЛ'})`n" -ForegroundColor DarkGray
        Write-Host "  1. Починить видео YouTube (подбор рабочего обхода видеосерверов + проверка)" -ForegroundColor Green
        Write-Host "  2. Починить Discord (сайт, картинки, файлы и голосовой чат UDP)" -ForegroundColor Cyan
        Write-Host "  3. Починить Steam (магазин, профили, CDN — автоподбор обхода и исключений)" -ForegroundColor Cyan
        Write-Host "  4. Починить ВСЁ сразу (YouTube + Discord + Steam)" -ForegroundColor Yellow
        Write-Host "  0. Назад"
        $ch = Read-Trimmed "`nВыбор: "
        if ($script:InputEof) { return }
        switch ($ch) {
            "1" { [void](Invoke-FixYoutube); Wait-Enter }
            "2" { [void](Invoke-FixDiscord); Wait-Enter }
            "3" { [void](Invoke-FixSteam);   Wait-Enter }
            "4" { [void](Invoke-FixAll);     Wait-Enter }
            { $_ -eq "0" -or $_ -eq "" } { return }
        }
    }
}

function Show-MenuTests {
    while ($true) {
        Clear-ScreenSafe
        Write-Host "=== ПРОВЕРКА РАБОТЫ, STEAM, ФЛАГИ И СБОРКА ГИБРИДА ===" -ForegroundColor Cyan
        Write-Host "  Стратегия: $(Get-ActiveServiceStrategy) | Игры: $($script:Settings.GameFilterMode)($($script:Settings.GameUdpStrategy)) | YouTube: $($script:Settings.YoutubeWsMode)`n" -ForegroundColor DarkGray
        Write-Host "  1. Проверить стратегии Flowseal (быстрый тест: YouTube + видео + Discord + UDP + сайты)"
        Write-Host "  2. Собрать СВОЮ гибридную стратегию (лучшее для YouTube, Discord и сайтов)" -ForegroundColor Cyan
        Write-Host "  3. Проверить и починить Steam (автоподбор обход/исключения для 11 доменов)" -ForegroundColor Green
        Write-Host "  4. Проверить Google и видеосерверы YouTube (*.googlevideo.com)"
        Write-Host "  5. Проверить игры и голос (серверы Европы, порты, UDP-пакеты, пинг)"
        Write-Host "  6. Проверить флаги провайдера (:ip_id=zero и wssize — A/B тест)" -ForegroundColor Yellow
        Write-Host "  7. Проверить конкретный сайт или IP (напрямую или нужен обход)"
        Write-Host "  8. Диагностика ПК (конфликты, драйверы, DNS, очистка кэша Discord)"
        Write-Host "  0. Назад"
        $ch = Read-Trimmed "`nВыбор: "
        switch ($ch) {
            "1" { Show-MenuBenchmark }
            "2" { Show-MenuHybridBuilder }
            "3" { [void](Invoke-FixSteam); Wait-Enter }
            "4" { Clear-ScreenSafe; Invoke-GoogleCheck; Wait-Enter }
            "5" { Clear-ScreenSafe; Invoke-GamesCheck; Wait-Enter }
            "6" { [void](Invoke-ProbeDpiFlags); Wait-Enter }
            "7" {
                Clear-ScreenSafe
                $t = Read-Trimmed "Введите домен, URL или IP[:порт] (пусто — отмена): "
                if ($t) { Clear-ScreenSafe; Invoke-ProbeTarget -RawTarget $t -Interactive; Wait-Enter }
            }
            "8" { Clear-ScreenSafe; Invoke-SystemDiagnostics -Interactive; Wait-Enter }
            { $_ -eq "0" -or $_ -eq "" } { return }
        }
    }
}

function Test-PortRangeValid {
    param([string]$Range)
    $clean = ($Range -replace '\s+', '')
    if (-not $clean) { return $false }
    foreach ($part in ($clean -split ',')) {
        if ($part -match '^(\d+)(?:-(\d+))?$') {
            $a = [int]$Matches[1]
            $b = if ($Matches[2]) { [int]$Matches[2] } else { $a }
            if ($a -lt 1 -or $b -gt 65535 -or $a -gt $b) { return $false }
        } else { return $false }
    }
    return $true
}

function Show-MenuReplaceFakes {
    while ($true) {
        Clear-ScreenSafe
        $fakes = @(Get-ChildItem -LiteralPath $script:BinDir -Filter "*.bin" -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notlike "ACTIVE_*" } | Sort-Object Name)
        if ($fakes.Count -eq 0) {
            Write-Host "[!] В папке bin\ нет .bin фейков. Сначала обновите ресурсы Flowseal." -ForegroundColor Yellow
            Wait-Enter
            return
        }
        $getHash = { param($p) if (Test-Path -LiteralPath $p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash } else { "" } }
        $dcHash = & $getHash (Join-Path $script:BinDir "ACTIVE_DISCORD_UDP.bin")
        $gmHash = & $getHash (Join-Path $script:BinDir "ACTIVE_GAME_UDP.bin")
        $curDc = "(не найден)"; $curGm = "(не найден)"
        foreach ($f in $fakes) {
            $h = & $getHash $f.FullName
            if ($dcHash -and $h -eq $dcHash) { $curDc = $f.BaseName }
            if ($gmHash -and $h -eq $gmHash) { $curGm = $f.BaseName }
        }

        Write-Host "=== ЗАМЕНА АКТИВНЫХ UDP-ФЕЙКОВ ===" -ForegroundColor Cyan
        Write-Host "  Тип 1 — Discord UDP:    $curDc" -ForegroundColor Green
        Write-Host "  Тип 2 — GameFilter UDP: $curGm`n" -ForegroundColor Green
        for ($i = 0; $i -lt $fakes.Count; $i++) {
            Write-Host ("  {0,2}. {1} ({2} B)" -f ($i + 1), $fakes[$i].BaseName, $fakes[$i].Length)
        }
        Write-Host "`nПример ввода: '1 4' (заменить Discord UDP на фейк #4), пусто или 0 — назад." -ForegroundColor DarkGray
        $in = Read-Trimmed "Ввод: "
        if (-not $in -or $in -eq "0") { return }
        $parts = @($in -split '\s+')
        if ($parts.Count -eq 2 -and $parts[0] -in @("1","2") -and $parts[1] -match '^\d+$') {
            $idx = [int]$parts[1] - 1
            if ($idx -ge 0 -and $idx -lt $fakes.Count) {
                $dst = Join-Path $script:BinDir $(if ($parts[0] -eq "1") { "ACTIVE_DISCORD_UDP.bin" } else { "ACTIVE_GAME_UDP.bin" })
                Copy-Item -LiteralPath $fakes[$idx].FullName -Destination $dst -Force
                Invoke-SilentReapply
                Write-Host "[OK] Активный фейк заменён на $($fakes[$idx].BaseName) и применён!" -ForegroundColor Green
                Start-Sleep -Seconds 1
            }
        }
    }
}

function Show-MenuSettings {
    while ($true) {
        Clear-ScreenSafe
        $ttlLabel = switch ($script:Settings.TtlMode) {
            "off"     { "off (чистый .bat)" }
            "ttl5"    { "ttl5 (ip_ttl=5)" }
            "autottl" { "autottl (TCP auto / UDP $($script:Settings.TtlCustom))" }
            "custom"  { "custom (ip_ttl=$($script:Settings.TtlCustom))" }
        }

        Write-Host "=== НАСТРОЙКИ ОБХОДА И ИГР ===" -ForegroundColor Cyan
        Write-Host "(все изменения автоматически применяются к запущенной службе)`n" -ForegroundColor DarkGray
        Write-Host "  1. Видео YouTube (обход видеосерверов)     [$($script:Settings.YoutubeWsMode)]"
        Write-Host "  2. Обход для игр (игровые порты)           [$($script:Settings.GameFilterMode)] (TCP:$($script:Settings.GameTcpRange), UDP:$($script:Settings.GameUdpRange))"
        Write-Host "  3. Режим UDP-пакетов для игр               [$($script:Settings.GameUdpStrategy)]"
        Write-Host "  4. Какие сайты и IP обходить               [$($script:Settings.IpsetMode)]"
        Write-Host "  5. Флаг :ip_id=zero (автопроверка/обрезка) [$(if($script:Settings.StripIpIdZero){'ВКЛ (убирается)'}else{'ВЫКЛ (как в .bat)'})]"
        Write-Host "  6. Дальность фейк-пакетов (TTL)            [$ttlLabel]"
        Write-Host "  7. Замена активных UDP-фейков              (ACTIVE_DISCORD / ACTIVE_GAME)"
        Write-Host "  8. Автопроверка обновлений                 [$(if($script:Settings.AutoCheckUpdates){'ВКЛ'}else{'ВЫКЛ'})]"
        Write-Host "  9. Журнал отладки (Debug-лог winws2.exe)   [$(if($script:Settings.DebugLog){'ВКЛ -> logs\winws2.log'}else{'ВЫКЛ'})]"
        Write-Host "  0. Назад"

        $ch = Read-Trimmed "`nВыбор: "
        switch ($ch) {
            "1" {
                Write-Host "`n  Как обходить видеосерверы YouTube (*.googlevideo.com):"
                Write-Host "    1) multisplit    — Рекомендуется (быстрый, без ip_id=zero, работает на любом ПК)"
                Write-Host "    2) multidisorder — Альтернативный чистый режим без ip_id=zero и wssize"
                Write-Host "    3) hostfakesplit — Подмена домена без сжатия окна"
                Write-Host "    4) ws-hfs        — Усиленный (RFC 7323 wssize + hostfakesplit)"
                Write-Host "    5) ws-disorder   — wssize + multidisorder"
                Write-Host "    6) ws-disorder2  — wssize + multidisorder2"
                Write-Host "    7) ws-fake       — wssize + fake + multidisorder"
                Write-Host "    8) disabled      — Оставить как в самой стратегии .bat"
                $sub = Read-Trimmed "  Выбор: "
                switch ($sub) {
                    "1" { $script:Settings.YoutubeWsMode = "multisplit";    Invoke-SilentReapply }
                    "2" { $script:Settings.YoutubeWsMode = "multidisorder"; Invoke-SilentReapply }
                    "3" { $script:Settings.YoutubeWsMode = "hostfakesplit"; Invoke-SilentReapply }
                    "4" { $script:Settings.YoutubeWsMode = "ws-hfs";        Invoke-SilentReapply }
                    "5" { $script:Settings.YoutubeWsMode = "ws-disorder";   Invoke-SilentReapply }
                    "6" { $script:Settings.YoutubeWsMode = "ws-disorder2";  Invoke-SilentReapply }
                    "7" { $script:Settings.YoutubeWsMode = "ws-fake";       Invoke-SilentReapply }
                    "8" { $script:Settings.YoutubeWsMode = "disabled";      Invoke-SilentReapply }
                }
            }
            "2" {
                Write-Host "`n  Обход игровых портов:"
                Write-Host "    1) all (TCP + UDP)  2) tcp  3) udp  4) disabled  5) изменить диапазоны портов"
                $sub = Read-Trimmed "  Выбор: "
                switch ($sub) {
                    "1" { $script:Settings.GameFilterMode = "all";      Invoke-SilentReapply }
                    "2" { $script:Settings.GameFilterMode = "tcp";      Invoke-SilentReapply }
                    "3" { $script:Settings.GameFilterMode = "udp";      Invoke-SilentReapply }
                    "4" { $script:Settings.GameFilterMode = "disabled"; Invoke-SilentReapply }
                    "5" {
                        $t = Read-Trimmed "  TCP порты (сейчас $($script:Settings.GameTcpRange)): "
                        if ($t -and (Test-PortRangeValid $t)) { $script:Settings.GameTcpRange = ($t -replace '\s+','') }
                        $u = Read-Trimmed "  UDP порты (сейчас $($script:Settings.GameUdpRange)): "
                        if ($u -and (Test-PortRangeValid $u)) { $script:Settings.GameUdpRange = ($u -replace '\s+','') }
                        Invoke-SilentReapply
                    }
                }
            }
            "3" {
                $script:Settings.GameUdpStrategy = switch ($script:Settings.GameUdpStrategy) {
                    "flowseal"  { "quic_ttl3" }
                    "quic_ttl3" { "stun_d2" }
                    default     { "flowseal" }
                }
                Invoke-SilentReapply
            }
            "4" {
                Write-Host "`n  Какие сайты и IP отправлять в обход:"
                Write-Host "    1) any (все зарубежные IP)  2) loaded (список Flowseal)  3) none (только домены)"
                $sub = Read-Trimmed "  Выбор: "
                switch ($sub) {
                    "1" { $script:Settings.IpsetMode = "any";    Invoke-SilentReapply }
                    "2" { $script:Settings.IpsetMode = "loaded"; Invoke-SilentReapply }
                    "3" { $script:Settings.IpsetMode = "none";   Invoke-SilentReapply }
                }
            }
            "5" {
                Write-Host "`n  Управление флагом :ip_id=zero (и проверка wssize):"
                Write-Host "    1) Автопроверка провайдера сейчас (сначала проверит, режет ли провайдер)"
                Write-Host "    2) Всегда убирать :ip_id=zero (ВКЛ — если провайдер его режет)"
                Write-Host "    3) Не трогать :ip_id=zero (ВЫКЛ — оставить как в оригинале Flowseal)"
                $sub = Read-Trimmed "  Выбор: "
                switch ($sub) {
                    "1" { [void](Invoke-ProbeDpiFlags); Wait-Enter }
                    "2" { $script:Settings.StripIpIdZero = $true;  Invoke-SilentReapply }
                    "3" { $script:Settings.StripIpIdZero = $false; Invoke-SilentReapply }
                }
            }
            "6" {
                Write-Host "`n  Дальность фейк-пакетов (TTL):"
                Write-Host "    1) off (чистый .bat)  2) ttl5  3) autottl  4) custom (1..19)"
                $sub = Read-Trimmed "  Выбор: "
                switch ($sub) {
                    "1" { $script:Settings.TtlMode = "off";     Invoke-SilentReapply }
                    "2" { $script:Settings.TtlMode = "ttl5";    Invoke-SilentReapply }
                    "3" { $script:Settings.TtlMode = "autottl"; Invoke-SilentReapply }
                    "4" {
                        $tv = Read-Trimmed "  TTL (1..19): "
                        if ($tv -match '^\d+$' -and [int]$tv -ge 1 -and [int]$tv -le 19) {
                            $script:Settings.TtlCustom = [int]$tv
                            $script:Settings.TtlMode = "custom"
                            Invoke-SilentReapply
                        }
                    }
                }
            }
            "7" { Show-MenuReplaceFakes }
            "8" {
                $script:Settings.AutoCheckUpdates = -not $script:Settings.AutoCheckUpdates
                Save-Settings
            }
            "9" {
                $script:Settings.DebugLog = -not $script:Settings.DebugLog
                Invoke-SilentReapply
                if ($script:Settings.DebugLog -and (Test-Path -LiteralPath $script:DebugLogFile)) {
                    Write-Host "[i] Debug-лог включён: $($script:DebugLogFile)" -ForegroundColor Yellow
                    Start-Sleep -Seconds 1
                }
            }
            { $_ -eq "0" -or $_ -eq "" } { return }
        }
    }
}

function Show-MenuUserListMode {
    param([string]$Mode) # bypass | exclude
    while ($true) {
        Clear-ScreenSafe
        Ensure-UserLists
        $title = if ($Mode -eq "bypass") { "МОЙ СПИСОК ОБХОДА (приоритетный)" } else { "МОЙ СПИСОК ИСКЛЮЧЕНИЙ (без обхода)" }
        $domFile = if ($Mode -eq "bypass") { $script:UserHostsFile } else { $script:UserHostsExclFile }
        $ipFile  = if ($Mode -eq "bypass") { $script:UserIpFile }    else { $script:UserIpExclFile }

        $doms = Get-RealListEntries $domFile "domain.example.abc"
        $ips  = Get-RealListEntries $ipFile  "203.0.113.113/32"

        Write-Host "=== $title ===" -ForegroundColor Cyan
        Write-Host "  Домены ($($doms.Count)): $domFile" -ForegroundColor DarkGray
        Write-Host "  IP/CIDR ($($ips.Count)): $ipFile`n" -ForegroundColor DarkGray

        $combined = New-Object System.Collections.Generic.List[object]
        foreach ($d in $doms) { $combined.Add([PSCustomObject]@{ Kind="DOM"; Val=$d; File=$domFile }) }
        foreach ($i in $ips)  { $combined.Add([PSCustomObject]@{ Kind="IP "; Val=$i; File=$ipFile }) }

        if ($combined.Count -eq 0) {
            Write-Host "  (список пуст)" -ForegroundColor DarkGray
        } else {
            $showMax = [Math]::Min(25, $combined.Count)
            for ($k = 0; $k -lt $showMax; $k++) {
                Write-Host ("  {0,3}. [{1}] {2}" -f ($k + 1), $combined[$k].Kind, $combined[$k].Val)
            }
            if ($combined.Count -gt $showMax) {
                Write-Host "  ... и ещё $($combined.Count - $showMax) записей (откройте файл в Блокноте)" -ForegroundColor DarkGray
            }
        }

        Write-Host "`n  1. Добавить домен или IP/CIDR"
        Write-Host "  2. Удалить запись (по номеру или имени)"
        Write-Host "  3. Открыть файлы в Блокноте"
        Write-Host "  0. Назад"
        $ch = Read-Trimmed "`nВыбор: "
        switch ($ch) {
            "1" {
                $val = Read-Trimmed "Введите домен, URL или IP/CIDR: "
                if ($val) {
                    if ($Mode -eq "bypass") { [void](Add-UserBypassEntry $val) }
                    else { [void](Add-UserExcludeEntry $val) }
                    Wait-Enter
                }
            }
            "2" {
                $val = Read-Trimmed "Введите номер (1-$($combined.Count)) или домен/IP: "
                if ($val) {
                    $removed = $false
                    if ($val -match '^\d+$' -and [int]$val -ge 1 -and [int]$val -le $combined.Count) {
                        $item = $combined[[int]$val - 1]
                        $removed = Remove-ExactFromList -FilePath $item.File -Val $item.Val
                    } else {
                        $p = Parse-UserEntry $val
                        if ($p) {
                            $f = if ($p.Type -eq "ip") { $ipFile } else { $domFile }
                            $removed = Remove-ExactFromList -FilePath $f -Val $p.Value
                        }
                    }
                    if ($removed) {
                        Invoke-SilentReapply
                        Write-Host "[OK] Запись удалена и конфиг применён." -ForegroundColor Green
                    } else {
                        Write-Host "[!] Запись не найдена." -ForegroundColor Yellow
                    }
                    Wait-Enter
                }
            }
            "3" {
                Start-Process notepad.exe -ArgumentList "`"$domFile`""
                Wait-Enter "После сохранения файла нажмите Enter для применения..."
                Invoke-SilentReapply
            }
            { $_ -eq "0" -or $_ -eq "" } { return }
        }
    }
}

function Show-MenuUserDomains {
    while ($true) {
        Clear-ScreenSafe
        $bDom = (Get-RealListEntries $script:UserHostsFile "domain.example.abc").Count
        $bIp  = (Get-RealListEntries $script:UserIpFile "203.0.113.113/32").Count
        $eDom = (Get-RealListEntries $script:UserHostsExclFile "domain.example.abc").Count
        $eIp  = (Get-RealListEntries $script:UserIpExclFile "203.0.113.113/32").Count

        Write-Host "=== МОИ ДОМЕНЫ И IP (С АВТОРАЗРЕШЕНИЕМ КОНФЛИКТОВ) ===" -ForegroundColor Cyan
        Write-Host "  Обход перекроет широкие исключения (например, ru / steamstatic.com) через User_Bypass.`n" -ForegroundColor DarkGray
        Write-Host "  1. Мой список ОБХОДА      (доменов: $bDom, IP: $bIp)" -ForegroundColor Green
        Write-Host "  2. Мой список ИСКЛЮЧЕНИЙ  (доменов: $eDom, IP: $eIp)" -ForegroundColor Yellow
        Write-Host "  0. Назад"
        $ch = Read-Trimmed "`nВыбор: "
        switch ($ch) {
            "1" { Show-MenuUserListMode "bypass" }
            "2" { Show-MenuUserListMode "exclude" }
            { $_ -eq "0" -or $_ -eq "" } { return }
        }
    }
}

function Show-MenuBackupRestore {
    Clear-ScreenSafe
    Write-Host "=== БЭКАП И ВОССТАНОВЛЕНИЕ КОНФИГУРАЦИИ ===" -ForegroundColor Cyan
    Write-Host "  Папка: $($script:BackupDir)`n" -ForegroundColor DarkGray
    Write-Host "  1. Сохранить бэкап (настройки, стратегии, списки, фейки, Lua)"
    Write-Host "  2. Восстановить из бэкапа"
    Write-Host "  0. Назад"
    $ch = Read-Trimmed "`nВыбор: "
    if ($ch -eq "1") {
        $ts = Get-Date -Format "yyyyMMdd_HHmmss"
        $zipFile = Join-Path $script:BackupDir "z2flowPC_${ts}.zip"
        $stage = Join-Path $script:TmpDir "bk_stage_$ts"
        New-Item -ItemType Directory -Path $stage -Force | Out-Null
        foreach ($sub in @("state", "lists", "strategies", "lua")) {
            $src = Join-Path $script:RootDir $sub
            if (Test-Path -LiteralPath $src) {
                Copy-Item -LiteralPath $src -Destination (Join-Path $stage $sub) -Recurse -Force
            }
        }
        $binStage = Join-Path $stage "bin"
        New-Item -ItemType Directory -Path $binStage -Force | Out-Null
        Get-ChildItem -LiteralPath $script:BinDir -Filter "ACTIVE_*.bin" -ErrorAction SilentlyContinue |
            ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $binStage -Force }
        [System.IO.Compression.ZipFile]::CreateFromDirectory($stage, $zipFile)
        Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "[OK] Бэкап сохранён: $zipFile" -ForegroundColor Green
        Wait-Enter
    } elseif ($ch -eq "2") {
        $zips = @(Get-ChildItem -LiteralPath $script:BackupDir -Filter "*.zip" -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
        if ($zips.Count -eq 0) {
            Write-Host "[!] Бэкапов пока нет." -ForegroundColor Yellow
            Wait-Enter; return
        }
        for ($i = 0; $i -lt $zips.Count; $i++) {
            Write-Host ("  {0,2}. {1} ({2:N1} KB)" -f ($i + 1), $zips[$i].Name, ($zips[$i].Length / 1KB))
        }
        $num = Read-Trimmed "`nВыберите номер (0 — отмена): "
        if ($num -match '^\d+$' -and [int]$num -ge 1 -and [int]$num -le $zips.Count) {
            $pick = $zips[[int]$num - 1].FullName
            $stage = Join-Path $script:TmpDir "bk_restore"
            if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue }
            [System.IO.Compression.ZipFile]::ExtractToDirectory($pick, $stage)
            foreach ($sub in @("state", "lists", "strategies", "lua", "bin")) {
                $s = Join-Path $stage $sub
                if (Test-Path -LiteralPath $s) {
                    Copy-Item -Path (Join-Path $s "*") -Destination (Join-Path $script:RootDir $sub) -Recurse -Force
                }
            }
            Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
            Load-Settings
            Invoke-SilentReapply
            Write-Host "[OK] Конфигурация восстановлена из $(Split-Path -Leaf $pick)!" -ForegroundColor Green
            Wait-Enter
        }
    }
}

function Update-HostsCheck {
    Clear-ScreenSafe
    $hostsPath = Join-Path $env:SystemRoot "System32\drivers\etc\hosts"
    $tmp = Join-Path $script:TmpDir "flowseal_hosts.txt"
    Write-Host "[*] Проверяю актуальность файла hosts по репозиторию Flowseal..." -ForegroundColor Cyan
    if (-not (Invoke-DownloadFile -Url ($script:FLOWSEAL_HOSTS_URL + "?t=" + [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) -OutFile $tmp -TimeoutSec 12)) {
        Write-Host "[!] Не удалось скачать шаблон hosts." -ForegroundColor Red
        return
    }
    $lines = [System.IO.File]::ReadAllLines($tmp, $script:UTF8_NOBOM) | Where-Object { $_.Trim() -ne "" }
    $cur = Read-TextSafe $hostsPath
    $first = $lines | Select-Object -First 1
    $last  = $lines | Select-Object -Last 1
    if ($cur.Contains($first) -and $cur.Contains($last)) {
        Write-Host "[OK] Системный файл hosts актуален." -ForegroundColor Green
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    } else {
        Write-Host "[!] В hosts отсутствуют актуальные записи Flowseal. Открываю шаблон и папку etc..." -ForegroundColor Yellow
        Start-Process notepad.exe -ArgumentList "`"$tmp`""
        Start-Process explorer.exe -ArgumentList "/select,`"$hostsPath`""
    }
}

function Show-MenuService {
    while ($true) {
        Clear-ScreenSafe
        $z2Cur = Get-LocalZapret2Version
        $z2Lat = $script:Settings.CachedZapret2Latest
        $z2Tag = if ($z2Cur) {
            if ($z2Lat -and (Compare-SemVer $z2Cur $z2Lat) -gt 0) { "$z2Cur -> $z2Lat ДОСТУПНО!" } else { $z2Cur }
        } else { "НЕ УСТАНОВЛЕН" }

        Write-Host "=== СЕРВИС, ОБНОВЛЕНИЯ И БЭКАП ===`n" -ForegroundColor Cyan
        Write-Host "  1. Проверить и обновить ядро zapret2 [$z2Tag] (bol-van/zapret2)" -ForegroundColor Green
        Write-Host "  2. Обновить стратегии, листы, фейки и Lua из Flowseal"
        Write-Host "  3. Обновить только список исключений с GitHub (RiderFyCfy/z2flow)"
        Write-Host "  4. Обновить ipset-all.txt и проверить системный hosts"
        Write-Host "  5. Бэкап / Восстановление конфигурации"
        Write-Host "  6. Проверить и обновить z2flowPC с GitHub (RiderFyCfy/z2flowPC)"
        Write-Host "  7. Полностью удалить службу zapret и драйвер WinDivert" -ForegroundColor Red
        Write-Host "  0. Назад"

        $ch = Read-Trimmed "`nВыбор: "
        switch ($ch) {
            "1" { Clear-ScreenSafe; Update-VersionCacheIfStale -Force; [void](Update-Zapret2Core); Wait-Enter }
            "2" { Clear-ScreenSafe; if (Update-FlowsealAssets) { Invoke-SilentReapply }; Wait-Enter }
            "3" { Clear-ScreenSafe; if (Update-ExcludeFromRepo) { Invoke-SilentReapply }; Wait-Enter }
            "4" {
                Clear-ScreenSafe
                Write-Host "[*] Скачиваю свежий ipset-all.txt из Flowseal..." -ForegroundColor Cyan
                if (Invoke-DownloadFile -Url $script:FLOWSEAL_IPSET_URL -OutFile $script:IpsetLoadedFile -TimeoutSec 20) {
                    Apply-IpsetModeFile
                    Write-Host "[OK] ipset-all обновлён (текущий режим: $($script:Settings.IpsetMode))." -ForegroundColor Green
                }
                Update-HostsCheck
                Wait-Enter
            }
            "5" { Show-MenuBackupRestore }
            "6" { Clear-ScreenSafe; [void](Update-SelfFromGitHub); Wait-Enter }
            "7" {
                Clear-ScreenSafe
                if (Assert-Admin "удаления службы и драйвера WinDivert") {
                    Stop-AllZapret -RemoveService -RemoveDriver
                    $script:Settings.ActiveStrategy = ""
                    Save-Settings
                    Write-Host "[OK] Служба zapret, процесс winws2.exe и драйвер WinDivert полностью удалены." -ForegroundColor Green
                }
                Wait-Enter
            }
            { $_ -eq "0" -or $_ -eq "" } { return }
        }
    }
}

function Show-MainMenu {
    Invoke-StartupUpdateCheck
    while ($true) {
        Clear-ScreenSafe
        $z2Cur = Get-LocalZapret2Version
        $svcState = Get-ServiceStateSafe $script:SERVICE_NAME
        $running = Test-Winws2Running
        $admin = Test-IsAdmin

        Write-Host "============================================================" -ForegroundColor Cyan
        Write-Host "   Z2FLOW PC v$($script:Z2FLOWPC_VERSION) — Flowseal + bol-van/zapret2 Manager" -ForegroundColor White
        Write-Host "============================================================" -ForegroundColor Cyan

        if (Test-Zapret2CoreInstalled) {
            $stateText = if ($running) { "ЗАПУЩЕН ($svcState)" } else { "ОСТАНОВЛЕН ($svcState)" }
            $stateCol  = if ($running) { "Green" } else { "Yellow" }
            Write-Host "  zapret2:     " -NoNewline
            Write-Host "Установлен ($z2Cur) | $stateText" -ForegroundColor $stateCol
        } else {
            Write-Host "  zapret2:     " -NoNewline
            Write-Host "НЕ УСТАНОВЛЕН (выберите п.1 или п.7 -> п.1)" -ForegroundColor Red
        }

        Write-Host "  Стратегия:   " -NoNewline
        Write-Host (Get-ActiveServiceStrategy) -ForegroundColor Cyan
        Write-Host "  Параметры:   YouTube=$($script:Settings.YoutubeWsMode) | Игры=$($script:Settings.GameFilterMode)($($script:Settings.GameUdpStrategy)) | IP=$($script:Settings.IpsetMode) | Без ip_id=0:$(if($script:Settings.StripIpIdZero){'ВКЛ'}else{'ВЫКЛ'}) | TTL=$($script:Settings.TtlMode)"

        # Live update notifications
        if ($script:Settings.CachedZapret2Latest -and $z2Cur -and (Compare-SemVer $z2Cur $script:Settings.CachedZapret2Latest) -gt 0) {
            Write-Host "  [!] Доступно обновление ядра zapret2: $z2Cur -> $($script:Settings.CachedZapret2Latest) (п.7 -> п.1)" -ForegroundColor Yellow
        }
        if ($script:Settings.CachedSelfLatest -and (Compare-SemVer $script:Z2FLOWPC_VERSION $script:Settings.CachedSelfLatest) -gt 0) {
            Write-Host "  [!] Доступно обновление z2flowPC: v$($script:Z2FLOWPC_VERSION) -> v$($script:Settings.CachedSelfLatest) (п.7 -> п.6)" -ForegroundColor Yellow
        }
        if (-not $admin) {
            Write-Host "  [!] Запущено БЕЗ прав Администратора — часть функций ограничена!" -ForegroundColor Yellow
        }
        if ($script:RootDir -match '[\u0400-\u04FF]') {
            Write-Host "  [!] В пути есть кириллица — рекомендуется установка в C:\z2flowPC" -ForegroundColor Yellow
        }
        if ($script:Settings.DebugLog) {
            Write-Host "  Отладка:     Debug-лог ВКЛ (logs\winws2.log)" -ForegroundColor Yellow
        }

        Write-Host "------------------------------------------------------------" -ForegroundColor Cyan
        Write-Host "  1. Автонастройка в 1 клик (гибрид + тест флагов + YouTube/Discord/Steam)" -ForegroundColor Green
        Write-Host "  2. Починить YouTube / Discord / Steam / Всё (быстрое восстановление)" -ForegroundColor Yellow
        Write-Host "  3. Выбрать стратегию вручную и управление службой"
        Write-Host "  4. Проверка работы, Steam, флаги провайдера и сборка гибрида"
        Write-Host "  5. Настройки обхода (видео YouTube, игры, сайты, защита пакетов)"
        Write-Host "  6. Мои сайты и IP (добавить в обход или в исключения)"
        Write-Host "  7. Обновления, бэкап и управление zapret2"
        Write-Host "  0. Выход"
        Write-Host "============================================================" -ForegroundColor Cyan

        $ch = Read-Trimmed "Выберите пункт (0-7): "
        if ($script:InputEof) { return }
        switch ($ch) {
            "1" { Invoke-AutoSetup; Wait-Enter }
            "2" { Show-MenuQuickFix }
            "3" { Show-MenuSelectStrategy }
            "4" { Show-MenuTests }
            "5" { Show-MenuSettings }
            "6" { Show-MenuUserDomains }
            "7" { Show-MenuService }
            "0" { Clear-ScreenSafe; return }
        }
    }
}

function Show-CliHelp {
    Write-Output @"
z2flowPC v$($script:Z2FLOWPC_VERSION) — Flowseal + bol-van/zapret2 Windows Manager
Репозиторий: $($script:SELF_REPO_URL)

Использование:
  z2flowPC.bat                              Интерактивное меню
  z2flowPC.bat -Auto                        Автонастройка в 1 клик (гибрид + флаги + YT/DC/Steam)
  z2flowPC.bat -FixYoutube                  Быстрая починка YouTube (*.googlevideo.com)
  z2flowPC.bat -FixDiscord                  Быстрая починка Discord (Web/CDN/Файлы/Голос)
  z2flowPC.bat -FixSteam                    Проверка и автопочинка Steam (11 доменов: обход/исключения)
  z2flowPC.bat -FixBoth                     Комплексная починка YouTube + Discord
  z2flowPC.bat -FixAll                      Комплексная починка YouTube + Discord + Steam
  z2flowPC.bat -ProbeFlags                  Автопроверка флагов провайдера (:ip_id=zero и wssize)
  z2flowPC.bat -Apply "general (EXP).bat"   Сконвертировать и запустить стратегию
  z2flowPC.bat -Hybrid [-HybridMode full]   Собрать и включить гибридную стратегию
  z2flowPC.bat -Status                      Текущий статус, версии zapret2 и параметры
  z2flowPC.bat -List                        Список доступных стратегий
  z2flowPC.bat -Games                       Проверка EU-узлов, высоких портов и UDP STUN
  z2flowPC.bat -Google                      Проверка сервисов Google и *.googlevideo.com
  z2flowPC.bat -Probe example.com[:443]     Пробив адреса: напрямую / обычная / игровая
  z2flowPC.bat -AddBypass example.ru        Добавить домен или IP/CIDR в приоритетный обход
  z2flowPC.bat -AddExclude 1.2.3.4          Добавить домен или IP/CIDR в исключения
  z2flowPC.bat -UpdateZapret2               Обновить ядро zapret2 (bol-van/zapret-win-bundle)
  z2flowPC.bat -UpdateFlowseal              Обновить стратегии, листы, фейки и Lua Flowseal
  z2flowPC.bat -UpdateExclude               Обновить список исключений с GitHub
  z2flowPC.bat -UpdateSelf                  Обновить z2flowPC с GitHub
  z2flowPC.bat -CleanOthers                 Закрыть другие сборки zapret/GoodbyeDPI и убрать их из автозапуска
  z2flowPC.bat -Doctor                      Диагностика системы, служб и конфликтов
  z2flowPC.bat -Restart | -Stop | -Remove   Управление службой zapret и драйвером WinDivert
  z2flowPC.bat -Help                        Показать эту справку
"@
}

# ==============================================================================
# ENTRYPOINT & CLI DISPATCH
# ==============================================================================
if ($Help) { Show-CliHelp; exit 0 }
Initialize-Directories
Load-Settings

if ($Status) {
    Update-VersionCacheIfStale
    Write-Output "version=$($script:Z2FLOWPC_VERSION)"
    Write-Output "zapret2_installed=$(if(Test-Zapret2CoreInstalled){1}else{0})"
    Write-Output "zapret2_version=$(Get-LocalZapret2Version)"
    Write-Output "zapret2_latest=$($script:Settings.CachedZapret2Latest)"
    Write-Output "service_state=$(Get-ServiceStateSafe $script:SERVICE_NAME)"
    Write-Output "running=$(if(Test-Winws2Running){1}else{0})"
    Write-Output "strategy=$(Get-ActiveServiceStrategy)"
    Write-Output "youtube_mode=$($script:Settings.YoutubeWsMode)"
    Write-Output "strip_ip_id_zero=$(if($script:Settings.StripIpIdZero){1}else{0})"
    Write-Output "game_filter=$($script:Settings.GameFilterMode)($($script:Settings.GameUdpStrategy))"
    Write-Output "ipset_mode=$($script:Settings.IpsetMode)"
    Write-Output "ttl_mode=$($script:Settings.TtlMode)"
    exit 0
}
if ($Auto)           { Invoke-AutoSetup; exit 0 }
if ($FixYoutube)     { if (Invoke-FixYoutube) { exit 0 } else { exit 1 } }
if ($FixDiscord)     { if (Invoke-FixDiscord) { exit 0 } else { exit 1 } }
if ($FixSteam)       { if (Invoke-FixSteam)   { exit 0 } else { exit 1 } }
if ($FixBoth)        { if (Invoke-FixBoth)    { exit 0 } else { exit 1 } }
if ($FixAll)         { if (Invoke-FixAll)     { exit 0 } else { exit 1 } }
if ($ProbeFlags)     { if (Invoke-ProbeDpiFlags) { exit 0 } else { exit 1 } }
if ($Apply)          { if (Apply-Strategy -StratName $Apply) { exit 0 } else { exit 1 } }
if ($Hybrid) {
    if (-not (Assert-Admin "сборки гибрида")) { exit 1 }
    if (-not (Ensure-AssetsPresent)) { exit 1 }
    $list = if ($HybridMode -eq "full") { @(Get-SortedStrategies | Where-Object { $_ -like 'general*' }) } else { Get-QuickBenchList }
    $sorted = Invoke-BenchBatch -StratList $list
    if (Invoke-AssembleAndTestHybrid -SortedResults $sorted -AutoApply) { exit 0 } else { exit 1 }
}
if ($Games)          { Invoke-GamesCheck; exit 0 }
if ($Google)         { Invoke-GoogleCheck; exit 0 }
if ($Probe)          { Invoke-ProbeTarget -RawTarget $Probe; exit 0 }
if ($AddBypass)      { if (Add-UserBypassEntry $AddBypass) { exit 0 } else { exit 1 } }
if ($AddExclude)     { if (Add-UserExcludeEntry $AddExclude) { exit 0 } else { exit 1 } }
if ($UpdateZapret2)  { if (Update-Zapret2Core) { exit 0 } else { exit 1 } }
if ($UpdateFlowseal) { if (Update-FlowsealAssets) { Invoke-SilentReapply; exit 0 } else { exit 1 } }
if ($UpdateExclude)  { if (Update-ExcludeFromRepo) { Invoke-SilentReapply; exit 0 } else { exit 1 } }
if ($UpdateSelf)     { if (Update-SelfFromGitHub) { exit 0 } else { exit 1 } }
if ($CleanOthers)    {
    if (-not (Assert-Admin "очистки других сборок zapret")) { exit 1 }
    $r = Remove-ForeignZapretInstalls -Force
    if ($r.Count -eq 0) { Write-Host "[OK] Других сборок zapret / GoodbyeDPI не найдено." -ForegroundColor Green }
    exit 0
}
if ($Doctor)         { Invoke-SystemDiagnostics; exit 0 }
if ($List)           { Get-SortedStrategies | ForEach-Object { Write-Output $_ }; exit 0 }
if ($Stop)           { if (Assert-Admin "остановки") { Stop-AllZapret; Write-Host "[OK] Остановлено." -ForegroundColor Green; exit 0 } else { exit 1 } }
if ($Restart)        { if ($script:Settings.ActiveStrategy) { if (Apply-Strategy -StratName $script:Settings.ActiveStrategy) { exit 0 } }; exit 1 }
if ($Remove)         { if (Assert-Admin "удаления") { Stop-AllZapret -RemoveService -RemoveDriver; $script:Settings.ActiveStrategy = ""; Save-Settings; Write-Host "[OK] Удалено." -ForegroundColor Green; exit 0 } else { exit 1 } }

Show-MainMenu
