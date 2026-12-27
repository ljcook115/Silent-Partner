# Rebuilds the four partners' bodies in models/, with their clothes draped by Blender's cloth simulation. Takes about
# a minute. tools/make_models.ps1 runs this for you.
# -who player_suit,player_red for some of them. -paint also repaints the grain of cloth, leather and skin.
# -to builds into another folder.
param([string[]]$who = @("player_suit", "player_red", "player_coat", "player_bull"), [switch]$paint, [string]$to = "")
$root = Split-Path $PSScriptRoot; $who = @($who -split ","); if (-not $to) { $to = "$root\models" }
$b = Get-ChildItem "$env:ProgramFiles\Blender Foundation\*\blender.exe" -ErrorAction SilentlyContinue | Sort-Object FullName | Select-Object -Last 1
if (-not $b) { "Blender was not found. Install it with: winget install BlenderFoundation.Blender"; exit 1 }
$python = (Get-ChildItem "$($b.DirectoryName)\*\python\bin\python.exe" | Select-Object -Last 1).FullName
if ($paint) { & $python "$PSScriptRoot\grain.py" "$root\models\tex" }
$work = Join-Path ([IO.Path]::GetTempPath()) "bodies_$PID"; New-Item -ItemType Directory -Force $work, $to | Out-Null

# The bodies, with their clothes laid on flat.
$dll = "$work\bodies.dll"
Add-Type -Path "$PSScriptRoot\Sculpt.cs", "$PSScriptRoot\Human.cs", "$PSScriptRoot\Cast.cs", "$PSScriptRoot\Groom.cs", "$PSScriptRoot\Tailor.cs", "$PSScriptRoot\Strips.cs", "$PSScriptRoot\Partners.cs" -ReferencedAssemblies System.Core, System.Web.Extensions, System.Drawing -OutputAssembly $dll
if (-not (Test-Path $dll)) { exit 1 }
$run = foreach ($w in $who) { Start-Job -ArgumentList $dll, "$PSScriptRoot\human", $work, $w { param($dll, $src, $o, $w) (Get-Process -Id $PID).PriorityClass = "BelowNormal"; Add-Type -Path $dll; [Human]::Partner($src, $o, $w) } }
$run | Wait-Job | Receive-Job; Remove-Job $run

# Jacket (4) and trousers (5) settle on the body, four at a time.
$left = [Collections.Queue]::new(@(foreach ($g in 4, 5) { foreach ($w in $who) { "$w $g" } })); $run = @()
while ($left.Count -or $run) {
	while ($left.Count -and $run.Count -lt 4) {
		$w, $g = $left.Dequeue() -split " "
		$run += Start-Job -ArgumentList $b.FullName, "$PSScriptRoot\drape.py", $work, $w, $g { param($exe, $script, $work, $w, $g)
			(Get-Process -Id $PID).PriorityClass = "BelowNormal"; $env:CLOTH_QUALITY = 4
			& $exe -b --factory-startup --python-exit-code 1 -P $script -- $work $w $g 48 2>&1 | ForEach-Object { "$_" } | Where-Object { $_ -match "Error|stopped|moved" } }
	}
	$done = Wait-Job $run -Any; Receive-Job $done; Remove-Job $done; $run = @($run | Where-Object { $_.Id -ne $done.Id })
}
$bad = 0
foreach ($w in $who) {
	if (-not (Test-Path "$work\$w.4.npz") -or -not (Test-Path "$work\$w.5.npz")) { "$w FAILED: a garment is missing, so the model was left as it was"; $bad++; continue }
	& $python "$PSScriptRoot\drape_join.py" $work $w
	Copy-Item "$work\$w.bin", "$work\$w.face" $to
}
Start-Sleep -Milliseconds 300; Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
exit $bad
