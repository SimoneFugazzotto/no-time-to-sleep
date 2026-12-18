[CmdletBinding()]
param(
    [string]$ShortcutDirectory = [Environment]::GetFolderPath('Programs')
)

$ErrorActionPreference = 'Stop'
$appName = "No time to Sleep - It's time to STAR!"
$launcher = Join-Path $PSScriptRoot 'Launch.cmd'
$icon = Join-Path $PSScriptRoot 'No_time_to_sleep.ico'

foreach ($file in @($launcher, $icon)) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
        throw "Required file missing: $file"
    }
}

if (-not (Test-Path -LiteralPath $ShortcutDirectory -PathType Container)) {
    throw "Shortcut directory does not exist: $ShortcutDirectory"
}

$directory = (Resolve-Path -LiteralPath $ShortcutDirectory).ProviderPath
$path = Join-Path $directory "$appName.lnk"
$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($path)
$shortcut.TargetPath = $launcher
$shortcut.WorkingDirectory = $PSScriptRoot
$shortcut.IconLocation = "$icon,0"
$shortcut.Description = 'Keep Windows awake while a local STAR-CCM+ simulation is running.'
$shortcut.Save()

Write-Output "Shortcut saved to $path"
