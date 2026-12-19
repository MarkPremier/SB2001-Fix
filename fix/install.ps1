# Superbike World Championship 2001 - Windows 10/11 fix installer
# Patches the player's own game files in place. Originals are kept in <game>\_win11fix_backup.
# Works with Windows PowerShell 5.1 (built into Windows 10/11).
param([string]$GameDir = "")

$ErrorActionPreference = "Stop"
$FixDir = $PSScriptRoot

function Say($msg, $color = "Gray") { Write-Host $msg -ForegroundColor $color }
function Ok($msg)   { Say "  [OK]   $msg" "Green" }
function Skip($msg) { Say "  [--]   $msg" "DarkGray" }
function Warn($msg) { Say "  [!!]   $msg" "Yellow" }

function Get-Sha([string]$path) {
    $sha = [Security.Cryptography.SHA256]::Create()
    $fs = [IO.File]::OpenRead($path)
    try { return ([BitConverter]::ToString($sha.ComputeHash($fs)) -replace "-", "").ToLowerInvariant() }
    finally { $fs.Dispose(); $sha.Dispose() }
}
function HexToBytes([string]$hex) {
    $b = New-Object byte[] ($hex.Length / 2)
    for ($i = 0; $i -lt $b.Length; $i++) { $b[$i] = [Convert]::ToByte($hex.Substring($i * 2, 2), 16) }
    return ,$b
}

# ---------------------------------------------------------------- find the game
function Resolve-GameDir([string]$p) {
    if ($p) {
        $p = $p.Trim('"')
        if (Test-Path -LiteralPath $p -PathType Leaf) { $p = [IO.Path]::GetDirectoryName($p) }
        if (Test-Path -LiteralPath (Join-Path $p "SBK2001.exe")) { return (Resolve-Path -LiteralPath $p).Path }
        # Dropped a parent folder? Look one level down.
        $sub = Get-ChildItem -LiteralPath $p -Directory -ErrorAction SilentlyContinue |
               Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName "SBK2001.exe") } | Select-Object -First 1
        if ($sub) { return $sub.FullName }
        return $null
    }
    # Fix folder copied into the game folder?
    $parent = Split-Path -Parent (Split-Path -Parent $FixDir)
    foreach ($c in @((Split-Path -Parent $FixDir), $parent)) {
        if ($c -and (Test-Path -LiteralPath (Join-Path $c "SBK2001.exe"))) { return (Resolve-Path -LiteralPath $c).Path }
    }
    # Installed copy listed in the registry
    foreach ($k in @("HKLM:\SOFTWARE\WOW6432Node\EA SPORTS\Superbike 2001", "HKLM:\SOFTWARE\EA SPORTS\Superbike 2001")) {
        $reg = Get-ItemProperty -LiteralPath $k -ErrorAction SilentlyContinue
        if ($reg -and $reg.Path -and (Test-Path -LiteralPath (Join-Path $reg.Path "SBK2001.exe"))) {
            return (Resolve-Path -LiteralPath $reg.Path).Path
        }
    }
    return $null
}

Say ""
Say "Superbike 2001 - Windows 10/11 fix" "Cyan"
Say "==================================" "Cyan"

$Game = Resolve-GameDir $GameDir
if (-not $Game) {
    Warn "Could not find the game (no SBK2001.exe)."
    Say  "  Drag your Superbike 2001 game folder onto Install-Fix.bat."
    exit 1
}
Say "Game folder: $Game"

if (Get-Process -Name SBK2001 -ErrorAction SilentlyContinue) {
    Warn "Superbike 2001 is running. Close the game and run the installer again."
    exit 1
}

# Need write access (e.g. games installed under Program Files). Re-run elevated if needed.
$probe = Join-Path $Game "_win11fix_write_test.tmp"
try { [IO.File]::WriteAllText($probe, "x"); Remove-Item -LiteralPath $probe -Force }
catch {
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdmin) {
        Say "The game folder is write-protected; asking for administrator rights..." "Yellow"
        $args2 = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -GameDir `"$Game`""
        Start-Process powershell.exe -Verb RunAs -ArgumentList $args2 -Wait
        exit 0
    }
    Warn "Cannot write to the game folder: $($_.Exception.Message)"
    exit 1
}

