# Rebuilds everything modelled in Blender: the furniture (models/props.bin), what people wear over their
# clothes (models/worn.bin) and the guards' guns. The scripts are in tools/blender.
# -only guns (or furniture, or trinkets) rebuilds one of them.
# -blend also saves .blend files beside them, to look round in Blender.
param([switch]$blend, [string]$only = '')
$b = Get-ChildItem "$env:ProgramFiles\Blender Foundation\*\blender.exe" -ErrorAction SilentlyContinue | Sort-Object FullName | Select-Object -Last 1
if (-not $b) { "Blender was not found. Install it with: winget install BlenderFoundation.Blender"; exit 1 }
$extra = if ($blend) { "-blend" } else { "-" }
$jobs = foreach ($s in "furniture", "guns", "trinkets" | Where-Object { -not $only -or $_ -eq $only }) {
	Start-Job -Name $s -ArgumentList $b.FullName, "$PSScriptRoot\blender\$s.py", $extra {
		param($exe, $script, $extra)
		& $exe -b --factory-startup --python-exit-code 1 -P $script -- $extra 2>&1 | ForEach-Object { "$_" }
		"exit $LASTEXITCODE"
	}
}
$bad = 0
foreach ($j in $jobs) {
	$out = @($j | Wait-Job | Receive-Job)
	if ($out[-1] -eq "exit 0") { "== $($j.Name)"; $out | Where-Object { $_ -match 'triangles' } }
	else { "== $($j.Name) FAILED"; $out | Select-Object -Last 12; $bad++ }
}
Remove-Job $jobs
exit $bad
