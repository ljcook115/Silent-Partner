# Pass -fx to redo only the effects.
param([switch]$fx)
# Re-renders the soundtrack and sound effects into audio/. Edit the notes here to change the tunes.
# Numbers are semitones above the root note; -99 is a rest.
$root = Split-Path $PSScriptRoot
Add-Type -Path "$PSScriptRoot\Synth.cs", "$PSScriptRoot\Meter.cs"
$R = -99

function New-Track($name, $bpm, $note, $bass, $alt, $arp, $acid, $chords, $stab) {
  $t = New-Object Track
  $t.Name = $name; $t.Bpm = $bpm; $t.Root = $note
  $t.Bass = $bass; $t.BassAlt = $alt; $t.Arp = $arp; $t.Acid = $acid; $t.Stab = $stab
  $t.Chords = [int[][]]$chords
  [Synth]::Music("$root\audio", $t)
  "rendered $name"
}

if (-not $fx) {
New-Track 'closing' 128 29 `
  @($R,0,0,0, $R,0,0,3, $R,0,0,0, $R,-2,0,5) @($R,0,0,0, $R,0,3,3, $R,5,5,3, $R,-2,-2,1) `
  @(0,$R,$R,7, $R,$R,3,$R, $R,10,$R,$R, 7,$R,12,$R) `
  @(0,0,12,0, 3,0,12,10, 0,0,15,0, 12,0,1,3) `
  @(@(0,3,7), @(-2,3,7), @(-4,0,8), @(1,5,8)) @(0,3,6,11)

New-Track 'hostile' 134 27 `
  @($R,0,12,0, $R,0,0,12, $R,0,12,0, $R,0,3,1) @($R,0,12,0, $R,0,0,12, $R,3,3,6, $R,5,3,1) `
  @(0,$R,1,$R, $R,7,$R,$R, 0,$R,$R,8, $R,7,$R,3) `
  @(0,12,0,0, 1,0,13,0, 0,12,0,6, 0,3,15,1) `
  @(@(0,3,7), @(1,5,8), @(0,3,7), @(-2,1,6)) @(2,5,8,14)

New-Track 'parachute' 130 31 `
  @($R,0,$R,0, $R,0,0,$R, $R,0,$R,0, $R,7,5,3) @($R,0,$R,0, $R,3,3,$R, $R,-2,$R,-2, $R,-4,-4,-2) `
  @(0,7,$R,$R, 12,$R,10,$R, $R,3,$R,7, $R,$R,5,$R) `
  @(0,0,7,12, 0,10,0,12, 3,0,15,0, 7,12,0,10) `
  @(@(0,3,7), @(-4,0,3), @(-2,2,5), @(-5,0,3)) @(0,4,7,10,13)
}

[Synth]::Effects("$root\audio\fx")
'rendered effects'
