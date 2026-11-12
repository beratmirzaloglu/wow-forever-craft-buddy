<#
.SYNOPSIS
  Links an addon folder from this repo into the WoW AddOns folder with a directory
  junction, so edits in the repo show up in game after /reload. No admin rights needed.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\link-addon.ps1
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\link-addon.ps1 -Addon NestieProbe
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\link-addon.ps1 -WowRoot "D:\Games\World of Warcraft" -Flavor _classic_beta_
#>
param(
  [string]$WowRoot = "C:\Program Files (x86)\World of Warcraft",
  # Launch client folder (docs/01-TARGET-CLIENT.md); the closed beta used _classic_beta_.
  [string]$Flavor = "_forever_",
  [ValidateSet("Nestie", "NestieProbe")]
  [string]$Addon = "Nestie"
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$source = if ($Addon -eq "NestieProbe") { Join-Path $repoRoot "tools\NestieProbe" } else { Join-Path $repoRoot "Nestie" }
$addonsDir = Join-Path $WowRoot "$Flavor\Interface\AddOns"
$target = Join-Path $addonsDir $Addon

if (-not (Test-Path $source)) { throw "Addon folder not found: $source" }
if (-not (Test-Path $addonsDir)) { throw "AddOns folder not found: $addonsDir (check -WowRoot and -Flavor)" }

if (Test-Path $target) {
  $item = Get-Item $target -Force
  if ($item.LinkType) {
    Write-Host "Already linked: $target -> $($item.Target)"
    exit 0
  }
  throw "$target already exists as a real folder. Move or delete it, then run this again."
}

New-Item -ItemType Junction -Path $target -Target $source | Out-Null
Write-Host "Linked $target -> $source"
