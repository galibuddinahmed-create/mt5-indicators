<#
.SYNOPSIS
  Installs this kit (indicators, EAs, scripts, services, include files and
  chart templates) into every MetaTrader 5 terminal on this PC, skipping
  whatever a terminal already has.

.DESCRIPTION
  make-kit.ps1 built the kit from one terminal's MQL5 folder (kit.txt says
  which); the MQL5 folder next to this script mirrors it. For every MT5
  terminal on this PC:

    1. Copies each kit file the terminal doesn't have yet. Files it already
       has are left alone; -Update replaces the ones that differ from the kit.
       A program's .ex5 is never compared, since each terminal compiles its own.
    2. Compiles each program that got a file with that terminal's
       MetaEditor64.exe, so the .ex5 matches the terminal's build. If that
       fails (an older build, or no MetaEditor), the kit's .ex5 is put back.

  Terminals are the data folders under %APPDATA%\MetaQuotes\Terminal, which
  MT5 makes the first time a terminal starts, and portable installs (MQL5
  inside the install folder). MT4 is skipped. A terminal that has never been
  started is reported: start it once, then run this again.

.EXAMPLE
  Double-click Install.cmd
  Installs everything that's missing.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\install.ps1 -DryRun
  Lists what would be installed, changes nothing.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\install.ps1 -Update
  Also replaces files that differ from the kit (older versions, edited templates).
#>
param(
    [switch]$DryRun,
    [switch]$Update,
    [string]$DataFolder
)

$ErrorActionPreference = 'Stop'
$kit = Join-Path $PSScriptRoot 'MQL5'
if (-not (Test-Path $kit)) { throw "No MQL5 folder next to install.ps1. Build the kit with make-kit.ps1." }

# install folder -> its MetaEditor64.exe, or $null
function Get-Editor([string]$install) {
    $editor = Join-Path $install 'MetaEditor64.exe'
    if (Test-Path $editor) { $editor } else { $null }
}

