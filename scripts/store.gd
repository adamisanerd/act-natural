class_name Store
extends RefCounted
## The supermarket: where things are, what blocks you, and how it looks.
## Positions are Vector2(x, z) in meters.

const HALF := Vector2(12.0, 9.0)
const BODY_R := 0.32
const CABBAGE := Vector2(0.0, 5.0)
const COP_SPAWN := Vector2(3.5, 8.0)
const CELL := 0.5

## Solid boxes: rect, height, color.
var solids: Array[Dictionary] = [
	{ r = Rect2(-9.0, -9.0, 12.0, 1.1), h = 1.5, c = Color("9fd3e8"), tag = "freezer" },
	{ r = Rect2(-4.5, -5.0, 1.0, 7.0), h = 1.5, c = Color("e8a23d"), tag = "shelf" },
	{ r = Rect2(-0.5, -5.0, 1.0, 7.0), h = 1.5, c = Color("d9594c"), tag = "shelf" },
	{ r = Rect2(3.5, -5.0, 1.0, 7.0), h = 1.5, c = Color("5b8c5a"), tag = "shelf" },
	{ r = Rect2(-10.0, -3.0, 2.6, 1.4), h = 0.8, c = Color("a9744f"), tag = "melon" },
	{ r = Rect2(-10.0, 2.6, 2.6, 1.4), h = 0.8, c = Color("a9744f"), tag = "melon" },
	{ r = Rect2(-0.8, 4.2, 1.6, 1.6), h = 1.2, c = Color("f2e9d8"), tag = "cabbage" },
]
var melon_spots: Array[Dictionary] = []
var freezer_spots: Array[Dictionary] = []
## Slot 0 is the front of the line, facing a register that does not exist.
var queue_slots: Array[Vector2] = []
var register := Vector2(9.0, -5.6)
var grid := AStarGrid2D.new()


func _init() -> void:
	for s in solids:
		var r: Rect2 = s.r
		if s.tag == "melon":
			var mid := r.get_center()
			for x in [r.position.x + 0.6, r.end.x - 0.6]:
				melon_spots.append({ p = Vector2(x, r.position.y - 0.6), f = Vector2(x, mid.y) })
				melon_spots.append({ p = Vector2(x, r.end.y + 0.6), f = Vector2(x, mid.y) })
	for i in 6:
		var x := -8.0 + i * 2.0
		freezer_spots.append({ p = Vector2(x, -7.2), f = Vector2(x, -8.5) })
	for i in 7:
		queue_slots.append(Vector2(9.0, -4.4 + i * 1.05))

	grid.region = Rect2i(int(-HALF.x / CELL), int(-HALF.y / CELL), int(2 * HALF.x / CELL) + 1, int(2 * HALF.y / CELL) + 1)
	grid.cell_size = Vector2(CELL, CELL)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for x in range(grid.region.position.x, grid.region.end.x):
		for y in range(grid.region.position.y, grid.region.end.y):
			if blocked(Vector2(x, y) * CELL):
				grid.set_point_solid(Vector2i(x, y))


func blocked(p: Vector2) -> bool:
	if absf(p.x) > HALF.x - BODY_R or absf(p.y) > HALF.y - BODY_R:
		return true
	for s in solids:
		if (s.r as Rect2).grow(BODY_R).has_point(p):
			return true
	return false


## Slide a person out of walls and shelves.
func push_out(p: Vector2) -> Vector2:
	for s in solids:
		var r := (s.r as Rect2).grow(BODY_R)
		if r.has_point(p):
			var left := p.x - r.position.x
			var right := r.end.x - p.x
			var up := p.y - r.position.y
			var down := r.end.y - p.y
			var m := minf(minf(left, right), minf(up, down))
			if m == left: p.x = r.position.x
			elif m == right: p.x = r.end.x
			elif m == up: p.y = r.position.y
			else: p.y = r.end.y
	var lim := HALF - Vector2(BODY_R, BODY_R)
	return p.clamp(-lim, lim)


func clear_line(a: Vector2, b: Vector2) -> bool:
	var n := int(ceil(a.distance_to(b) / 0.2))
	for i in range(1, n):
		if blocked(a.lerp(b, float(i) / n)):
			return false
	return true


func free_cell(p: Vector2) -> Vector2i:
	var best := Vector2i.ZERO
	var best_d := INF
	var c := Vector2i((p / CELL).round())
	for dx in range(-3, 4):
		for dy in range(-3, 4):
			var q := c + Vector2i(dx, dy)
			if grid.is_in_boundsv(q) and not grid.is_point_solid(q):
				var d := (Vector2(q) * CELL).distance_squared_to(p)
				if d < best_d:
					best_d = d
					best = q
	return best


## Grid path, then corners cut so NPCs walk in straight lines like players do.
func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	if clear_line(from, to):
		return PackedVector2Array([to])
	var raw := grid.get_point_path(free_cell(from), free_cell(to))
	raw.append(to)
	var out := PackedVector2Array()
	var at := from
	var i := 0
	while i < raw.size():
		var j := raw.size() - 1
		while j > i and not clear_line(at, raw[j]):
			j -= 1
		out.append(raw[j])
		at = raw[j]
		i = j + 1
	return out


func random_floor() -> Vector2:
	for i in 50:
		var p := Vector2(randf_range(-11, 11), randf_range(-8, 8))
		if not blocked(p):
			return p
	return Vector2(0, 7.5)


