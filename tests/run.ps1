# Runs every test shard at once. Each process is capped, so a script error cannot hang the run.
# A shard passes only if it prints ALL PASS *and* the engine reported no script errors: a script that
# fails to compile would otherwise run no checks and look clean.
$root = Split-Path $PSScriptRoot
$g = (Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine*\*_console.exe" | Select-Object -First 1).FullName
$shards = 'rules 0','guns 0','wreck 0','gen 0','gen 1','walls 0','walls 1','idle 0','idle 1','idle 2','bot 0','bot 1','bot 2','bot 3'
$jobs = foreach ($s in $shards) {
  $p, $n = $s -split ' '
  Start-Job -Name $s -ArgumentList $g, $root, $p, $n {
    param($g, $root, $p, $n)
    cmd /c "`"$g`" --headless --path `"$root`" --script tests/run.gd --quit-after 2 -- $p $n 2>&1"
  }
}
Wait-Job $jobs -Timeout 100 | Out-Null
$bad = 0
foreach ($j in $jobs) {
  $out = @(Receive-Job $j | ForEach-Object { "$_" } | Where-Object { $_ -and $_ -notlike 'Godot Engine*' })
  $errors = @($out | Where-Object { $_ -match 'SCRIPT ERROR|Parse Error|Compile Error|Failed to load script' })
  $clean = @($out | Where-Object { $_ -match 'RESULT: ALL PASS' }).Count -eq 1
  $out | Where-Object { $_ -notmatch 'RESULT:' } | Select-Object -Unique -First 30
  if ($j.State -eq 'Running') { "== $($j.Name): TIMEOUT"; $bad++ }
  elseif ($errors.Count) { "== $($j.Name): FAILED, $($errors.Count) script errors"; $bad++ }
  elseif (-not $clean) { "== $($j.Name): FAILED"; $bad++ }
  else { "== $($j.Name): pass" }
}
Remove-Job $jobs -Force
if ($bad) { "TOTAL: $bad of $($shards.Count) shards FAILED"; exit 1 } else { "TOTAL: all $($shards.Count) shards passed" }
