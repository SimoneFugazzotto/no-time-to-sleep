# No time to Sleep - It's time to STAR!  Keeps the PC awake while STAR-CCM+ is running.
# Open it with Launch.cmd.
#   1. waits up to 1 hour for STAR to start running
#   2. then checks every 15 minutes
#   3. if STAR has stopped, waits 15 more minutes: if it restarted carries on, otherwise closes
# Closing the window restores normal sleep at once.
param(
    [double]$WaitMin = 60,   # how long to wait for STAR to start
    [double]$CheckMin = 15,   # time between checks, and wait after STAR stops
    [double]$SearchSec = 60,   # time between checks during the initial wait
    [double]$SampleSec = 10,   # length of each CPU measurement
    [double]$CoreThreshold = 1.0,  # above this value STAR is running
    [string]$ProcessName = 'star-ccm+',
    [string]$Log = ''    # for testing only
)

$AppName = "No time to Sleep - It's time to STAR!"
$mutex = New-Object System.Threading.Mutex($false, "STAR_awake_$ProcessName")
try { $first = $mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $first = $true }
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
if (-not $first) {
    [void][System.Windows.Forms.MessageBox]::Show('Already running.', $AppName)
    exit
}

Add-Type -Namespace Win -Name Power -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);'
# 0x80000000 = ES_CONTINUOUS, 0x1 = ES_SYSTEM_REQUIRED (the screen may still turn off)
function Block-Sleep   { [Win.Power]::SetThreadExecutionState([uint32]2147483649) }
function Restore-Sleep {
    [void][Win.Power]::SetThreadExecutionState([uint32]1)            # restarts the Windows idle count
    [Win.Power]::SetThreadExecutionState([uint32]2147483648)
}
function Write-Log($t) { if ($Log) { Add-Content -LiteralPath $Log -Value ('{0:HH:mm:ss} {1}' -f (Get-Date), $t) } }

# CPU seconds used so far by each solver process
function Read-Cpu {
    $h = @{}
    foreach ($p in [System.Diagnostics.Process]::GetProcessesByName($ProcessName)) {
        try { $h[$p.Id] = $p.TotalProcessorTime.TotalSeconds } catch {}
        $p.Dispose()
    }
    $h
}

$f = New-Object System.Windows.Forms.Form
$iconPath = Join-Path $PSScriptRoot 'No_time_to_sleep.ico'
if (Test-Path -LiteralPath $iconPath -PathType Leaf) {
    $f.Icon = [System.Drawing.Icon]::new($iconPath)
}
$f.Text = $AppName; $f.ClientSize = '400,120'; $f.FormBorderStyle = 'FixedSingle'
$f.MaximizeBox = $false; $f.StartPosition = 'CenterScreen'
$l1 = New-Object System.Windows.Forms.Label
$l1.Dock = 'Top'; $l1.Height = 60; $l1.TextAlign = 'BottomCenter'
$l1.Font = New-Object System.Drawing.Font('Segoe UI', 16, [System.Drawing.FontStyle]::Bold)
$l2 = New-Object System.Windows.Forms.Label
$l2.Dock = 'Fill'; $l2.TextAlign = 'TopCenter'; $l2.Padding = '0,8,0,0'
$l2.Font = New-Object System.Drawing.Font('Segoe UI', 10)
$f.Controls.Add($l2); $f.Controls.Add($l1)

$s = @{ Phase = ''; Deadline = [datetime]::MaxValue; Next = Get-Date; Sample = $null; Start = $null; Cores = 0.0; Hits = 0 }

function Set-Phase($phase) {
    $s.Phase = $phase
    switch ($phase) {
        'WAITING' { $l1.Text = 'Waiting for STAR'; $f.BackColor = [System.Drawing.Color]::Khaki }
        'RUNNING' { $l1.Text = 'STAR is running: PC awake'; $f.BackColor = [System.Drawing.Color]::LightGreen }
        'STOPPED' { $l1.Text = 'STAR stopped: waiting'; $f.BackColor = [System.Drawing.Color]::SandyBrown }
    }
    $f.Text = $AppName
    Write-Log "phase $phase (cores $([math]::Round($s.Cores,2)))"
}

function Update-Phase {
    $running = $s.Cores -gt $CoreThreshold
    Write-Log "check: cores $([math]::Round($s.Cores,2)) -> $(if ($running) {'running'} else {'stopped'})"
    $now = Get-Date
    switch ($s.Phase) {
        'WAITING' {
            # two in a row, so that a short peak is not taken for a run
            if ($running) { $s.Hits++ } else { $s.Hits = 0 }
            if ($s.Hits -ge 2) { Set-Phase 'RUNNING'; $s.Next = $now.AddMinutes($CheckMin) }
            elseif ($now -ge $s.Deadline) { $f.Close() }
            else  { $s.Next = $now.AddSeconds($SearchSec) }
        }
        'RUNNING' {
            if (-not $running) { Set-Phase 'STOPPED' }
            $s.Next = $now.AddMinutes($CheckMin)
        }
        'STOPPED' {
            if ($running) { Set-Phase 'RUNNING'; $s.Next = $now.AddMinutes($CheckMin) }
            else  { $f.Close() }
        }
    }
}

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 1000
$timer.Add_Tick({
    try {
        $now = Get-Date
        if ($null -eq $s.Sample) {
            if ($now -ge $s.Next) { $s.Sample = Read-Cpu; $s.Start = $now }
        }
        elseif (($now - $s.Start).TotalSeconds -ge $SampleSec) {
            $after = Read-Cpu; $sum = 0.0
            foreach ($id in $after.Keys) { if ($s.Sample.ContainsKey($id)) { $sum += $after[$id] - $s.Sample[$id] } }
            $s.Cores = $sum / ($now - $s.Start).TotalSeconds
            $s.Sample = $null
            Update-Phase
        }
        if ($null -ne $s.Sample) { $t = 'Checking...' }
        else { $t = 'Next check at {0:HH:mm}' -f $s.Next }
        if ($s.Phase -eq 'WAITING') { $t += "`nClosing at {0:HH:mm} if it does not start" -f $s.Deadline }
        if ($s.Phase -eq 'STOPPED') { $t += "`nClosing then if it has not restarted" }
        if ($l2.Text -ne $t) { $l2.Text = $t }
    } catch { Write-Log "ERROR $_"; $l2.Text = "Error: $_" }
})

$f.Add_Shown({
    [void](Block-Sleep)
    Write-Log ('sleep blocked, state read back 0x{0:X8}' -f (Block-Sleep))
    $s.Deadline = (Get-Date).AddMinutes($WaitMin)
    Set-Phase 'WAITING'
    $timer.Start()
})
$f.Add_FormClosed({
    $timer.Stop()
    $before = Restore-Sleep
    Write-Log ('closed, previous state 0x{0:X8}' -f $before)
})
[System.Windows.Forms.Application]::Run($f)
$mutex.ReleaseMutex()
