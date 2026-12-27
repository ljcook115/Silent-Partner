# Grows the haircuts in models/hair, and paints the strips they are made of. How each is cut is in Strips.cs; who can
# wear what is in Cast.cs. The beard cut also repaints the shade under the beard in models/<name>.bin; its outline is BeardLine
# in Groom.cs. make_hair.ps1 [-who guard_a,guard_b] [-cut side,beard] [-paint]
param([string[]]$who = @(), [string]$cut = "", [switch]$paint, [string]$to = "")
$root = Split-Path $PSScriptRoot; $out = if ($to) { $to } else { "$root\models\hair" }; New-Item -ItemType Directory -Force $out | Out-Null
if ($paint) {
	$python = Get-ChildItem "C:\Program Files\Blender Foundation\*\*\python\bin\python.exe" | Select-Object -Last 1
	& $python.FullName "$PSScriptRoot\strips.py" "$root\models\tex"
	foreach ($k in "straight", "curl", "rope") {
		$f = "$root\models\tex\strip_$k.png.import"
		if (-not (Test-Path $f)) { [IO.File]::WriteAllText($f, "[remap]`n`nimporter=`"texture`"`ntype=`"CompressedTexture2D`"`n`n[deps]`n`nsource_file=`"res://models/tex/strip_$k.png`"`n`n[params]`n`ncompress/mode=2`ncompress/high_quality=true`ncompress/normal_map=2`nmipmaps/generate=true`nmipmaps/limit=-1`nprocess/fix_alpha_border=false`ndetect_3d/compress_to=0`n") }
	}
	if (-not $who) { return }
}
if (-not $who -or $who -contains "player_bull") {
	$python = Get-ChildItem "C:\Program Files\Blender Foundation\*\*\python\bin\python.exe" | Select-Object -Last 1
	& $python.FullName "$PSScriptRoot\fur.py" "$root\models\mask_bull.bin" "$out\player_bull@fur.strips"
	$who = @($who | Where-Object { $_ -ne "player_bull" }); if (-not $who -and $PSBoundParameters.ContainsKey("who")) { return }
}
if (-not $who) { $who = "player_suit", "player_red", "player_coat", "guard_a", "guard_b", "guard_c", "guard_d", "guard_e", "elite_a", "elite_b", "target_a", "target_b" }
$dll = Join-Path ([IO.Path]::GetTempPath()) "strips_$PID.dll"
Add-Type -Path "$PSScriptRoot\Sculpt.cs", "$PSScriptRoot\Human.cs", "$PSScriptRoot\Cast.cs", "$PSScriptRoot\Groom.cs", "$PSScriptRoot\Tailor.cs", "$PSScriptRoot\Strips.cs" -ReferencedAssemblies System.Core, System.Web.Extensions, System.Drawing -OutputAssembly $dll
if (-not (Test-Path $dll)) { exit 1 }
# One process per person, four at a time, giving way to anything else the computer is doing.
$left = [Collections.Queue]::new(@($who -split ",")); $run = @()
while ($left.Count -or $run) {
	while ($left.Count -and $run.Count -lt 4) {
		$run += Start-Job -ArgumentList $dll, "$PSScriptRoot\human", $out, $left.Dequeue(), $cut { param($dll, $src, $o, $w, $c) (Get-Process -Id $PID).PriorityClass = "BelowNormal"; Add-Type -Path $dll; [Human]::Strips($src, $o, $w, $c) }
	}
	$done = Wait-Job $run -Any; Receive-Job $done; Remove-Job $done; $run = @($run | Where-Object { $_.Id -ne $done.Id })
}
Start-Sleep -Milliseconds 400; Remove-Item "$([IO.Path]::GetTempPath())strips_*.dll" -ErrorAction SilentlyContinue
