# Copies the Standing Orders: Mail addon into the WoW Forever AddOns folder (overwriting the installed copy).
param(
    [string]$WowRoot = "C:\Program Files (x86)\World of Warcraft"
)

$src = Join-Path $PSScriptRoot "StandingOrders_Mail"
$addons = Join-Path $WowRoot "_forever_\Interface\AddOns"
if (-not (Test-Path $addons)) {
    Write-Error "AddOns folder not found: $addons  (pass -WowRoot to point at your install)"
    exit 1
}

$dst = Join-Path $addons "StandingOrders_Mail"
New-Item -ItemType Directory -Force $dst | Out-Null
Copy-Item -Path (Join-Path $src "*") -Destination $dst -Recurse -Force -Exclude "Tests"

# Fill the .toc's @project-version@ the way the BigWigs packager does from the release tag.
$version = git -C $PSScriptRoot describe --tags --always --dirty 2>$null
if (-not $version) { $version = "dev" }
Get-ChildItem $dst -Filter *.toc | ForEach-Object {
    $text = [IO.File]::ReadAllText($_.FullName)
    [IO.File]::WriteAllText($_.FullName, $text.Replace("@project-version@", $version))
}
# Like the release zip: no offline specs in the game folder.
$tests = Join-Path $dst "Tests"
if (Test-Path $tests) { Remove-Item $tests -Recurse -Force }
Write-Host "Installed Standing Orders: Mail ($version) to $dst"
