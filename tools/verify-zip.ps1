# Checks a release zip before upload (the pipeline's verifyPackage stage): one top-level StandingOrders_Mail\
# folder, the .toc's version filled in, every file the .toc lists present, and no dev files.
#   powershell -File tools/verify-zip.ps1 [dist\StandingOrders_Mail-1.2.3.zip]   (default: the newest zip in dist)
param([string]$Zip)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression.FileSystem
if (-not $Zip) { $Zip = (Get-ChildItem (Join-Path (Split-Path $PSScriptRoot -Parent) "dist") -Filter *.zip | Sort-Object LastWriteTime | Select-Object -Last 1).FullName }
if (-not $Zip) { throw "No zip in dist\" }

$z = [IO.Compression.ZipFile]::OpenRead($Zip)
$problems = @()
try {
    $names = @($z.Entries | ForEach-Object { $_.FullName })
    $tops = @($names | ForEach-Object { ($_ -split '/')[0] } | Sort-Object -Unique)
    if ($tops.Count -ne 1 -or $tops[0] -ne "StandingOrders_Mail") { $problems += "top-level folders: $($tops -join ', ') (want only StandingOrders_Mail)" }
    if ($names | Where-Object { $_ -match '\\' }) { $problems += "backslashes in entry names" }
    if ($names | Where-Object { $_ -match '^StandingOrders_Mail/(Tests|tools|docs)/' }) { $problems += "dev files in the zip" }
    if ($names | Where-Object { $_ -match '/DemoShots\.lua$' }) { $problems += "DemoShots.lua in the zip (the demo's dev-only screenshot mode)" }

    $tocEntry = $z.GetEntry("StandingOrders_Mail/StandingOrders_Mail.toc")
    if (-not $tocEntry) { $problems += "no StandingOrders_Mail/StandingOrders_Mail.toc" } else {
        $reader = New-Object IO.StreamReader($tocEntry.Open())
        $toc = $reader.ReadToEnd(); $reader.Dispose()
        if ($toc -match '@project-version@') { $problems += ".toc version not filled in" }
        if ($toc -match 'do-not-package|DemoShots') { $problems += ".toc still loads the dev-only DemoShots.lua" }
        $version = [regex]::Match($toc, '(?m)^## Version:\s*(.+)$').Groups[1].Value.Trim()
        foreach ($line in ($toc -split "`r?`n")) {
            $f = $line.Trim()
            if ($f -and -not $f.StartsWith("#")) {
                if ($names -notcontains ("StandingOrders_Mail/" + $f.Replace('\', '/'))) { $problems += "listed in .toc but missing: $f" }
            }
        }
    }
} finally { $z.Dispose() }

if ($problems.Count) { $problems | ForEach-Object { Write-Host "FAIL  $_" }; exit 1 }
Write-Host "zip ok: $Zip (version $version, $($names.Count) files)"