# MT5 data folders: the ones MT5 made under %APPDATA% (origin.txt names the
# install folder) and portable installs. MT4 has terminal.exe and MQL4, so
# neither check matches it.
function Get-Mt5Terminals {
    $installed = @{}
    $root = Join-Path $env:APPDATA 'MetaQuotes\Terminal'
    if (Test-Path $root) {
        foreach ($dir in Get-ChildItem $root -Directory) {
            $origin = Join-Path $dir.FullName 'origin.txt'
            $mql5   = Join-Path $dir.FullName 'MQL5'
            if (-not (Test-Path $origin) -or -not (Test-Path (Join-Path $mql5 'Indicators'))) { continue }
            $install = (Get-Content $origin -Raw).Trim().TrimEnd('\')
            $installed[$install.ToLower()] = $true
            [pscustomobject]@{ Name = Split-Path $install -Leaf; Mql5 = $mql5; Editor = Get-Editor $install }
        }
    }

    $roots = @($env:ProgramFiles, ${env:ProgramFiles(x86)}) | Where-Object { $_ -and (Test-Path $_) }
    foreach ($dir in Get-ChildItem $roots -Directory -ErrorAction SilentlyContinue) {
        if (-not (Test-Path (Join-Path $dir.FullName 'terminal64.exe'))) { continue }
        if ($installed[$dir.FullName.TrimEnd('\').ToLower()]) { continue }
        $mql5 = Join-Path $dir.FullName 'MQL5'
        if (Test-Path (Join-Path $mql5 'Indicators')) {
            [pscustomobject]@{ Name = "$($dir.Name) (portable)"; Mql5 = $mql5; Editor = Get-Editor $dir.FullName }
        }
        else {
            Write-Host "$($dir.Name) : never started, so it has no data folder yet. Start it once, then run this again." -ForegroundColor Yellow
        }
    }
}

# what a file belongs to, for the report: a program (X.mq5 + X.ex5 = X),
# a program's own folder (Experts\QuickLot Panel\), or a template
function Get-ItemName([string]$rel) {
    $parts = $rel -split '\\'
    if ($parts[0] -ne 'Profiles' -and $parts.Count -gt 2) { return "$($parts[0])\$($parts[1])\" }
    $rel -replace '\.(mq5|ex5)$', ''
}

function Test-SameFile([string]$a, [string]$b) {
    (Get-FileHash $a).Hash -eq (Get-FileHash $b).Hash
}

if ($DataFolder) {
    $DataFolder = $DataFolder.TrimEnd('\')
    $mql5 = Join-Path $DataFolder 'MQL5'
    if (-not (Test-Path $mql5)) { throw "No MQL5 folder in $DataFolder" }
    $origin  = Join-Path $DataFolder 'origin.txt'
    $install = if (Test-Path $origin) { (Get-Content $origin -Raw).Trim() } else { $DataFolder }
    $terminals = @([pscustomobject]@{ Name = Split-Path $DataFolder -Leaf; Mql5 = $mql5; Editor = Get-Editor $install })
}
else {
    $terminals = @(Get-Mt5Terminals)
}
if ($terminals.Count -eq 0) { throw "No MT5 terminals found. Start each MT5 once so it makes its data folder, then run this again." }

$files    = @(Get-ChildItem $kit -Recurse -File | ForEach-Object { $_.FullName.Substring($kit.Length + 1) })
$kitText  = Get-Content (Join-Path $PSScriptRoot 'kit.txt') -TotalCount 1 -ErrorAction SilentlyContinue
# programs: a .mq5 with its compiled .ex5 beside it in the kit
$programs = @($files | Where-Object { $_ -match '\.mq5$' -and $files -contains ($_ -replace '\.mq5$', '.ex5') })

if ($kitText) { Write-Host $kitText }
Write-Host ("Terminals: " + (($terminals | ForEach-Object { $_.Name }) -join ', '))
if ($DryRun) { Write-Host 'Dry run: nothing is copied or compiled.' -ForegroundColor Cyan }

$summary    = @()
$failed     = $false
$newService = $false

foreach ($t in $terminals) {
    Write-Host ''
    $copied  = @()
    $differ  = @()
    $present = 0

    # 1. copy what's missing
    foreach ($rel in $files) {
        $src = Join-Path $kit $rel
        $dst = Join-Path $t.Mql5 $rel
        if (Test-Path $dst) {
            $isEx5 = $rel -match '\.ex5$' -and $programs -contains ($rel -replace '\.ex5$', '.mq5')
            if ($isEx5 -or (Test-SameFile $src $dst)) { $present++; continue }
            if (-not $Update) { $differ += $rel; continue }
        }
        if (-not $DryRun) {
            New-Item -ItemType Directory -Force (Split-Path $dst) | Out-Null
            Copy-Item $src $dst -Force
        }
        $copied += $rel
    }

    $items = @($copied | ForEach-Object { Get-ItemName $_ } | Select-Object -Unique)
    if ($items.Count -eq 0) {
        Write-Host "$($t.Name) : nothing to install"
    }
    else {
        Write-Host ("$($t.Name) : " + $(if ($DryRun) { 'would install' } else { 'installed' }))
        $items | ForEach-Object { Write-Host "    + $_" -ForegroundColor Green }
    }
    if ($differ.Count -gt 0) {
        Write-Host "    These differ from the kit and were left alone (-Update replaces them):" -ForegroundColor Yellow
        $differ | ForEach-Object { Get-ItemName $_ } | Select-Object -Unique | ForEach-Object { Write-Host "    ~ $_" -ForegroundColor Yellow }
    }
    if ($copied | Where-Object { $_ -like 'Services\*' }) { $newService = $true }

    # 2. compile the programs that got a file, with this terminal's MetaEditor
    $toCompile = @($programs | Where-Object { $copied -contains $_ -or $copied -contains ($_ -replace '\.mq5$', '.ex5') })
    $problems  = @()
    if ($toCompile.Count -gt 0 -and -not $t.Editor -and -not $DryRun) {
        Write-Host "    no MetaEditor64.exe here, so the kit's .ex5 files are used as they are" -ForegroundColor Yellow
        $toCompile = @()
    }
    foreach ($prog in $toCompile) {
        if ($DryRun) { continue }
        $dst = Join-Path $t.Mql5 $prog
        $ex5 = $dst -replace '\.mq5$', '.ex5'
        $log = $dst -replace '\.mq5$', '.log'
        if (Test-Path $log) { Remove-Item $log -Force }
        Start-Process -FilePath $t.Editor -ArgumentList "/compile:`"$dst`"", '/log' -Wait -WindowStyle Hidden
        $result = 'no compile log written'
        if (Test-Path $log) {
            $last = Get-Content $log -Encoding Unicode | Where-Object { $_ -match '^Result:' } | Select-Object -Last 1
            if ($last) { $result = $last }
        }
        if ($result -notmatch '^Result: 0 errors') {
            # a failed compile deletes the .ex5; the kit's one may still run here
            Copy-Item (Join-Path $kit ($prog -replace '\.mq5$', '.ex5')) $ex5 -Force
            Write-Host "    ! $(Get-ItemName $prog): $result. Kept the kit's .ex5; if it won't load, update MT5 (Help > Check Desktop Updates) and run this again." -ForegroundColor Red
            $problems += Get-ItemName $prog
            $failed = $true
        }
    }
    if ($toCompile.Count -gt 0) {
        $ok = $toCompile.Count - $problems.Count
        if ($DryRun) { Write-Host "    would compile $($toCompile.Count) program(s)" }
        elseif ($ok -gt 0) { Write-Host "    compiled $ok program(s) with 0 errors" }
    }

    $summary += [pscustomobject]@{
        Terminal        = $t.Name
        Installed       = $items.Count
        'Already there' = $present
        'Left alone'    = @($differ | ForEach-Object { Get-ItemName $_ } | Select-Object -Unique).Count
        'Compile failed'= $problems -join ', '
    }
}

Write-Host ''
$summary | Format-Table -AutoSize | Out-String | Write-Host

if (-not $DryRun -and ($summary | Where-Object { $_.Installed -gt 0 })) {
    Write-Host 'Restart MT5 (or right-click the Navigator > Refresh) to see the new files; new templates show after a restart.'
    if ($newService) { Write-Host 'Services start by hand once: Navigator > Services > right-click the service > Start.' }
}
if ($failed) {
    Write-Host 'Finished with problems (see above).' -ForegroundColor Red
    exit 1
}
Write-Host 'Done.' -ForegroundColor Green
