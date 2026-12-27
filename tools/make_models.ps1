# Rebuilds every character, hairstyle and gun into models/, and copies the textures they use.
# People are defined in Cast.cs. Pass part of a name to rebuild only that person, or "gun" for just the guns.
param([string]$only = "", [switch]$textures)
$root = Split-Path $PSScriptRoot
Add-Type -Path "$PSScriptRoot\Sculpt.cs", "$PSScriptRoot\Human.cs", "$PSScriptRoot\Cast.cs", "$PSScriptRoot\Groom.cs", "$PSScriptRoot\Tailor.cs" -ReferencedAssemblies System.Core, System.Web.Extensions, System.Drawing
[Human]::All("$PSScriptRoot\human", "$root\models", $only)
$partners = "player_suit", "player_red", "player_coat", "player_bull" | Where-Object { -not $only -or $_ -like "*$only*" }
if ($partners) { & "$PSScriptRoot\make_bodies.ps1" -who $partners }
if (-not $only -or $only -eq "gun") { [Sculpt]::Guns("$root\models") }

if ($textures) {
	$h = "$PSScriptRoot\human"; $o = "$root\models\tex"; New-Item -ItemType Directory -Force $o | Out-Null
	$list = @{
		skin_light = "skins\young_caucasian_male\young_lightskinned_male_diffuse.png"; skin_mid = "skins\middleage_caucasian_male\middleage_lightskinned_male_diffuse.png"
		skin_old = "skins\old_caucasian_male\old_lightskinned_male_diffuse.png"; skin_dark = "skins\middleage_african_male\middleage_darkskinned_male_diffuse.png"
		skin_asian = "skins\middleage_asian_male\middleage_lightskinned_male_diffuse2.png"
		skin_woman = "skins\young_caucasian_female\young_lightskinned_female_diffuse.png"
		skin_n = "skins\mindfront_aksel_skin\Aksel_Skin_NRM.png"
		eye_brown = "eyes\brown_eye.png"; eye_grey = "eyes\grey_eye.png"; eye_blue = "eyes\lightblue_eye.png"; eye_green = "eyes\green_eye.png"
		suit = "clothes\toigo_male_suit_3\NewSuit3.png"; suit_n = "clothes\toigo_male_suit_3\NewSuit3-norm.png"
		field = "clothes\male_casualsuit05\male_casualsuit05_diffuse.png"; field_n = "clothes\male_casualsuit05\male_casualsuit05_normal.png"
		double = "clothes\toigo_male_double-breasted_suit\DB-suit.png"; double_n = "clothes\toigo_male_double-breasted_suit\DB-suit-norm.png"
		fem = "clothes\toigo_female_suit_2\Fsuit2.png"; fem_n = "clothes\toigo_female_suit_2\Fsuit2-norm.png"
		shoes1 = "clothes\shoes01\shoes01_diffuse.png"; shoes1_n = "clothes\shoes01\shoes01_normal.png"; shoes3 = "clothes\shoes03\shoes03_diffuse.png"; shoes4 = "clothes\shoes04\shoes04_diffuse.png"
		lash = "clothes\eyelashes02\eyelashes02.png"
	}
	foreach ($k in $list.Keys) {
		Copy-Item -LiteralPath "$h\$($list[$k])" "$o\$k.png" -Force
		$n = if ($k.EndsWith('_n')) { 1 } else { 2 }
		$t = "[remap]`n`nimporter=`"texture`"`ntype=`"CompressedTexture2D`"`n`n[deps]`n`nsource_file=`"res://models/tex/$k.png`"`n`n[params]`n`ncompress/mode=2`ncompress/high_quality=true`ncompress/normal_map=$n`nmipmaps/generate=true`nmipmaps/limit=-1`nprocess/fix_alpha_border=true`ndetect_3d/compress_to=0`n"
		if (-not (Test-Path "$o\$k.png.import")) { [IO.File]::WriteAllText("$o\$k.png.import", $t) }
	}
	"$($list.Count) textures"
}
