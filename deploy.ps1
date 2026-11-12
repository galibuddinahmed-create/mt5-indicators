<#
.SYNOPSIS
  Installs the indicators in this repo into every MT5 terminal on this PC,
  compiles them there, and brings the compiled .ex5 back into the repo.

.DESCRIPTION
  This folder is the master copy: indicators in the root, scripts in
  Scripts\, expert advisors in Experts\, shared include files in Include\.
  Include files are copied to MQL5\Include of every terminal first; a
  changed one makes every source that #includes it recompile. Then for
  each .mq5 (or only the ones given with -Name), deployed to
  MQL5\Indicators, MQL5\Scripts or MQL5\Experts:

    1. Skips it if every terminal and Documents already have this source
       and a compiled .ex5 (use -Rebuild to compile anyway). Sources are
       compared ignoring line endings, since git may check files out
       with CRLF.
    2. Stops if a copy in Documents or a terminal was edited outside the
       repo, because deploying would overwrite that edit. An outside edit
       is a copy that differs from the version this script last deployed
       (recorded per PC in .deployed). With no record yet, it is a copy
       that differs and is newer than the repo file. Copy the edit into
       the repo first, or pass -Force to overwrite it.
    3. Copies it to that MQL5 folder of every MT5 terminal found under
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
# "powershell -File" passes -Name A,B as one string
if ($Name) { $Name = @($Name | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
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
            Mql5       = Join-Path $dir.FullName 'MQL5'
            Indicators = $indicators
            Editor     = $editor
        }
    }
}

# content hash that ignores line endings and encoding, so a CRLF checkout
# and an LF copy of the same source compare equal
function Get-Hash([string]$path) {
    if (-not (Test-Path $path)) { return $null }
    $text  = [IO.File]::ReadAllText($path) -replace "`r`n", "`n"
    $bytes = [Text.Encoding]::UTF8.GetBytes($text)
    $sha   = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($sha.ComputeHash($bytes)) -replace '-', '' } finally { $sha.Dispose() }
}

# last deployed source hash per indicator on this PC ("name<TAB>hash" lines)
$stateFile = Join-Path $repo '.deployed'
$state = @{}
if (Test-Path $stateFile) {
    foreach ($line in Get-Content $stateFile) {
        $parts = $line -split "`t"
        if ($parts.Count -eq 2) { $state[$parts[0]] = $parts[1] }
    }
}

function Save-State {
    $state.GetEnumerator() | Sort-Object Name | ForEach-Object { "$($_.Name)`t$($_.Value)" } |
        Set-Content $stateFile -Encoding ASCII
}

$terminals = @(Get-Mt5Terminals)
if ($terminals.Count -eq 0) { throw "No MT5 terminals found under $env:APPDATA\MetaQuotes\Terminal" }

# indicators sit in the repo root, scripts in Scripts\, expert advisors in
# Experts\; each goes to the same-named folder under MQL5 in every terminal
$sources = @(Get-ChildItem $repo -Filter *.mq5 | ForEach-Object { [pscustomobject]@{ File = $_; Kind = 'Indicators' } })
foreach ($kind in 'Scripts', 'Experts') {
    $kindDir = Join-Path $repo $kind
    if (Test-Path $kindDir) {
        $sources += @(Get-ChildItem $kindDir -Filter *.mq5 | ForEach-Object { [pscustomobject]@{ File = $_; Kind = $kind } })
    }
}
$sources = @($sources | Where-Object { -not $Name -or $Name -contains $_.File.BaseName })
if ($sources.Count -eq 0) { throw "No matching .mq5 files in $repo" }

Write-Host ("Terminals: " + (($terminals | ForEach-Object { $_.Name }) -join ', '))

$summary = @()
$failed  = $false

