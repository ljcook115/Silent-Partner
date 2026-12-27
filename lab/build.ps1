# Builds the trial bodies into lab/out/models, before their clothes are draped by cloth.sh. Each person has their own process.
param([string[]]$who = @("player_suit", "player_red", "player_coat", "player_bull"))
$root = Split-Path $PSScriptRoot; $t = "$root\tools"; $o = "$PSScriptRoot\out\models"; New-Item -ItemType Directory -Force $o | Out-Null
$dll = "$PSScriptRoot\out\lab_$PID.dll"
Add-Type -Path "$t\Sculpt.cs", "$t\Human.cs", "$t\Cast.cs", "$t\Groom.cs", "$t\Tailor.cs", "$t\Strips.cs", "$PSScriptRoot\LabBody.cs" -ReferencedAssemblies System.Core, System.Web.Extensions, System.Drawing -OutputAssembly $dll
if (-not (Test-Path $dll)) { exit 1 }
$run = foreach ($w in $who) { Start-Job -ArgumentList $dll, "$t\human", $o, $w { param($dll, $src, $o, $w) Add-Type -Path $dll; [Human]::Lab($src, $o, $w) } }
$run | Wait-Job | Receive-Job; Remove-Job $run
Start-Sleep -Milliseconds 300; Remove-Item "$PSScriptRoot\out\lab_*.dll" -ErrorAction SilentlyContinue
