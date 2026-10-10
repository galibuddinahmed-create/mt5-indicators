<#
.SYNOPSIS
  Installs the indicators in this repo into every MT5 terminal on this PC,
  compiles them there, and brings the compiled .ex5 back into the repo.

.DESCRIPTION
  This folder is the master copy. For each .mq5 in it (or only the ones
  given with -Name):

    1. Skips it if every terminal and Documents already have this exact
       source and a compiled .ex5 (use -Rebuild to compile anyway).
    2. Stops if a copy in Documents or a terminal is different AND newer
       than the repo file: that is an edit made outside the repo, and
       deploying would overwrite it. Copy that file into the repo first,
       or pass -Force to overwrite it.
    3. Copies it to MQL5\Indicators of every MT5 terminal found under
       %APPDATA%\MetaQuotes\Terminal and compiles it with that terminal's
       MetaEditor64.exe.
    4. If every terminal compiled with 0 errors, copies the .ex5 back into
       the repo, and the .mq5 + .ex5 into Documents.

  It never commits or pushes; do that afterwards with git.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\deploy.ps1
  Deploys every indicator whose source changed.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\deploy.ps1 -Name TrendPatternScanner -Rebuild
  Recompiles one indicator everywhere even if nothing changed.
#>
param(
    [string[]]$Name,
    [switch]$Rebuild,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
$repo      = $PSScriptRoot
$documents = [Environment]::GetFolderPath('MyDocuments')

# MT5 terminals: data folders whose install folder has MetaEditor64.exe
# (MT4 installs have metaeditor.exe and no MQL5 folder, so they are skipped)
function Get-Mt5Terminals {
    $root = Join-Path $env:APPDATA 'MetaQuotes\Terminal'
    foreach ($dir in Get-ChildItem $root -Directory) {
        $origin     = Join-Path $dir.FullName 'origin.txt'
        $indicators = Join-Path $dir.FullName 'MQL5\Indicators'
        if (-not (Test-Path $origin) -or -not (Test-Path $indicators)) { continue }
        $install = (Get-Content $origin -Raw).Trim()
        $editor  = Join-Path $install 'MetaEditor64.exe'
        if (-not (Test-Path $editor)) { continue }
        [pscustomobject]@{
            Name       = Split-Path $install -Leaf
            Indicators = $indicators
            Editor     = $editor
        }
    }
}

function Get-Hash([string]$path) {
    if (Test-Path $path) { (Get-FileHash $path -Algorithm SHA256).Hash } else { $null }
}

$terminals = @(Get-Mt5Terminals)
if ($terminals.Count -eq 0) { throw "No MT5 terminals found under $env:APPDATA\MetaQuotes\Terminal" }

$sources = @(Get-ChildItem $repo -Filter *.mq5 | Where-Object { -not $Name -or $Name -contains $_.BaseName })
if ($sources.Count -eq 0) { throw "No matching .mq5 files in $repo" }

Write-Host ("Terminals: " + (($terminals | ForEach-Object { $_.Name }) -join ', '))

$summary = @()
$failed  = $false

foreach ($src in $sources) {
    $base    = $src.BaseName
    $srcHash = Get-Hash $src.FullName
    $copies  = @($terminals | ForEach-Object { Join-Path $_.Indicators "$base.mq5" }) + (Join-Path $documents "$base.mq5")

    # 1. anything to do?
    $upToDate = $true
    foreach ($t in $terminals) {
        $dst = Join-Path $t.Indicators "$base.mq5"
        if ((Get-Hash $dst) -ne $srcHash -or -not (Test-Path (Join-Path $t.Indicators "$base.ex5"))) { $upToDate = $false }
    }
    if ((Get-Hash (Join-Path $documents "$base.mq5")) -ne $srcHash) { $upToDate = $false }
    if ($upToDate -and -not $Rebuild) {
        Write-Host "$base : up to date, skipped"
        continue
    }

    # 2. don't overwrite edits made outside the repo
    $outside = @($copies | Where-Object {
        (Test-Path $_) -and (Get-Hash $_) -ne $srcHash -and (Get-Item $_).LastWriteTime -gt $src.LastWriteTime
    })
    if ($outside.Count -gt 0 -and -not $Force) {
        Write-Host "$base : NOT deployed - newer, different copies exist outside the repo:" -ForegroundColor Yellow
        $outside | ForEach-Object { Write-Host "    $_" -ForegroundColor Yellow }
        Write-Host "    Copy the one you want to keep into the repo, or rerun with -Force to overwrite them." -ForegroundColor Yellow
        $failed = $true
        continue
    }

    # 3. copy + compile in every terminal
    $allOk = $true
    foreach ($t in $terminals) {
        $dst = Join-Path $t.Indicators "$base.mq5"
        $log = Join-Path $t.Indicators "$base.log"
        Copy-Item $src.FullName $dst -Force
        if (Test-Path $log) { Remove-Item $log -Force }

        Start-Process -FilePath $t.Editor -ArgumentList "/compile:`"$dst`"", '/log' -Wait -WindowStyle Hidden

        $result = 'no compile log written'
        $lines  = @()
        if (Test-Path $log) {
            $lines  = @(Get-Content $log -Encoding Unicode)
            $last   = $lines | Where-Object { $_ -match '^Result:' } | Select-Object -Last 1
            if ($last) { $result = $last }
        }
        $ok = $result -match '^Result: 0 errors'
        if (-not $ok) {
            $allOk = $false
            $lines | Where-Object { $_ -match ' : error ' } | ForEach-Object { Write-Host "    $_" -ForegroundColor Red }
        }
        $summary += [pscustomobject]@{ Indicator = $base; Terminal = $t.Name; Result = $result }
    }

    # 4. bring the compiled file back
    if ($allOk) {
        $ex5 = Join-Path $terminals[0].Indicators "$base.ex5"
        Copy-Item $ex5 (Join-Path $repo "$base.ex5") -Force
        Copy-Item $src.FullName (Join-Path $documents "$base.mq5") -Force
        Copy-Item $ex5 (Join-Path $documents "$base.ex5") -Force
    }
    else {
        $failed = $true
    }
}

if ($summary.Count -gt 0) { $summary | Format-Table -AutoSize | Out-String | Write-Host }

if ($failed) {
    Write-Host 'Finished with problems (see above). Nothing was copied back for the indicators that failed.' -ForegroundColor Red
    exit 1
}
Write-Host 'Done. Next: git add -A; git commit -m "..."; git push' -ForegroundColor Green
