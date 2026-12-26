# Records the gameplay trailer and cuts it to the music: build/Silent Partner trailer.mp4, and a small copy to send.
# The game plays each shot in tools/trailer.gd itself, frame by frame. Needs ffmpeg.
# -shots records only those again, for example: -shots guns,bat    -cut skips recording.
param([string[]]$shots = @(), [switch]$cut)
$root = Split-Path $PSScriptRoot
$dir = "$root\build\trailer"
New-Item -ItemType Directory -Force $dir | Out-Null
if (-not (Test-Path "$root\build\.gdignore")) { New-Item -ItemType File "$root\build\.gdignore" | Out-Null }
$g = (Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine*\*_console.exe" | Select-Object -First 1).FullName
# In order, with how many bars of music each lasts. 134 beats a minute, 60 frames a second.
$order = @(@('call', 4), @('cast', 4), @('drop', 1), @('guns', 2), @('snap', 1), @('bat', 1), @('window', 1), @('choke', 1), @('roll', 1), @('spray', 1), @('body', 2), @('bull', 1), @('bar', 1), @('throw', 1), @('deal', 2), @('title', 4))
$bar = 60.0 / 134 * 4
if (-not $cut) {
	if (-not $shots) { $shots = $order | ForEach-Object { $_[0] } }
	# The recorder takes its size from the project, so it is changed for as long as this runs.
	$override = "$root\override.cfg"
	if (Test-Path $override) { "override.cfg already exists. Move it away first."; exit 1 }
	try {
		[IO.File]::WriteAllText($override, "[display]`nwindow/size/viewport_width=1920`nwindow/size/viewport_height=1080`nwindow/size/mode=0`n")
		for ($i = 0; $i -lt $shots.Count; $i += 3) {      # more at once than this runs out of graphics memory
			$jobs = foreach ($n in $shots[$i..([Math]::Min($i + 2, $shots.Count - 1))]) {
				Start-Job -Name $n -ArgumentList $g, $root, "$dir\$n.avi", $n { param($g, $root, $to, $n) cmd /c "`"$g`" --path `"$root`" --write-movie `"$to`" --fixed-fps 60 --script tools/trailer.gd -- $n 2>&1" }
			}
			foreach ($j in $jobs) { $out = @($j | Wait-Job | Receive-Job); $bad = @($out | Where-Object { $_ -match 'SCRIPT ERROR|Parse Error|no place found' }); $n = @($out | Where-Object { $_ -match 'frames at 60 FPS' }); "== $($j.Name): $(if ($bad) { $bad[0] } elseif ($n) { $n[0] -replace ' at 60.*', '' } else { 'FAILED, nothing recorded' })" }
			Remove-Job $jobs
		}
	} finally { Remove-Item $override -ErrorAction SilentlyContinue }
}
# Every cut lands on the frame nearest its beat.
$pre = 45; $at = 0.0; $in = @(); $f = ''; $join = ''; $k = 0
foreach ($o in $order) {
	$from = [Math]::Round($at * $bar * 60); $at += $o[1]; $frames = [Math]::Round($at * $bar * 60) - $from
	$in += '-i', "$dir\$($o[0]).avi"; $s = $pre + 1; $t0 = ($s / 60.0).ToString('0.000000'); $t1 = (($s + $frames) / 60.0).ToString('0.000000')
	$f += "[${k}:v]trim=start_frame=${s}:end_frame=$($s + $frames),setpts=PTS-STARTPTS[v$k];[${k}:a]atrim=${t0}:${t1},asetpts=PTS-STARTPTS,afade=t=in:d=0.01,afade=t=out:st=$((($frames / 60.0) - 0.03).ToString('0.0000')):d=0.03[a$k];"
	$join += "[v$k][a$k]"; $k++
}
# The game's own stems: a muffled build under the phone call, one beat of silence, then everything.
$stem = @{}; foreach ($n in 'kick', 'bass', 'tops', 'clap', 'dark', 'lead') { $stem[$n] = $k; $in += '-stream_loop', '3', '-i', "$root\audio\hostile_$n.wav"; $k++ }
$b = { param($n) ($n * $bar).ToString('0.0000') }
$end = & $b $at
$f += "$join" + "concat=n=$($order.Count):v=1:a=1[pic][fx];"
$f += "[$($stem.dark):a]volume='if(lt(t,$(& $b 7.75)),0.62,if(lt(t,$(& $b 8)),0,0.18))':eval=frame[m0];"
$f += "[$($stem.bass):a]asplit[ba][bb];[ba]lowpass=f=260,volume='if(lt(t,$(& $b 2)),0,if(lt(t,$(& $b 7.75)),0.62,0))':eval=frame[m1];[bb]volume='if(lt(t,$(& $b 8)),0,1.15)':eval=frame[m2];"
$f += "[$($stem.kick):a]asplit[ka][kb];[ka]lowpass=f=180,volume='if(lt(t,$(& $b 4)),0,if(lt(t,$(& $b 7.75)),0.45,0))':eval=frame[m3];[kb]volume='if(lt(t,$(& $b 8)),0,1.2)':eval=frame[m4];"
$f += "[$($stem.tops):a]volume='if(lt(t,$(& $b 6)),0,if(lt(t,$(& $b 7.75)),0.4,if(lt(t,$(& $b 8)),0,1.35)))':eval=frame[m5];"
$f += "[$($stem.clap):a]volume='if(lt(t,$(& $b 8)),0,1.25)':eval=frame[m6];"
$f += "[$($stem.lead):a]volume='if(lt(t,$(& $b 12)),0,if(lt(t,$(& $b 24)),1.2,1.0))':eval=frame[m7];"
$f += "[m0][m1][m2][m3][m4][m5][m6][m7]amix=inputs=8:normalize=0:duration=longest,atrim=0:$end,afade=t=out:st=$(& $b ($at - 1.2)):d=$(& $b 1.2)[music];"
$f += "[fx]highpass=f=40,acompressor=threshold=0.18:ratio=3:attack=2:release=120,volume='if(lt(t,$(& $b 8)),1.0,1.15)':eval=frame,apad,atrim=0:$end,asplit[fx1][fx2];[music][fx2]sidechaincompress=threshold=0.16:ratio=2:attack=4:release=140[ducked];[ducked][fx1]amix=inputs=2:normalize=0,volume=1.22,alimiter=limit=0.86:attack=2:release=70:level=disabled,aresample=48000[mix]"
$name = "$root\build\Silent Partner trailer.mp4"
& ffmpeg -y -loglevel error @in -filter_complex $f -map '[pic]' -map '[mix]' -c:v libx264 -preset slow -crf 20 -pix_fmt yuv420p -colorspace bt709 -color_primaries bt709 -color_trc bt709 -c:a aac -b:a 256k -movflags +faststart $name
# A copy small enough to drop into a chat.
$small = "$root\build\Silent Partner trailer (small).mp4"
Push-Location $dir
& ffmpeg -y -loglevel error -i $name -vf "scale=1280:-2,fps=30" -c:v libx264 -preset slow -b:v 1250k -pass:v 1 -an -f null NUL
& ffmpeg -y -loglevel error -i $name -vf "scale=1280:-2,fps=30" -c:v libx264 -preset slow -b:v 1250k -pass:v 2 -pix_fmt yuv420p -c:a aac -b:a 128k -movflags +faststart $small
Pop-Location
Get-Item $name, $small | ForEach-Object { "{0}  {1:N1} MB" -f $_.Name, ($_.Length / 1MB) }
