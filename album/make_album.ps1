# Renders the album into this folder. -only closing does one track; -solo lead (or -solo kick,bass) renders just those instruments, for checking.
param([string]$only = '', [string]$solo = '')
$root = Split-Path $PSScriptRoot
Add-Type -Path "$root\tools\Synth.cs", "$root\tools\Meter.cs", "$PSScriptRoot\Studio.cs", "$PSScriptRoot\Voices.cs", "$PSScriptRoot\Closing.cs", "$PSScriptRoot\OpeningBell.cs"
[Song]::Solo = $solo
if ($only -in '', 'closing') { [Closing]::Render($PSScriptRoot) }
if ($only -in '', 'bell') { [OpeningBell]::Render($PSScriptRoot) }