$Backup = Join-Path $Game "_win11fix_backup"
New-Item -ItemType Directory -Force -Path $Backup | Out-Null
$ManifestPath = Join-Path $Backup "installed.txt"
$created = New-Object System.Collections.Generic.List[string]
if (Test-Path -LiteralPath $ManifestPath) { foreach ($l in Get-Content -LiteralPath $ManifestPath) { if ($l) { $created.Add($l) } } }
function Note-Created([string]$rel) { if (-not $created.Contains($rel)) { $created.Add($rel) } }

function Backup-Once([string]$rel) {
    $src = Join-Path $Game $rel
    $dst = Join-Path $Backup $rel
    if ((Test-Path -LiteralPath $src) -and -not (Test-Path -LiteralPath $dst)) {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
        Copy-Item -LiteralPath $src -Destination $dst
    }
}

# ---------------------------------------------------------------- 1. read-only flags (files copied from CD)
Say ""
Say "1. Clearing read-only flags"
$ro = 0
Get-ChildItem -LiteralPath $Game -Recurse -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
    if ($_.IsReadOnly) { $_.IsReadOnly = $false; $ro++ }
}
if ($ro) { Ok "$ro file(s) made writable" } else { Skip "none were read-only" }

# ---------------------------------------------------------------- 2. binary patches
Say ""
Say "2. Patching game files"

$Patches = @(
    @{ File = "SBK2001.exe"; Why = "no freeze on movies / when the window loses focus"
       Orig = "f43a2e48ea758437de0d25ac6c8fb505cf22f9fbfc51a0072dd3fed3bb124171"
       New  = "5584bcb48a7da95c252ea7fce7da11c03c41d6cbe529213757f31f0ef9c1776d"
       Edits = @(
         @{ Off = 0xDA01;  Old = "0f8599020000"; New = "e99a02000090" },
         @{ Off = 0x18797; Old = "8b06741983f80774288b3d84e042006a0affd7833e0775f733c05f5ec383f806740f8b3d84e042006a0affd7833e0675f733c05f5ec3"
                           New = "bf0700000075014f393e742183ec1c8bcc6a006a006a006a0051ff1518e2420083c41c6a0aff1584e04200ebdb33c05f5ec390909090" }
       ) },
    @{ File = "Mss32.dll"; Why = "Miles no longer loads the game's .mix data files as plugins (Bad Image error)"
       Orig = "3f6a80aa0467f6113ec00bfa376be1ba586a6873fb6d8b8c2dc46b82f2e56f60"
       New  = "b7a5a91b5e3892e55c4da16ecdd8e5054ed57b4f190423d946a39494a6ff1008"
       Edits = @( @{ Off = 0x3E0A6; Old = "6d69"; New = "6e6f" } ) },
    @{ File = "Mixer.dll"; Why = "zeroed heap memory, fixes crash while unpacking data"
       Orig = "bc8bea5d6c6cba4a10ddbfd12bf08ea1877b5f89af36fcc3ab273422634c22fb"
       New  = "5dc2d2968e04c8bcec4b79f785431a76269f04a73ff58c6b24903c3ef9e29000"
       Edits = @( @{ Off = 0x3C31; Old = "00"; New = "08" } ) },
    @{ File = "Shiba.dll"; Why = "bike shadows rendered at 1024x1024 instead of 128x128"
       Orig = "c59420f58ed2df5e792d54bdede38f25e99adc7e3a92c504cbd7c90219f7ba7e"
       New  = "1f3a688ca13b3ea437e20d23a64486e4cfef2555ea6e6521f1d2f4b803105c77"
       Edits = @( @{ Off = 0xBB6C; Old = "8000"; New = "0004" } ) },
    @{ File = "Ichima.dll"; Why = "full bike shadows drawn out to distance 1600 instead of 400 (less pop-in)"
       Orig = "a2ff21925c4990af3708cc5652842b5af293cc815c2fe8547f841ca7ad2f3035"
       New  = "6200542439a140a7315b06bedc1b7be091cf7a14e6e29ff8ddd12d755c0c3267"
       Edits = @( @{ Off = 0x1B5F5; Old = "0000c843"; New = "0000c844" } ) }
)

