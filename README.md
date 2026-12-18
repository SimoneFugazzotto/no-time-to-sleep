# No Time to Sleep — It's Time to STAR!

A small Windows utility that keeps the PC awake while you wait for a local Simcenter STAR-CCM+ simulation to start and while the solver is active. It uses CPU activity to distinguish a working solver from one that has gone idle.

## Get started

1. Download the ZIP from [Releases](https://github.com/SimoneFugazzotto/no-time-to-sleep/releases/latest) and extract it to a folder you want to keep.
2. Double-click `Launch.cmd`. The status window shows when the next check is due.
3. Close the window whenever you want Windows to resume its normal sleep behavior.

The launcher uses Windows PowerShell 5.1 and Windows Forms. No admin rights or other packages are required. The display can still turn off under your normal power plan.

### Add it to the Start menu

From a terminal opened in the extracted folder, run the shortcut installer:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install-StartMenuShortcut.ps1
```

Search Start for **No time to Sleep**. The shortcut uses the bundled icon and points to the extracted folder. Run the installer again if you move that folder. Both the launcher and the installer command set the PowerShell execution policy for their own process only.

## How it works

- When you launch the utility, it asks Windows to stay awake and waits up to about one hour for solver activity.
- It looks for processes named `star-ccm+` and measures their combined CPU time over 10-second samples. It expects two consecutive samples above one logical core of average CPU use before switching to **STAR is running**.
- Once the solver is active, it checks every 15 minutes. If CPU activity falls to or below the threshold or the process exits, it waits another 15 minutes for activity to return before closing.

The CPU threshold is a heuristic. A lightly threaded run can fall below the default threshold. Use the optional parameters to tune the script for your workload.

```powershell
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File .\star_awake.ps1 -WaitMin 30 -CheckMin 5 -CoreThreshold 0.25
```

| Parameter | Default | Meaning |
| --- | --- | --- |
| `-WaitMin` | `60` | Minutes to wait for the solver during startup |
| `-CheckMin` | `15` | Minutes between checks after startup and during the final grace period |
| `-SearchSec` | `60` | Seconds between startup checks |
| `-SampleSec` | `10` | CPU measurement window in seconds |
| `-CoreThreshold` | `1.0` | Average CPU usage, measured in logical cores, that the solver must exceed |
| `-ProcessName` | `star-ccm+` | Local process name with the `.exe` suffix omitted |
| `-Log` |  | Optional path for a local diagnostic log |

This is an independent utility for use with Siemens Simcenter STAR-CCM+.

## License

The code and bundled icon are distributed under the [MIT License](LICENSE).
