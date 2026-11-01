<#
.SYNOPSIS
  Packs everything you added to your main MT5 terminal (indicators, EAs,
  scripts, services, include files and chart templates) into one
  "MT5 Kit Installer.exe" for any PC or VPS.

.DESCRIPTION
  Takes from the terminal named by -From (default Fusion) everything in its
  MQL5 folder that MetaQuotes doesn't ship:

    Indicators, Experts,   all except MetaQuotes's folders (Examples, Free
    Scripts, Services      Indicators, Free Robots, Advisors, UnitTests,
                           Market), TradeRelay and compile logs
    Include                top-level .mqh files except MetaQuotes's own; its
                           subfolders are the standard library
    Profiles\Templates     only the "(clean)" *.tpl files, which have no saved
                           drawings

  Files (logs, per-chart panel settings), Libraries, chart profiles, symbol
  sets and Images are left out.

  Zips them and compiles Kit\Installer.cs with the csc.exe that ships with
  Windows (.NET Framework 4), with the zip inside, to
  dist\MT5 Kit Installer.exe. On the other PC, double-click it, tick the MT5
  terminals and press Install. It skips files a terminal already has.

  Run deploy.ps1 first so the terminal has this repo's latest; this script
  warns when it hasn't.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\make-kit.ps1
  Builds the installer from Fusion.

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

$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }
if (-not (Test-Path $csc)) { throw "csc.exe (.NET Framework 4) not found under $env:WINDIR\Microsoft.NET" }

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

# 2. pick what you added, leave out what MetaQuotes ships and TradeRelay
$skipDirs    = 'Examples', 'Free Indicators', 'Free Robots', 'Advisors', 'UnitTests', 'Market', 'TradeRelay'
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
if (Test-Path $templates) { $picked += @(Get-ChildItem $templates -File | Where-Object { $_.Name -like '* (clean).tpl' }) }

# 3. stage MQL5\... + kit.txt in a temp folder and zip it
$stage = Join-Path ([IO.Path]::GetTempPath()) "MT5Kit_build_$PID"
$zip   = "$stage.zip"
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force $stage | Out-Null

$rels = @()
foreach ($f in $picked) {
    $rel = $f.FullName.Substring($mql5.Length + 1)
    $dst = Join-Path $stage "MQL5\$rel"
    New-Item -ItemType Directory -Force (Split-Path $dst) | Out-Null
    Copy-Item $f.FullName $dst
    $rels += $rel
}
# the installer shows the first line
$built = Get-Date -Format 'yyyy-MM-dd HH:mm'
@("Kit built $built from $($source.Name) (build $build), $($rels.Count) files.", '') +
    @($rels | Sort-Object | ForEach-Object { "MQL5\$_" }) | Set-Content (Join-Path $stage 'kit.txt') -Encoding ASCII

if (Test-Path $zip) { Remove-Item $zip -Force }
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($stage, $zip)

# 4. compile the installer with the zip inside
New-Item -ItemType Directory -Force $Out | Out-Null
$exe = Join-Path $Out 'MT5 Kit Installer.exe'
$output = & $csc /nologo /target:winexe /platform:anycpu /optimize+ "/out:$exe" "/resource:$zip,kit.zip" `
    /r:System.IO.Compression.dll /r:System.Windows.Forms.dll /r:System.Drawing.dll (Join-Path $repo 'Kit\Installer.cs')
$ok = $LASTEXITCODE -eq 0
Remove-Item $stage -Recurse -Force
Remove-Item $zip -Force
if (-not $ok) { $output | Write-Host -ForegroundColor Red; throw 'Compiling Kit\Installer.cs failed' }
if ($output) { $output | Write-Host -ForegroundColor Yellow }

# what's in it, by top folder
$rels | Group-Object { ($_ -split '\\')[0] } | Sort-Object Name | ForEach-Object {
    Write-Host ("  {0,-12} {1,3} files" -f $_.Name, $_.Count)
}
Write-Host ("Installer: $exe ({0:N1} MB)" -f ((Get-Item $exe).Length / 1MB)) -ForegroundColor Green
Write-Host 'Copy it to the other PC or VPS and double-click it.'
