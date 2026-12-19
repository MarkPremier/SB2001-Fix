# Superbike 2001 - Windows 10/11 fix: undo everything the installer changed.
param([string]$GameDir = "")
$ErrorActionPreference = "Stop"
$FixDir = $PSScriptRoot

function Say($msg, $color = "Gray") { Write-Host $msg -ForegroundColor $color }
function Warn($msg) { Say "  [!!]   $msg" "Yellow" }

$Game = $null
if ($GameDir) {
    $p = $GameDir.Trim('"')
    if (Test-Path -LiteralPath $p -PathType Leaf) { $p = [IO.Path]::GetDirectoryName($p) }
    if (Test-Path -LiteralPath (Join-Path $p "_win11fix_backup")) { $Game = (Resolve-Path -LiteralPath $p).Path }
} else {
    foreach ($c in @((Split-Path -Parent $FixDir), (Split-Path -Parent (Split-Path -Parent $FixDir)))) {
        if ($c -and (Test-Path -LiteralPath (Join-Path $c "_win11fix_backup"))) { $Game = (Resolve-Path -LiteralPath $c).Path; break }
    }
    if (-not $Game) {
        $reg = Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\WOW6432Node\EA SPORTS\Superbike 2001" -ErrorAction SilentlyContinue
        if ($reg -and $reg.Path -and (Test-Path -LiteralPath (Join-Path $reg.Path "_win11fix_backup"))) { $Game = (Resolve-Path -LiteralPath $reg.Path).Path }
    }
}
if (-not $Game) { Warn "No installed fix found. Drag your Superbike 2001 game folder onto Uninstall-Fix.bat."; exit 1 }
if (Get-Process -Name SBK2001 -ErrorAction SilentlyContinue) { Warn "Close Superbike 2001 first."; exit 1 }

$Backup = Join-Path $Game "_win11fix_backup"
Say ""
Say "Removing the Windows 10/11 fix from $Game" "Cyan"

$manifest = Join-Path $Backup "installed.txt"
if (Test-Path -LiteralPath $manifest) {
    foreach ($rel in Get-Content -LiteralPath $manifest) {
        if (-not $rel) { continue }
        $t = Join-Path $Game $rel
        if (Test-Path -LiteralPath $t) { Remove-Item -LiteralPath $t -Force; Say "  removed  $rel" }
    }
}
Get-ChildItem -LiteralPath $Backup -Recurse -File | Where-Object { $_.Name -ne "installed.txt" } | ForEach-Object {
    $rel = $_.FullName.Substring($Backup.Length + 1)
    $dst = Join-Path $Game $rel
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
    Copy-Item -LiteralPath $_.FullName -Destination $dst -Force
    Say "  restored $rel"
}
Remove-Item -LiteralPath $Backup -Recurse -Force
Say "Done. The game is back to how it was before the fix." "Cyan"
exit 0
