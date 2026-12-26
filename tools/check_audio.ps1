# Measures every sound effect and the music mix in each state of the game.
# Columns: loudness, peak, then how the energy is shared out in dB: under 60 Hz, 60-150, 150-500, 500-2k, 2k-6k, over 6k.
$root = Split-Path $PSScriptRoot
Add-Type -Path "$PSScriptRoot\Meter.cs"
'Effects (loudest 0.4 s)'
Get-ChildItem "$root\audio\fx\*.wav" | ForEach-Object { [Meter]::Describe($_.FullName, $false) }
''
'Music (average)'
$stems = [string[]]('kick', 'bass', 'tops', 'clap', 'dark', 'lead')
$text = Get-Content "$root\scripts\sound.gd" -Raw
foreach ($t in 'whereas', 'hold', 'closing', 'hostile', 'parachute', 'misstatement', 'repossession', 'bell', 'fifth') {
  foreach ($m in $(switch ($t) { 'whereas' { 'title' } 'hold' { 'call' } default { 'calm', 'tense', 'combat' } })) {
    $row = [regex]::Match($text, "`"$m`":\s*\[(.*?)\]").Groups[1].Value -split ',' | ForEach-Object { if ($_ -match 'OFF') { -60 } else { [double]$_.Trim() } }
    [Meter]::Mixdown("$root\audio", $t, $m, $stems, [double[]]$row)
  }
}
''
'Stems'
foreach ($s in $stems) { [Meter]::Describe("$root\audio\closing_$s.wav", $true) }
