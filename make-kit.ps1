<#
.SYNOPSIS
  Packs everything you added to your main MT5 terminal (indicators, EAs,
  scripts, services, include files and chart templates) into a kit that
  installs on any PC or VPS.

.DESCRIPTION
  Takes from the terminal named by -From (default Fusion) everything in its
  MQL5 folder that MetaQuotes doesn't ship:

    Indicators, Experts,   all except MetaQuotes's folders (Examples, Free
    Scripts, Services      Indicators, Free Robots, Advisors, UnitTests,
                           Market) and compile logs
    Include                top-level .mqh files except MetaQuotes's own; its
                           subfolders are the standard library
    Profiles\Templates     *.tpl

  Files (logs, per-chart panel settings), Libraries, chart profiles, symbol
  sets and Images are left out.

  Writes dist\MT5 Kit\ (MQL5\..., install.ps1, Install.cmd, kit.txt) and
  dist\MT5 Kit.zip, replacing the previous kit. On the other PC: unzip, then
  double-click Install.cmd. It installs into every MT5 there and skips what
  each terminal already has (see Kit\install.ps1).

  Run deploy.ps1 first so the terminal has this repo's latest; this script
  warns when it hasn't.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\make-kit.ps1
  Builds the kit from Fusion.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\make-kit.ps1 -From FTMO
  Builds it from the terminal whose install folder name contains "FTMO".
#>
param(
    [string]$From = 'Fusion',
    [string]$Out
)

$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot
if (-not $Out) { $Out = Join-Path $repo 'dist' }

# MT5 terminals, as in deploy.ps1
function Get-Mt5Terminals {
    $root = Join-Path $env:APPDATA 'MetaQuotes\Terminal'
    foreach ($dir in Get-ChildItem $root -Directory) {
        $origin     = Join-Path $dir.FullName 'origin.txt'
        $indicators = Join-Path $dir.FullName 'MQL5\Indicators'
        if (-not (Test-Path $origin) -or -not (Test-Path $indicators)) { continue }
        $install = (Get-Content $origin -Raw).Trim()
        if (-not (Test-Path (Join-Path $install 'terminal64.exe'))) { continue }
        [pscustomobject]@{
            Name    = Split-Path $install -Leaf
            Install = $install
            Mql5    = Join-Path $dir.FullName 'MQL5'
        }
    }
}

# content hash that ignores line endings, as in deploy.ps1
function Get-Hash([string]$path) {
    if (-not (Test-Path $path)) { return $null }
    $text  = [IO.File]::ReadAllText($path) -replace "`r`n", "`n"
    $bytes = [Text.Encoding]::UTF8.GetBytes($text)
    $sha   = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($sha.ComputeHash($bytes)) -replace '-', '' } finally { $sha.Dispose() }
}

$found = @(Get-Mt5Terminals | Where-Object { $_.Name -like "*$From*" })
if ($found.Count -ne 1) {
    $all = (Get-Mt5Terminals | ForEach-Object { $_.Name }) -join ', '
    throw "-From '$From' matches $($found.Count) terminals; pick one of: $all"
}
$source = $found[0]
$mql5   = $source.Mql5
$build  = (Get-Item (Join-Path $source.Install 'terminal64.exe')).VersionInfo.FilePrivatePart
Write-Host "Building the kit from $($source.Name) (build $build)"

# 1. warn when the terminal hasn't got this repo's latest (deploy.ps1 not run)
$repoFiles = @(Get-ChildItem $repo -Filter *.mq5 | ForEach-Object { @{ Repo = $_.FullName; Rel = "Indicators\$($_.Name)" } })
foreach ($sub in 'Scripts', 'Include') {
    $dir = Join-Path $repo $sub
    if (Test-Path $dir) {
        $repoFiles += @(Get-ChildItem $dir -File | Where-Object { $_.Extension -in '.mq5', '.mqh' } |
            ForEach-Object { @{ Repo = $_.FullName; Rel = "$sub\$($_.Name)" } })
    }
}
$stale = @($repoFiles | Where-Object { (Get-Hash $_.Repo) -ne (Get-Hash (Join-Path $mql5 $_.Rel)) })
if ($stale.Count -gt 0) {
    Write-Host "These differ from the repo in $($source.Name). Run deploy.ps1, then build the kit again:" -ForegroundColor Yellow
    $stale | ForEach-Object { Write-Host "    $($_.Rel)" -ForegroundColor Yellow }
}

# 2. pick what you added, leave out what MetaQuotes ships
$skipDirs    = 'Examples', 'Free Indicators', 'Free Robots', 'Advisors', 'UnitTests', 'Market'
$stdIncludes = 'MovingAverages.mqh', 'Object.mqh', 'StdLibErr.mqh', 'VirtualKeys.mqh'

$picked = @()
foreach ($kind in 'Indicators', 'Experts', 'Scripts', 'Services') {
    $dir = Join-Path $mql5 $kind
    if (-not (Test-Path $dir)) { continue }
    $picked += @(Get-ChildItem $dir -Recurse -File | Where-Object {
        $top = ($_.FullName.Substring($dir.Length + 1) -split '\\')[0]
        $_.Extension -ne '.log' -and $skipDirs -notcontains $top
    })
}
$picked += @(Get-ChildItem (Join-Path $mql5 'Include') -File | Where-Object { $_.Extension -eq '.mqh' -and $stdIncludes -notcontains $_.Name })
$templates = Join-Path $mql5 'Profiles\Templates'
if (Test-Path $templates) { $picked += @(Get-ChildItem $templates -File | Where-Object { $_.Extension -eq '.tpl' }) }

# 3. write the kit folder and the zip
$kitDir = Join-Path $Out 'MT5 Kit'
$zip    = Join-Path $Out 'MT5 Kit.zip'
if (Test-Path $kitDir) { Remove-Item $kitDir -Recurse -Force }
New-Item -ItemType Directory -Force $kitDir | Out-Null

$rels = @()
foreach ($f in $picked) {
    $rel = $f.FullName.Substring($mql5.Length + 1)
    $dst = Join-Path $kitDir "MQL5\$rel"
    New-Item -ItemType Directory -Force (Split-Path $dst) | Out-Null
    Copy-Item $f.FullName $dst
    $rels += $rel
}
Copy-Item (Join-Path $repo 'Kit\install.ps1'), (Join-Path $repo 'Kit\Install.cmd') $kitDir

$built = Get-Date -Format 'yyyy-MM-dd HH:mm'
@(
    "MT5 kit built $built from $($source.Name) (build $build), $($rels.Count) files."
    'Unzip it anywhere and double-click Install.cmd. It installs these files into every MT5 terminal'
    'on the PC and skips what each terminal already has. Install.cmd -DryRun only lists, -Update'
    'also replaces files that differ from the kit.'
    ''
) + @($rels | Sort-Object | ForEach-Object { "MQL5\$_" }) | Set-Content (Join-Path $kitDir 'kit.txt') -Encoding ASCII

if (Test-Path $zip) { Remove-Item $zip -Force }
Compress-Archive -LiteralPath $kitDir -DestinationPath $zip

# what's in it, by top folder
$rels | Group-Object { ($_ -split '\\')[0] } | Sort-Object Name | ForEach-Object {
    Write-Host ("  {0,-12} {1,3} files" -f $_.Name, $_.Count)
}
Write-Host "Kit: $kitDir"
Write-Host "Zip: $zip" -ForegroundColor Green
Write-Host 'Copy the zip to the other PC or VPS, unzip it and double-click Install.cmd.'
