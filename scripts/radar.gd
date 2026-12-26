class_name Radar
extends Control
## Radar, dressed by the interface in use. The only place enemy sight cones are ever shown.

const R := 135.0
const RAYS := 12
var sim: Sim
var map: ImageTexture
var cones := {}
var frame := 0
var pulse := 0.0
var dress := {}                  # colours and shape, from the interface in use


class Face:
	extends Control
	var radar: Radar
	func _draw() -> void:
		radar.paint(self)


var disc := Panel.new()
var face := Face.new()


func _init() -> void:
	custom_minimum_size = Vector2(R, R) * 2.0
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.size = size
	disc.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(disc)
	face.radar = self
	face.size = size
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.add_child(face)


## Dress the radar for the interface in use. See Look.map().
func wear(d: Dictionary) -> void:
	dress = d
	scale = Vector2.ONE * float(d.scale)
	var sb := StyleBoxFlat.new()
	sb.bg_color = d.ground
	if d.round:
		sb.set_corner_radius_all(int(R))
		sb.corner_detail = 24
	disc.add_theme_stylebox_override("panel", sb)
	if sim:
		rebuild_map()


func setup(s: Sim) -> void:
	sim = s
	cones.clear()
	rebuild_map()


func rebuild_map() -> void:
	var l := sim.level
	var img := Image.create(l.W, l.H, false, Image.FORMAT_RGBA8)
	for z in l.H:
		for x in l.W:
			var c := Color(0, 0, 0, 0)
			match l.type[z * l.W + x]:
				Level.WALL, Level.WINDOW: c = dress.wall
				Level.DRY: c = dress.dry
				Level.GLASS: c = dress.glass
				Level.LOW: c = dress.low
				Level.TALL: c = dress.tall
				_:
					var a := l.area_at[z * l.W + x]
					if a >= 0 and l.areas[a].lit:
						c = dress.lit
			img.set_pixel(x, z, c)
	map = ImageTexture.create_from_image(img)


func _process(dt: float) -> void:
	if not sim or not is_visible_in_tree():
		return
	frame += 1
	pulse = fposmod(pulse + dt * 0.55, 1.0)
	var span := reach()
	for g in sim.guards:
		if not g.alive or g.held:
			cones.erase(g.id)
			continue
		if (frame + g.id) % 3 != 0 or g.pos.distance_to(sim.player.pos) > span + 10.0:
			continue
		# Same range the AI uses, so the radar never lies about what a guard can see.
		var length: float = g.t.sight * (1.3 if g.state == Sim.COMBAT else lerpf(0.5, 1.0, sim.player.light))
		var fov: float = g.t.fov * (1.6 if g.state == Sim.COMBAT else 1.0)
		var pts := PackedVector2Array()
		for i in RAYS + 1:
			var d := Vector2.from_angle(g.ang + fov * (float(i) / RAYS - 0.5))
			pts.append(d * sim.level.cast(g.pos, d, length, Level.SEE_OVER))
		cones[g.id] = pts
	face.queue_redraw()
	queue_redraw()


func reach() -> float:
	return 17.0 + 5.0 * sim.perk("radar")


