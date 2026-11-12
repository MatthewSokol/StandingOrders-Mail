# Copies the MailAll addon into the WoW Forever AddOns folder (overwriting the installed copy).
param(
    [string]$WowRoot = "C:\Program Files (x86)\World of Warcraft"
)

$src = Join-Path $PSScriptRoot "MailAll"
$addons = Join-Path $WowRoot "_forever_\Interface\AddOns"
if (-not (Test-Path $addons)) {
    Write-Error "AddOns folder not found: $addons  (pass -WowRoot to point at your install)"
    exit 1
}

$dst = Join-Path $addons "MailAll"
New-Item -ItemType Directory -Force $dst | Out-Null
Copy-Item -Path (Join-Path $src "*") -Destination $dst -Recurse -Force -Exclude "Tests"
# Like the release zip: no offline specs in the game folder.
$tests = Join-Path $dst "Tests"
if (Test-Path $tests) { Remove-Item $tests -Recurse -Force }
Write-Host "Installed MailAll to $dst"