# 0. shared include files (Include\*.mqh -> MQL5\Include of every terminal).
#    Sources that #include a changed file are recompiled below.
$changedIncludes = @()
$blockedIncludes = @()
$includeDir = Join-Path $repo 'Include'
if (Test-Path $includeDir) {
    foreach ($inc in Get-ChildItem $includeDir -Filter *.mqh) {
        $key    = "Include/$($inc.Name)"
        $incHash = Get-Hash $inc.FullName
        $copies = @($terminals | ForEach-Object { Join-Path $_.Mql5 "Include\$($inc.Name)" }) + (Join-Path $documents $inc.Name)
        $stale  = @($copies | Where-Object { (Get-Hash $_) -ne $incHash })
        if ($stale.Count -eq 0) { $state[$key] = $incHash; continue }

        $known   = $state[$key]
        $outside = @($stale | Where-Object {
            $h = Get-Hash $_
            $h -and $(if ($known) { $h -ne $known } else { (Get-Item $_).LastWriteTime -gt $inc.LastWriteTime })
        })
        if ($outside.Count -gt 0 -and -not $Force) {
            Write-Host "$($inc.Name) : NOT deployed - these copies were edited outside the repo since the last deploy:" -ForegroundColor Yellow
            $outside | ForEach-Object { Write-Host "    $_" -ForegroundColor Yellow }
            Write-Host "    Copy the one you want to keep into the repo, or rerun with -Force to overwrite them." -ForegroundColor Yellow
            $blockedIncludes += $inc.Name
            $failed = $true
            continue
        }
        $stale | ForEach-Object { Copy-Item $inc.FullName $_ -Force }
        $state[$key] = $incHash
        $changedIncludes += $inc.Name
        Write-Host "$($inc.Name) : copied to every terminal"
    }
}

foreach ($item in $sources) {
    $src     = $item.File
    $base    = $src.BaseName
    $srcHash = Get-Hash $src.FullName
    $dirs    = @($terminals | ForEach-Object { Join-Path $_.Mql5 $item.Kind })
    $copies  = @($dirs | ForEach-Object { Join-Path $_ "$base.mq5" }) + (Join-Path $documents "$base.mq5")
    $text    = [IO.File]::ReadAllText($src.FullName)
    $uses    = { param($names) @($names | Where-Object { $text.Contains("<$_>") }) }

    if ((& $uses $blockedIncludes).Count -gt 0) {
        Write-Host "$base : NOT deployed - it uses an include that wasn't deployed (see above)" -ForegroundColor Yellow
        $failed = $true
        continue
    }

    # 1. anything to do?
    $upToDate = (& $uses $changedIncludes).Count -eq 0
    foreach ($d in $dirs) {
        $dst = Join-Path $d "$base.mq5"
        if ((Get-Hash $dst) -ne $srcHash -or -not (Test-Path (Join-Path $d "$base.ex5"))) { $upToDate = $false }
    }
    if ((Get-Hash (Join-Path $documents "$base.mq5")) -ne $srcHash) { $upToDate = $false }
    if ($upToDate -and -not $Rebuild) {
        $state[$base] = $srcHash
        Write-Host "$base : up to date, skipped"
        continue
    }

    # 2. don't overwrite edits made outside the repo
    $known   = $state[$base]
    $outside = @($copies | Where-Object {
        $h = Get-Hash $_
        $h -and $h -ne $srcHash -and $(if ($known) { $h -ne $known } else { (Get-Item $_).LastWriteTime -gt $src.LastWriteTime })
    })
    if ($outside.Count -gt 0 -and -not $Force) {
        Write-Host "$base : NOT deployed - these copies were edited outside the repo since the last deploy:" -ForegroundColor Yellow
        $outside | ForEach-Object { Write-Host "    $_" -ForegroundColor Yellow }
        Write-Host "    Copy the one you want to keep into the repo, or rerun with -Force to overwrite them." -ForegroundColor Yellow
        $failed = $true
        continue
    }

    # 3. copy + compile in every terminal
    $allOk = $true
    foreach ($t in $terminals) {
        $dir = Join-Path $t.Mql5 $item.Kind
        $dst = Join-Path $dir "$base.mq5"
        $log = Join-Path $dir "$base.log"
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
        $ex5 = Join-Path $dirs[0] "$base.ex5"
        Copy-Item $ex5 (Join-Path $src.DirectoryName "$base.ex5") -Force
        Copy-Item $src.FullName (Join-Path $documents "$base.mq5") -Force
        Copy-Item $ex5 (Join-Path $documents "$base.ex5") -Force
        $state[$base] = $srcHash
    }
    else {
        $failed = $true
    }
}

Save-State
if ($summary.Count -gt 0) { $summary | Format-Table -AutoSize | Out-String | Write-Host }

if ($failed) {
    Write-Host 'Finished with problems (see above). Nothing was copied back for the indicators that failed.' -ForegroundColor Red
    exit 1
}
Write-Host 'Done. Next: git add -A; git commit -m "..."; git push' -ForegroundColor Green