func paint(c: Control) -> void:
	if not sim:
		return
	var span := reach()
	var k := R / span
	var mid := Vector2(R, R)
	var me := sim.player.pos
	var px := 1.0 / (Level.CELL)
	c.draw_texture_rect(map, Rect2(mid - me * k, map.get_size() / px * k), false)
	c.draw_arc(mid, pulse * R, 0, TAU, 64, Color(dress.calm, 0.14 * (1.0 - pulse)), 2.0, true)
	for d in sim.level.doors:
		if d.hinged and d.pos.distance_to(me) < span + 1.0:
			var a := Vector2(0.75, 0) if d.axis == 0 else Vector2(0, 0.75)
			c.draw_line(mid + (d.pos - a - me) * k, mid + (d.pos + a - me) * k, Color(0.78, 0.6, 0.33, 0.25 if d.open > 0.4 else 0.9), 2.0)
	for g in sim.guards:
		var p := mid + (g.pos - me) * k
		if p.distance_to(mid) > R * 2.0:
			continue
		if not g.alive:
			var q := 3.0
			c.draw_line(p - Vector2(q, q), p + Vector2(q, q), Color(0.6, 0.6, 0.6, 0.6), 1.5, true)
			c.draw_line(p - Vector2(q, -q), p + Vector2(q, -q), Color(0.6, 0.6, 0.6, 0.6), 1.5, true)
			continue
		var col := state_color(g)
		if cones.has(g.id):
			var pts: PackedVector2Array = cones[g.id]
			var near := Color(col, 0.50)
			var edge := Color(col, 0.10)
			for i in pts.size() - 1:
				c.draw_primitive(PackedVector2Array([p, p + pts[i] * k, p + pts[i + 1] * k]), PackedColorArray([near, edge, edge]), PackedVector2Array())
		if g == sim.target:
			var s := 5.5
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)]), dress.goal)
		else:
			c.draw_circle(p, 4.5 if g.type == "heavy" else 3.4, col, true, -1.0, true)
	if sim.objective_done():
		_beacon(c, sim.level.exit, me, k, mid, dress.goal)
	else:
		if sim.need_kill and sim.target.alive:
			_beacon(c, sim.target.pos, me, k, mid, dress.goal)
		if sim.need_intel and sim.intel < 1.0:
			_beacon(c, sim.level.terminal, me, k, mid, Color("7fe0ea"))
	var f := Vector2.from_angle(sim.player.ang)
	var n := Vector2(-f.y, f.x)
	c.draw_colored_polygon(PackedVector2Array([mid + f * 8.0, mid - f * 5.0 + n * 5.0, mid - f * 2.5, mid - f * 5.0 - n * 5.0]), dress.me)


func _beacon(c: Control, at: Vector2, me: Vector2, k: float, mid: Vector2, col: Color) -> void:
	var off := (at - me) * k
	var p := mid + off.limit_length(R - 9.0)
	c.draw_arc(p, 8.0 + 3.0 * sin(Time.get_ticks_msec() * 0.006), 0, TAU, 24, col, 2.0, true)


func state_color(g: Sim.Guard) -> Color:
	if g.state == Sim.COMBAT:
		return Color("ff2d43")
	if g.state == Sim.PATROL:
		return (dress.calm as Color).lerp(Color("f0b03c"), g.detect)
	return Color("f0b03c")


func _draw() -> void:
	if not sim:
		return
	var col: Color = dress.ring[sim.tension()]
	var m := Vector2(R, R)
	match dress.frame:
		"paper":
			# A blueprint with a paper border, held down with tape.
			for e: Array in [[Rect2(-9, -9, R * 2 + 18, 9)], [Rect2(-9, R * 2, R * 2 + 18, 9)], [Rect2(-9, 0, 9, R * 2)], [Rect2(R * 2, 0, 9, R * 2)]]:
				draw_rect(e[0], col)
			for q: Vector2 in [Vector2(-4, -4), Vector2(R * 2 + 4, -4)]:
				draw_set_transform(q, -0.75 if q.x < 0.0 else 0.75)
				draw_rect(Rect2(-30, -10, 60, 20), Color(0.93, 0.88, 0.68, 0.62))
			draw_set_transform(Vector2.ZERO, 0.0)
		"glow":
			for i in 4:
				draw_arc(m, R + i * 2.5, 0, TAU, 96, Color(col, 0.75 / (1.0 + i * 1.4)), 4.0, true)
			for y in range(-int(R), int(R), 5):
				var w := sqrt(R * R - y * y)
				draw_line(m + Vector2(-w, y), m + Vector2(w, y), Color(0, 0, 0, 0.20), 1.0)
		"none":
			if col.a > 0.0:
				draw_arc(m, R + 3.0, 0, TAU, 96, col, 3.0, true)