## What "act natural" means where this person is standing.
func spot_near(p: Vector2) -> Dictionary:
	for s in melon_spots:
		if p.distance_to(s.p) < 1.1:
			return { act = Body.Act.MELON, f = s.f }
	for s in freezer_spots:
		if p.distance_to(s.p) < 1.2:
			return { act = Body.Act.FREEZER, f = Vector2(p.x, -8.5) }
	for q in queue_slots:
		if p.distance_to(q) < 0.9:
			return { act = Body.Act.QUEUE, f = Vector2(p.x, p.y - 2.0) }
	return {}


# --- Looks ---------------------------------------------------------------

static func mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


static func add_mesh(parent: Node3D, mesh: Mesh, c: Color, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(c)
	mi.position = at
	parent.add_child(mi)
	return mi


static func box(parent: Node3D, size: Vector3, c: Color, at: Vector3) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return add_mesh(parent, b, c, at)


static func ball(parent: Node3D, r: float, c: Color, at: Vector3) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = 20
	s.rings = 10
	return add_mesh(parent, s, c, at)


static func sign_text(parent: Node3D, text: String, at: Vector3, size := 96) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 24
	l.pixel_size = 0.005
	l.visibility_range_begin = 7.0 # Don't fill the screen when you're right under it.
	l.position = at
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(l)
	return l


func build(parent: Node3D) -> void:
	# One floor and one batch of groceries, so phones draw less.
	var img := Image.create(12, 10, false, Image.FORMAT_RGB8)
	for x in 12:
		for y in 10:
			img.set_pixel(x, y, Color("cdbf9c") if (x + y) % 2 == 0 else Color("a89a78"))
	var plane := PlaneMesh.new()
	plane.size = HALF * 2
	var floor_mat: StandardMaterial3D = add_mesh(parent, plane, Color.WHITE, Vector3.ZERO).material_override
	floor_mat.albedo_texture = ImageTexture.create_from_image(img)
	floor_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var goods: Array = []
	var wall := Color("7fb7be")
	# One-sided walls: the camera can back out through them and still see in.
	for w in [[24.0, Vector3(0, 1.5, -9), 0.0], [24.0, Vector3(0, 1.5, 9), PI],
			[18.0, Vector3(-12, 1.5, 0), PI / 2], [18.0, Vector3(12, 1.5, 0), -PI / 2]]:
		var q := QuadMesh.new()
		q.size = Vector2(w[0], 3)
		var m := add_mesh(parent, q, wall, w[1])
		m.rotation.y = w[2]

	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for s in solids:
		var r: Rect2 = s.r
		var mid := r.get_center()
		box(parent, Vector3(r.size.x, s.h, r.size.y), s.c, Vector3(mid.x, s.h / 2, mid.y))
		match s.tag:
			"shelf":
				for side in [-1, 1]:
					for row in 3:
						for i in 10:
							var col := Color.from_hsv(rng.randf(), 0.6, 0.95)
							goods.append([Vector3(mid.x + side * 0.52, 0.3 + row * 0.45, r.position.y + 0.5 + i * 0.66), col])
			"melon":
				for i in 5:
					for j in 2:
						var m := ball(parent, 0.26, Color("4c9a3f"), Vector3(r.position.x + 0.35 + i * 0.48, s.h + 0.2, mid.y - 0.3 + j * 0.6))
						m.scale = Vector3(1.15, 1, 1)
			"freezer":
				for i in 6:
					box(parent, Vector3(1.8, 1.1, 0.06), Color("dff6ff"), Vector3(r.position.x + 1 + i * 2, 0.8, r.end.y + 0.02))
			"cabbage":
				_build_cabbage(parent)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var item := BoxMesh.new()
	item.size = Vector3(0.14, 0.3, 0.42)
	mm.mesh = item
	mm.instance_count = goods.size()
	for i in goods.size():
		mm.set_instance_transform(i, Transform3D(Basis(), goods[i][0]))
		mm.set_instance_color(i, goods[i][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var gm := mat(Color.WHITE)
	gm.vertex_color_use_as_albedo = true
	gm.vertex_color_is_srgb = true
	mmi.material_override = gm
	parent.add_child(mmi)
	sign_text(parent, "MELONS\n(good listeners)", Vector3(-8.7, 2.6, 0.5))
	sign_text(parent, "FREEZERS", Vector3(-3, 2.7, -8.4))
	sign_text(parent, "REGISTER 0", Vector3(register.x, 2.5, register.y))
	for q in queue_slots:
		box(parent, Vector3(1.1, 0.02, 0.08), Color("d9594c"), Vector3(q.x, 0.02, q.y + 0.5))


func _build_cabbage(parent: Node3D) -> void:
	var at := Vector3(CABBAGE.x, 2.0, CABBAGE.y)
	ball(parent, 0.85, Color("8fce5a"), at)
	for i in 7:
		var a := TAU * i / 7.0
		var leaf := ball(parent, 0.6, Color("5fa83a") if i % 2 else Color("75bd48"), at + Vector3(sin(a) * 0.55, -0.35, cos(a) * 0.55))
		leaf.scale = Vector3(1, 0.8, 1)
	var crown := CylinderMesh.new()
	crown.top_radius = 0.42
	crown.bottom_radius = 0.32
	crown.height = 0.3
	add_mesh(parent, crown, Color("ffd23f"), at + Vector3(0, 0.95, 0))
	sign_text(parent, "HEAD CABBAGE", at + Vector3(0, 1.6, 0), 80)