$exeProblem = $false
foreach ($p in $Patches) {
    $path = Join-Path $Game $p.File
    if (-not (Test-Path -LiteralPath $path)) { Warn "$($p.File) not found - skipped"; if ($p.File -eq "SBK2001.exe") { $exeProblem = $true }; continue }
    $sha = Get-Sha $path
    if ($sha -eq $p.New) { Skip "$($p.File) already patched"; continue }

    $bytes = [IO.File]::ReadAllBytes($path)
    $allOld = $true; $allNew = $true
    foreach ($e in $p.Edits) {
        $old = HexToBytes $e.Old; $new = HexToBytes $e.New
        for ($i = 0; $i -lt $old.Length; $i++) {
            $at = $e.Off + $i
            if ($at -ge $bytes.Length -or $bytes[$at] -ne $old[$i]) { $allOld = $false }
            if ($at -ge $bytes.Length -or $bytes[$at] -ne $new[$i]) { $allNew = $false }
        }
    }
    if ($allNew) { Skip "$($p.File) already patched (different build)"; continue }
    if (-not $allOld) {
        Warn "$($p.File) is a version this fix does not recognise - left unchanged"
        if ($p.File -eq "SBK2001.exe") { $exeProblem = $true }
        continue
    }
    Backup-Once $p.File
    foreach ($e in $p.Edits) {
        $new = HexToBytes $e.New
        [Array]::Copy($new, 0, $bytes, $e.Off, $new.Length)
    }
    [IO.File]::WriteAllBytes($path, $bytes)
    if ($sha -eq $p.Orig -and (Get-Sha $path) -ne $p.New) { Warn "$($p.File) patched but checksum differs - please report this" }
    else { Ok "$($p.File): $($p.Why)" }
}

# ---------------------------------------------------------------- 3. Aureal A3D plugins
Say ""
Say "3. Disabling Aureal A3D sound plugins (cause a hang on the loading screen)"
$milesBak = Join-Path $Backup "Miles"
$moved = 0
foreach ($m in @("Mssa3d.m3d", "Mssa3d2.m3d")) {
    $src = Join-Path $Game "Miles\$m"
    if (Test-Path -LiteralPath $src) {
        New-Item -ItemType Directory -Force -Path $milesBak | Out-Null
        $dst = Join-Path $milesBak $m
        if (Test-Path -LiteralPath $dst) { Remove-Item -LiteralPath $src -Force } else { Move-Item -LiteralPath $src -Destination $dst }
        $moved++
    }
}
if ($moved) { Ok "$moved plugin(s) moved to _win11fix_backup\Miles" } else { Skip "already disabled" }

# ---------------------------------------------------------------- 4. dgVoodoo2
Say ""
Say "4. Installing dgVoodoo2 2.87.6 (DirectX 7 -> Direct3D 11 wrapper)"
$DgvZipName = "dgVoodoo2_87_6.zip"
$DgvZipSha  = "9afa493396feec7108f42a2d97661eef96bbaac5addf0dfb5cfbc3001cd76a0a"
$DgvUrl     = "https://github.com/dege-diosg/dgVoodoo2/releases/download/2.87.6/dgVoodoo2_87_6.zip"
$DgvFiles   = @{ "DDraw.dll"  = "f68cd82bfb585c9b6676c6282b0fac713c9567eae624bc991c5bcfe5881c7bef"
                 "D3DImm.dll" = "85aa1d15d6880dbe927458f6a045a631264ba128528010b7296ec5c3a640e0ac" }

