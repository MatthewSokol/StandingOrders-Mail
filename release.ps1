# Builds the CurseForge upload: dist\StandingOrders_Mail-<version>.zip with one top-level StandingOrders_Mail\ folder
# (the addon files, without Tests\). The version comes from the vX.Y.Z tag on HEAD and fills the .toc's @project-version@. Zip entries use forward slashes, which
# Compress-Archive on Windows PowerShell 5.1 doesn't. Every entry is dated 00:00 UTC of today, like the
# commits, so the zip doesn't show when you worked.
# Test build from an untagged commit: -Version 1.2.3-test
param([string]$Version)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

$root = $PSScriptRoot
$src = Join-Path $root "StandingOrders_Mail"
# The release tag on HEAD gives the version (v1.2.3 -> 1.2.3). git's stderr must not stop the script.
$tag = $null
if (-not $Version) {
    $ErrorActionPreference = "Continue"
    $tag = git -C $root describe --tags --exact-match --match "v[0-9]*" 2>$null
    $ErrorActionPreference = "Stop"
    if (-not $tag) { throw "HEAD has no release tag. Tag the release on main first (git tag vX.Y.Z), or pass -Version for a test build." }
    $Version = $tag -replace '^v', ''
}
$tocVersion = if ($tag) { $tag } else { $Version }

$dist = Join-Path $root "dist"
New-Item -ItemType Directory -Force $dist | Out-Null
$zipPath = Join-Path $dist "StandingOrders_Mail-$version.zip"
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }

# Tests\ holds the offline specs (Mechanic's sandbox.test): players don't need them. LICENSE.txt is
# already in the addon folder. DemoShots.lua is the demo's dev-only screenshot mode: never shipped (its
# #@do-not-package@ block in the .toc is stripped below too).
$files = @(Get-ChildItem $src -Recurse -File | Where-Object { $_.FullName -notmatch '[\\/]Tests[\\/]' -and $_.Name -ne 'DemoShots.lua' } | ForEach-Object {
    @{ Path = $_.FullName; Entry = "StandingOrders_Mail/" + $_.FullName.Substring($src.Length + 1).Replace('\', '/') }
})

$stamp = [DateTimeOffset]::new([DateTime]::UtcNow.Date, [TimeSpan]::Zero)
$zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($f in $files) {
        $entry = $zip.CreateEntry($f.Entry, [System.IO.Compression.CompressionLevel]::Optimal)
        $entry.LastWriteTime = $stamp
        $out = $entry.Open()
        $in = [System.IO.File]::OpenRead($f.Path)
        try {
            if ($f.Path -like '*.toc') {
                $bytes = [Text.Encoding]::UTF8.GetBytes([string]([IO.File]::ReadAllText($f.Path).Replace("@project-version@", $tocVersion) -replace '(?s)#@do-not-package@.*?#@end-do-not-package@\r?\n', ""))
                $out.Write($bytes, 0, $bytes.Length)
            } else { $in.CopyTo($out) }
        } finally { $in.Dispose(); $out.Dispose() }
    }
} finally { $zip.Dispose() }
Write-Host "Built $zipPath ($($files.Count) files)"
