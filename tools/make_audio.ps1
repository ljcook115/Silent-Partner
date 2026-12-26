# Re-renders the game's music and sound effects into audio/. Pass -fx for only the effects, -music for only the music,
# or -only hostile for one track. The tunes are in album/songs, and album/Loops.cs cuts them into the layers the game fades.
param([switch]$fx, [switch]$music, [string]$only = '')
$root = Split-Path $PSScriptRoot
Add-Type -Path (@("$PSScriptRoot\Synth.cs", "$PSScriptRoot\Meter.cs") + (Get-ChildItem "$root\album\*.cs", "$root\album\songs\*.cs").FullName)
if (-not $fx) { [Loops]::Render("$root\audio", $only); 'rendered music' }
if (-not $music -and -not $only) { [Synth]::Effects("$root\audio\fx"); 'rendered effects' }