$need = @()
foreach ($f in $DgvFiles.Keys) {
    $t = Join-Path $Game $f
    if (-not (Test-Path -LiteralPath $t) -or (Get-Sha $t) -ne $DgvFiles[$f]) { $need += $f }
}
if (-not $need) { Skip "dgVoodoo2 2.87.6 already installed" }
else {
    $zip = $null
    foreach ($c in @((Join-Path (Split-Path -Parent $FixDir) $DgvZipName), (Join-Path $FixDir $DgvZipName), (Join-Path $Game $DgvZipName))) {
        if ((Test-Path -LiteralPath $c) -and (Get-Sha $c) -eq $DgvZipSha) { $zip = $c; break }
    }
    if (-not $zip) {
        $zip = Join-Path $env:TEMP $DgvZipName
        if (-not ((Test-Path -LiteralPath $zip) -and (Get-Sha $zip) -eq $DgvZipSha)) {
            Say "  Downloading $DgvUrl"
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $old = $ProgressPreference; $ProgressPreference = "SilentlyContinue"
            try { Invoke-WebRequest -Uri $DgvUrl -OutFile $zip -UseBasicParsing }
            catch {
                Warn "Download failed: $($_.Exception.Message)"
                Say  "  Download $DgvZipName yourself from https://github.com/dege-diosg/dgVoodoo2/releases/tag/2.87.6"
                Say  "  put it next to Install-Fix.bat and run the installer again."
                exit 1
            }
            finally { $ProgressPreference = $old }
        }
        if ((Get-Sha $zip) -ne $DgvZipSha) { Remove-Item -LiteralPath $zip -Force; Warn "Downloaded dgVoodoo2 zip failed its checksum - not installed"; exit 1 }
    }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $za = [IO.Compression.ZipFile]::OpenRead($zip)
    try {
        foreach ($f in $need) {
            $entry = $za.Entries | Where-Object { $_.FullName -eq "MS/x86/$f" } | Select-Object -First 1
            if (-not $entry) { throw "MS/x86/$f missing from $DgvZipName" }
            $t = Join-Path $Game $f
            if (Test-Path -LiteralPath $t) { Backup-Once $f } else { Note-Created $f }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $t, $true)
            if ((Get-Sha $t) -ne $DgvFiles[$f]) { throw "$f checksum mismatch after extraction" }
        }
    } finally { $za.Dispose() }
    Ok "DDraw.dll and D3DImm.dll installed"
}

# ---------------------------------------------------------------- 5. dgVoodoo settings
Say ""
Say "5. dgVoodoo2 settings"
$confSrc = Join-Path $FixDir "dgVoodoo.conf"
$confDst = Join-Path $Game "dgVoodoo.conf"
if ((Test-Path -LiteralPath $confDst) -and (Get-Sha $confDst) -eq (Get-Sha $confSrc)) { Skip "dgVoodoo.conf already up to date" }
else {
    if (Test-Path -LiteralPath $confDst) { Backup-Once "dgVoodoo.conf" } else { Note-Created "dgVoodoo.conf" }
    Copy-Item -LiteralPath $confSrc -Destination $confDst -Force
    Ok "full screen (keeps 4:3), 16x filtering, 8x anti-aliasing, no dithering, fast video memory access"
}

