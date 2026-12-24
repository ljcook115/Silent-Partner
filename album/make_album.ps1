# Renders the album into this folder, two tracks at a time.
# -only closing does one track; -solo lead (or -solo kick,bass) renders just those instruments, for checking.
param([string]$only = '', [string]$solo = '')
$root = Split-Path $PSScriptRoot
$songs = [ordered]@{ whereas = 'Whereas'; hold = 'PleaseHold'; closing = 'Closing'; parachute = 'GoldenParachute'; misstatement = 'Misstatement'; repossession = 'Repossession'; bell = 'OpeningBell'; hostile = 'Hostile'; writtenoff = 'WrittenOff'; fifth = 'FifthSignature' }
if ($only) {
  Add-Type -Path (@("$root\tools\Synth.cs", "$root\tools\Meter.cs") + (Get-ChildItem "$PSScriptRoot\*.cs", "$PSScriptRoot\songs\*.cs").FullName)
  [Song]::Solo = $solo
  ([type]$songs[$only])::Render($PSScriptRoot)
  return
}
$queue = [System.Collections.Queue]::new(@($songs.Keys)); $busy = @()
while ($queue.Count -or $busy) {
  while ($queue.Count -and $busy.Count -lt 2) { $busy += Start-Process powershell "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -only $($queue.Dequeue())" -NoNewWindow -PassThru }
  Start-Sleep -Milliseconds 300; $busy = @($busy | Where-Object { -not $_.HasExited })
}
