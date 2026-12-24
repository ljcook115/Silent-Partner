extends SceneTree
## Draws a whole floor from straight above, and close-ups of the places where its walls meet:
##   godot --path . --script tests/walls.gd -- <out dir> <seed,seed,...> <floor> [low]
## With low, the close-ups are seen from nearer eye level instead of straight above.
const PX := 46.0                 # pixels per metre in the close-ups
const TILE := 230
var out := ""
var seeds := PackedStringArray()
var floor_no := 3
var low := false
var i := 0
var f := 0
var world: Node3D
var level: Level
var cam := Camera3D.new()
var spots: Array[Vector2] = []
var at := 0
var sheet: Image


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	seeds = a[1].split(",")
	floor_no = int(a[2])
	low = a.size() > 3
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1500, 1100)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color("20242c")
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("c8d0dc")
	e.environment.ambient_light_energy = 1.1
	root.add_child(e)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-62, 35, 0)
	sun.light_energy = 0.8
	root.add_child(sun)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.near = 0.1
	cam.far = 60.0
	root.add_child(cam)
	cam.make_current()


func _process(_dt: float) -> bool:
	f += 1
	if f == 1:
		if world:
			world.free()
		level = Level.generate(int(seeds[i]), floor_no)
		world = Node3D.new()
		root.add_child(world)
		var v := LevelView.new()
		world.add_child(v)
		v.build(level)
		for l in v.lamps:
			l.light.visible = false
		_spots()
		at = 0
		sheet = Image.create(TILE * 8, TILE * 5, false, Image.FORMAT_RGB8)
		cam.rotation_degrees = Vector3(-90, 0, 0)
		cam.position = Vector3(level.W * 0.25, 30, level.H * 0.25)
		cam.size = maxf(level.H * 0.5, level.W * 0.5 * 1100.0 / 1500.0) + 1.0
	elif f == 5:
		root.get_texture().get_image().save_png("%s/floor_%d_%s.png" % [out, floor_no, seeds[i]])
	elif f > 5 and f % 2 == 0:
		if at > 0:
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var s := mini(img.get_width(), img.get_height())
			img = img.get_region(Rect2i((img.get_width() - s) / 2, (img.get_height() - s) / 2, s, s))
			img.resize(TILE - 4, TILE - 4, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(0, 0, TILE - 4, TILE - 4), Vector2i((at - 1) % 8, (at - 1) / 8) * TILE)
		if at >= mini(spots.size(), 40):
			sheet.save_png("%s/joins_%d_%s%s.png" % [out, floor_no, seeds[i], "_low" if low else ""])
			i += 1
			f = 0
			return i >= seeds.size()
		cam.size = TILE / PX * (0.95 if low else 1.0)
		cam.position = Vector3(spots[at].x, 30, spots[at].y)
		if low:
			cam.look_at_from_position(Vector3(spots[at].x + (5.0 if at % 2 else -5.0), 11.5, spots[at].y + 7.0), Vector3(spots[at].x, 1.2, spots[at].y))
		at += 1
	return false


## Everywhere a wall turns, ends or meets another, the four corners of the building first.
func _spots() -> void:
	spots.clear()
	for q: Vector2i in [Vector2i.ZERO, Vector2i(level.W - 1, 0), Vector2i(0, level.H - 1), Vector2i(level.W - 1, level.H - 1)]:
		spots.append(level.center(q))
	var some: Array[Vector2] = []
	for z in level.H:
		for x in level.W:
			if not _wall(x, z):
				continue
			var n := int(_wall(x, z - 1))
			var s := int(_wall(x, z + 1))
			var w := int(_wall(x - 1, z))
			var e := int(_wall(x + 1, z))
			if n + s == 2 and w + e == 0 or w + e == 2 and n + s == 0:
				continue
			if x in [0, level.W - 1] and z in [0, level.H - 1]:
				continue
			some.append(level.center(Vector2i(x, z)))
	seed(3)
	some.shuffle()
	for p in some:
		if spots.all(func(q: Vector2) -> bool: return q.distance_to(p) > 1.6):
			spots.append(p)


func _wall(x: int, z: int) -> bool:
	return level._inside(Vector2i(x, z)) and level.type[z * level.W + x] in [Level.WALL, Level.DRY, Level.GLASS, Level.WINDOW]