# ---------------------------------------------------------------- 6. bike detail distances
# Gfx\Bikes\moto.mix holds details.swi, a small text table of the distances at which bikes
# switch to simpler models. Every afBikeSw distance is multiplied by 4 inside the player's own
# archive; the result is checked against a known checksum before anything is written.
Say ""
Say "6. Bike detail distances (less model pop-in)"
$MotoRel  = "Gfx\Bikes\moto.mix"
$MotoOrig = "7bbc2b1bc18e32dc8a071289e45e589c54c84c1955d3362977a7cdbeda50cde7"
$MotoNew  = "2b35825c5800b72c67f1cded2c428192f0b0269774da28ae44835f5ec29fb0b4"
$motoPath = Join-Path $Game $MotoRel
if (-not (Test-Path -LiteralPath $motoPath)) { Warn "$MotoRel not found - skipped" }
else {
    $msha = Get-Sha $motoPath
    if ($msha -eq $MotoNew) { Skip "moto.mix already updated" }
    elseif ($msha -ne $MotoOrig) { Warn "moto.mix is a version this fix does not recognise - left unchanged" }
    else {
        $d = [IO.File]::ReadAllBytes($motoPath)
        $tocSize  = [BitConverter]::ToUInt32($d, $d.Length - 8)
        $tocStart = $d.Length - 8 - $tocSize
        $entry = -1
        for ($e = $tocStart; $e -lt $d.Length - 8; $e += 0x90) {
            $sb = New-Object System.Text.StringBuilder
            for ($i = 0; $i -lt 0x80; $i++) { $ch = $d[$e + $i] -bxor 0x3A; if ($ch -eq 0) { break }; [void]$sb.Append([char]$ch) }
            if ($sb.ToString() -eq "details.swi") { $entry = $e; break }
        }
        if ($entry -lt 0) { Warn "details.swi not found in moto.mix - left unchanged" }
        else {
            $off  = [BitConverter]::ToUInt32($d, $entry + 0x80)
            $size = [BitConverter]::ToUInt32($d, $entry + 0x84)   # stored size, as in the tested build
            $latin1 = [Text.Encoding]::GetEncoding(28591)
            $inv = [Globalization.CultureInfo]::InvariantCulture
            $lines = $latin1.GetString($d, $off, $size) -split "`n"
            $inBike = $false
            for ($i = 0; $i -lt $lines.Length; $i++) {
                $l = $lines[$i]
                if ($l.StartsWith("afBikeSw")) { $inBike = $true } elseif (-not $l.StartsWith("`t")) { $inBike = $false }
                if ($inBike -and $l -match "^(afBikeSw)?\t([0-9.]+)(\r?)$") {
                    $v = [double]::Parse($Matches[2], $inv)
                    if ($v -gt 0) { $lines[$i] = $Matches[1] + "`t" + ($v * 4).ToString("F6", $inv) + $Matches[3] }
                }
            }
            $newData = $latin1.GetBytes($lines -join "`n")
            $ms = New-Object IO.MemoryStream
            $ms.Write($d, 0, $tocStart)
            $ms.Write($newData, 0, $newData.Length)
            $ms.Write([byte[]](0x20, 0x09, 0x0A), 0, 3)
            $toc = New-Object byte[] ($d.Length - $tocStart)
            [Array]::Copy($d, $tocStart, $toc, 0, $toc.Length)
            $rel = $entry - $tocStart
            [Array]::Copy([BitConverter]::GetBytes([uint32]$tocStart), 0, $toc, $rel + 0x80, 4)
            [Array]::Copy([BitConverter]::GetBytes([uint32]($newData.Length + 3)), 0, $toc, $rel + 0x84, 4)
            [Array]::Copy([BitConverter]::GetBytes([uint32]$newData.Length), 0, $toc, $rel + 0x88, 4)
            [Array]::Copy([BitConverter]::GetBytes([uint32]0), 0, $toc, $rel + 0x8C, 4)
            $ms.Write($toc, 0, $toc.Length)
            $tmp = "$motoPath.win11fix.tmp"
            [IO.File]::WriteAllBytes($tmp, $ms.ToArray())
            if ((Get-Sha $tmp) -ne $MotoNew) { Remove-Item -LiteralPath $tmp -Force; Warn "moto.mix rebuild gave an unexpected result - left unchanged, please report this" }
            else {
                Backup-Once $MotoRel
                Move-Item -LiteralPath $tmp -Destination $motoPath -Force
                Ok "bikes keep full detail 4x further away"
            }
        }
    }
}

# ---------------------------------------------------------------- 7. compatibility flags
Say ""
Say "7. Windows compatibility settings"
$layers = "HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers"
$exe = Join-Path $Game "SBK2001.exe"
$val = (Get-ItemProperty -LiteralPath $layers -ErrorAction SilentlyContinue).$exe
if ($val -and $val -match "FaultTolerantHeap") {
    $newVal = (($val -split "\s+") | Where-Object { $_ -and $_ -ne "FaultTolerantHeap" }) -join " "
    if ($newVal -eq "~" -or -not $newVal) { Remove-ItemProperty -LiteralPath $layers -Name $exe }
    else { Set-ItemProperty -LiteralPath $layers -Name $exe -Value $newVal }
    Ok "removed Fault Tolerant Heap shim (Windows adds it after repeated crashes)"
} else { Skip "nothing to change" }

Set-Content -LiteralPath $ManifestPath -Value $created

Say ""
if ($exeProblem) {
    Warn "SBK2001.exe was not patched. The fix supports the SBK2001.exe that matches"
    Warn "SHA-256 f43a2e48...bb124171 (274,477 bytes, no SafeDisc). Movies and Alt+Tab may freeze"
    Warn "with another version. The original CD's SafeDisc SBK2001.exe does not run on Windows 10/11."
}
Say "Done. Start the game with SBK2001.exe." "Cyan"
Say "To undo everything, drag the game folder onto Uninstall-Fix.bat." "DarkGray"
exit 0
