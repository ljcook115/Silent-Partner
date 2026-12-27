class_name Vision
extends Node3D
## Hides what the character could not see. A small off-screen pass works out line of sight for the
## whole floor every frame; a full-screen pass then darkens everything out of sight.

const RES := 6                    # sight-map pixels per grid cell
var level: Level
var img: Image
var grid: ImageTexture
var port := SubViewport.new()
var cover := MeshInstance3D.new()
var look := ShaderMaterial.new()
var veil := ShaderMaterial.new()
var shut := {}                    # door index -> drawn as closed


func setup(l: Level) -> void:
	level = l
	img = Image.create(l.W, l.H, false, Image.FORMAT_R8)
	port.size = Vector2i(l.W, l.H) * RES
	port.disable_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(port)
	var r := ColorRect.new()
	r.size = port.size
	look.shader = load("res://shaders/sight.gdshader")
	look.set_shader_parameter("cells", Vector2(l.W, l.H))
	r.material = look
	port.add_child(r)
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	cover.mesh = q
	veil.shader = load("res://shaders/unseen.gdshader")
	veil.render_priority = 127
	veil.set_shader_parameter("sight", port.get_texture())
	veil.set_shader_parameter("extent", Vector2(l.W, l.H) * Level.CELL)
	cover.material_override = veil
	cover.extra_cull_margin = 16000.0
	cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cover)
	refresh()


## Redraw the opacity grid, after glass or walls change.
func refresh() -> void:
	for z in level.H:
		for x in level.W:
			var t := level.type[z * level.W + x]
			img.set_pixel(x, z, Color.WHITE if (Level.SEE_OVER >> t) & 1 or t == Level.WINDOW else Color.BLACK)
	shut.clear()
	_doors()
	if grid:
		grid.update(img)
	else:
		grid = ImageTexture.create_from_image(img)
		look.set_shader_parameter("grid", grid)


## A few cells have opened up or closed.
func touch(cells: Array) -> void:
	for c: Vector2i in cells:
		var t := level.type[c.y * level.W + c.x]
		img.set_pixelv(c, Color.WHITE if (Level.SEE_OVER >> t) & 1 or t == Level.WINDOW else Color.BLACK)
	grid.update(img)


func _doors() -> bool:
	var changed := false
	for i in level.doors.size():
		var d: Dictionary = level.doors[i]
		if not d.hinged:
			continue
		var closed: bool = d.open < 0.45
		if shut.get(i, not closed) == closed:
			continue
		shut[i] = closed
		changed = true
		for k in range(-1, 2):
			var c: Vector2i = d.cell + (Vector2i(k, 0) if d.axis == 0 else Vector2i(0, k))
			img.set_pixelv(c, Color.WHITE if closed else Color.BLACK)
	return changed


func sync(eye: Vector2) -> void:
	look.set_shader_parameter("eye", eye / Level.CELL)
	if _doors():
		grid.update(img)


## Can the player see someone standing at `p`? Tests both shoulders, so a sliver at a corner counts.
func sees(eye: Vector2, p: Vector2) -> bool:
	var d := p - eye
	if d.length() < 0.6:
		return true
	var n := Vector2(-d.y, d.x).normalized() * 0.22
	return level.los(eye, p, Level.SEE_OVER) or level.los(eye, p + n, Level.SEE_OVER) or level.los(eye, p - n, Level.SEE_OVER)
