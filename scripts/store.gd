class_name Store
extends RefCounted
## The supermarket: where things are, what blocks you, and how it looks.
## Positions are Vector2(x, z) in meters.

const HALF := Vector2(12.0, 9.0)
const BODY_R := 0.32
const CABBAGE := Vector2(-8.3, 0.2)
const COP_SPAWN := Vector2(0.0, 7.6)
const CELL := 0.5
const CHEF := Vector2(0.0, 1.1)

## Things you can't walk through. h is how tall they are, for the camera.
var solids: Array[Dictionary] = [
	{ r = Rect2(-12.0, -4.0, 1.6, 6.5), h = 0.9, tag = "fruit_west" },
	{ r = Rect2(-10.4, -4.0, 4.2, 1.5), h = 0.9, tag = "fruit_north" },
	{ r = Rect2(-6.2, -1.6, 1.4, 3.0), h = 1.2, tag = "melon" },
	{ r = Rect2(-9.0, -0.5, 1.4, 1.4), h = 2.4, tag = "cabbage" },
	{ r = Rect2(-3.4, -6.6, 1.1, 4.6), h = 1.5, tag = "shelf" },
	{ r = Rect2(-0.4, -6.6, 1.1, 4.6), h = 1.5, tag = "shelf" },
	{ r = Rect2(2.6, -6.6, 1.1, 4.6), h = 1.5, tag = "shelf" },
	{ r = Rect2(5.2, -9.0, 6.4, 1.3), h = 2.0, tag = "freezer" },
	{ r = Rect2(-1.6, 0.6, 3.2, 1.6), h = 2.5, tag = "cheese" },
	{ r = Rect2(4.75, 2.6, 0.9, 2.2), h = 1.2, tag = "register" },
	{ r = Rect2(6.55, 2.6, 0.9, 2.2), h = 1.2, tag = "register" },
	{ r = Rect2(8.35, 2.6, 0.9, 2.2), h = 1.2, tag = "register" },
	{ r = Rect2(10.15, 2.6, 0.9, 2.2), h = 1.2, tag = "register" },
	{ r = Rect2(-10.6, -8.5, 2.0, 1.2), h = 1.2, tag = "boxes" },
	{ r = Rect2(-4.4, 8.2, 1.9, 0.8), h = 1.0, tag = "planter" },
	{ r = Rect2(2.5, 8.2, 1.9, 0.8), h = 1.0, tag = "planter" },
]
var melon_spots: Array[Dictionary] = []
var freezer_spots: Array[Dictionary] = []
var sample_spots: Array[Dictionary] = []
## Slot 0 is the front of the line, at the one register that is closed.
## The line snakes past three open ones.
var queue_slots: Array[Vector2] = [Vector2(10.6, 5.7), Vector2(10.6, 6.7), Vector2(10.4, 7.7), Vector2(9.4, 7.9),
	Vector2(8.4, 7.9), Vector2(7.4, 7.9), Vector2(6.4, 7.9)]
var register := Vector2(10.6, 3.7)
var grid := AStarGrid2D.new()


func _init() -> void:
	for z in [-1.0, 0.0, 0.9]:
		melon_spots.append({ p = Vector2(-4.25, z), f = Vector2(-5.5, z) })
		melon_spots.append({ p = Vector2(-6.75, z), f = Vector2(-5.5, z) })
	for x in [6.0, 7.6, 9.2, 10.8]:
		freezer_spots.append({ p = Vector2(x, -7.1), f = Vector2(x, -8.5) })
	for x in [-1.0, 0.0, 1.0]:
		sample_spots.append({ p = Vector2(x, 2.8), f = Vector2(x, 1.4) })
	for x in [-2.2, 2.2]:
		sample_spots.append({ p = Vector2(x, 1.5), f = Vector2(0, 1.4) })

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
	for s in sample_spots:
		if p.distance_to(s.p) < 1.0:
			return { act = Body.Act.SAMPLE, f = s.f }
	for i in queue_slots.size():
		if p.distance_to(queue_slots[i]) < 0.8:
			return { act = Body.Act.QUEUE, f = ahead_of(i) }
	return {}


## Where someone in this spot of the line should be looking.
func ahead_of(slot: int) -> Vector2:
	return register if slot == 0 else queue_slots[slot - 1]


## Pull the camera in when furniture would block the view.
func camera_room(from: Vector3, to: Vector3) -> Vector3:
	for i in range(3, 17):
		var p := from.lerp(to, i / 16.0)
		for s in solids:
			if p.y < s.h + 0.15 and (s.r as Rect2).grow(0.15).has_point(Vector2(p.x, p.z)):
				return from.lerp(to, (i - 1) / 16.0)
	return to


# --- Looks ---------------------------------------------------------------

const TEAL := Color("3f8f80")
const CREAM := Color("f6e3c4")
const RED := Color("d4534a")
const WOOD := Color("d9a35c")
const GRAY := Color("9aa3a8")


func build(parent: Node3D) -> void:
	_floor(parent)
	var k := Kit.new()
	_walls(k)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for s in solids:
		var r: Rect2 = s.r
		var c := Vector3(r.get_center().x, 0, r.get_center().y)
		match s.tag:
			"fruit_west": _fruit(k, r, 4, true, [Color("e2483d"), Color("f0913a"), Color("d8404a"), Color("e8553f")])
			"fruit_north": _fruit(k, r, 3, false, [Color("e2483d"), Color("f4c93c"), Color("c93a4c")])
			"melon": _melons(k, r, c)
			"cabbage": _cabbage(k, c)
			"shelf": _shelf(k, r, c, rng)
			"freezer": _freezers(k, r, rng)
			"cheese": _cheese(k, c)
			"register": _register(k, c)
			"boxes":
				k.block(c + Vector3(0, 0.25, 0), Vector3(1.0, 0.06, 0.6), GRAY)
				for x in [-0.8, 0.8]:
					for z in [-0.4, 0.4]: k.ball(c + Vector3(x, 0.1, z), Vector3(0.1, 0.1, 0.1), Looks.INK)
				for b in [[-0.45, 0.6, 0.4], [0.45, 0.55, 0.36], [-0.1, 1.15, 0.3]]:
					k.block(c + Vector3(b[0], b[1], 0), Vector3(b[2], 0.28, 0.4), Color("c98f55"))
					k.block(c + Vector3(b[0], b[1], 0), Vector3(0.06, 0.285, 0.405), Color("e8c08a"))
			"planter":
				k.block(c + Vector3(0, 0.3, 0), Vector3(0.95, 0.32, 0.4), CREAM)
				for i in 5: k.ball(c + Vector3(-0.72 + i * 0.36, 0.72, (i % 2) * 0.12), Vector3(0.28, 0.27, 0.28), Color("6f9e45").lightened(0.08 * (i % 2)))
	_ropes(k)
	Kit.show_mesh(parent, k.mesh())
	var chef := Puppet.new()
	parent.add_child(chef)
	chef.setup(-1, false, 0.0)
	chef.sync(CHEF, 0.0, 0, 0)
	for l in [["HEAD CABBAGE", Vector3(CABBAGE.x, 3.0, CABBAGE.y), 60], ["FREE CHEESE", Vector3(0, 3.0, 1.4), 60],
			["REGISTER 0\n(closed)", Vector3(register.x, 2.3, 3.4), 56]]:
		Kit.label(parent, l[0], l[1], l[2]).visibility_range_begin = 5.0


func _floor(parent: Node3D) -> void:
	var img := Image.create(24, 18, false, Image.FORMAT_RGB8)
	for x in 24:
		for y in 18:
			img.set_pixel(x, y, Color("ecd5b8") if (x + y) % 2 == 0 else Color("e5caab"))
	var plane := PlaneMesh.new()
	plane.size = HALF * 2
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 0.9
	Kit.show_mesh(parent, plane).material_override = m


## One-sided, so the camera can back out through a wall and still see in.
func _walls(k: Kit) -> void:
	for w in [[24.0, Vector3(0, 0, -9), 0.0], [24.0, Vector3(0, 0, 9), PI], [18.0, Vector3(-12, 0, 0), PI / 2], [18.0, Vector3(12, 0, 0), -PI / 2]]:
		var inward := Vector3(sin(w[2]), 0, cos(w[2])) * 0.01
		k.panel(w[1] + Vector3(0, 1.1, 0), Vector2(w[0], 2.2), w[2], CREAM)
		k.panel(w[1] + Vector3(0, 1.15, 0) + inward, Vector2(w[0], 0.22), w[2], RED)
		k.panel(w[1] + Vector3(0, 0.85, 0) + inward, Vector2(w[0], 0.08), w[2], RED)
		k.panel(w[1] + Vector3(0, 2.1, 0) + inward, Vector2(w[0], 0.3), w[2], TEAL)
		k.panel(w[1] + Vector3(0, 0.12, 0) + inward, Vector2(w[0], 0.24), w[2], TEAL)
	# Front doors.
	for d in [[0.0, 1.1, 5.0, 2.2, TEAL, 0.02], [0.0, 1.0, 4.3, 2.0, Color("7fa9b8"), 0.03], [-1.05, 0.98, 1.85, 1.8, Color("cfeaf0"), 0.04],
			[1.05, 0.98, 1.85, 1.8, Color("cfeaf0"), 0.04], [0.0, 1.0, 4.2, 0.14, RED, 0.05], [0.0, 2.15, 5.2, 0.4, RED, 0.05]]:
		k.panel(Vector3(d[0], d[1], 9.0 - d[5]), Vector2(d[2], d[3]), PI, d[4])
	k.crate(Vector3(0, 0.01, 8.0), Vector3(2.1, 0.012, 0.75), Color("8d837d"))
	# Cart banner.
	k.panel(Vector3(-7.4, 1.35, -8.97), Vector2(1.3, 1.5), 0, RED)
	k.panel(Vector3(-7.4, 1.45, -8.96), Vector2(0.65, 0.35), 0, CREAM)
	for x in [-0.2, 0.2]: k.ball(Vector3(-7.4 + x, 1.12, -8.95), Vector3(0.08, 0.08, 0.02), CREAM)


func _fruit(k: Kit, r: Rect2, bins: int, tall: bool, colors: Array) -> void:
	var c := r.get_center()
	k.block(Vector3(c.x, 0.3, c.y), Vector3(r.size.x / 2, 0.32, r.size.y / 2), WOOD)
	k.block(Vector3(c.x, 0.06, c.y), Vector3(r.size.x / 2 + 0.03, 0.09, r.size.y / 2 + 0.03), TEAL)
	for b in bins:
		var size := Vector2(r.size.x, r.size.y / bins) if tall else Vector2(r.size.x / bins, r.size.y)
		var o := r.position + (Vector2(0, size.y * b) if tall else Vector2(size.x * b, 0)) + size / 2
		k.block(Vector3(o.x, 0.62, o.y), Vector3(size.x / 2 - 0.04, 0.06, size.y / 2 - 0.04), WOOD.darkened(0.25))
		for i in 3:
			for j in 3:
				var at := Vector3(o.x + (i - 1) * size.x * 0.28, 0.78, o.y + (j - 1) * size.y * 0.28)
				var banana: bool = colors[b] == Color("f4c93c")
				k.ball(at, Vector3(0.2, 0.1, 0.1) if banana else Vector3(0.18, 0.17, 0.18), colors[b], Vector3(0, 0.5, 0.3 if banana else 0.0))


func _melons(k: Kit, r: Rect2, c: Vector3) -> void:
	k.block(c + Vector3(0, 0.35, 0), Vector3(r.size.x / 2, 0.36, r.size.y / 2), WOOD)
	k.block(c + Vector3(0, 0.06, 0), Vector3(r.size.x / 2 + 0.03, 0.09, r.size.y / 2 + 0.03), TEAL)
	for i in 4:
		for j in 2:
			var at := c + Vector3(-0.32 + j * 0.64, 0.92, -1.08 + i * 0.72)
			if (i + j) % 3 == 0: # Cantaloupe. Don't tell it anything.
				k.ball(at, Vector3(0.3, 0.29, 0.3), Color("d8c27c"))
			else:
				k.ball(at, Vector3(0.32, 0.3, 0.36), Color("3f8a3d"))
				for s in 3: k.ball(at, Vector3(0.325, 0.305, 0.07), Color("7dbb55"), Vector3(0, s * PI / 3, 0))


func _cabbage(k: Kit, c: Vector3) -> void:
	k.can(c + Vector3(0, 0.45, 0), Vector3(0.68, 0.46, 0.68), Color("a5272f"), Vector3.ZERO, 0.12)
	for i in 14: # Royal drapery.
		var w := TAU * i / 14.0
		k.can(c + Vector3(sin(w) * 0.63, 0.4, cos(w) * 0.63), Vector3(0.08, 0.4, 0.08), Color("b9323a") if i % 2 else Color("8f1f28"))
		k.ball(c + Vector3(sin(w) * 0.66, 0.8, cos(w) * 0.66), Vector3(0.09, 0.07, 0.09), Looks.GOLD)
	k.ball(c + Vector3(0, 1.62, 0), Vector3(0.7, 0.7, 0.7), Color("cbe896"))
	for layer in 2:
		for i in 6: # Leaves, with a pale rib and a frilly edge.
			var w := TAU * (i + layer * 0.5) / 6.0
			var face := Basis(Vector3.UP, w) * Basis(Vector3.RIGHT, 0.12 + layer * 0.22)
			var mid := c + Vector3(sin(w), 0, cos(w)) * (0.55 + layer * 0.16) + Vector3(0, 1.62 - layer * 0.22, 0)
			var green := Color("a9d56a") if layer == 0 else Color("7fb948")
			var rot := face.get_euler()
			k.ball(mid, Vector3(0.5, 0.56, 0.16), green, rot)
			k.ball(mid + face * Vector3(0, -0.08, 0.13), Vector3(0.035, 0.44, 0.04), Color("eaf6cd"), rot)
			for side in [-1, 1]:
				k.ball(mid + face * Vector3(side * 0.16, 0.08, 0.12), Vector3(0.022, 0.24, 0.03), Color("d4eca6"), (face * Basis(Vector3.BACK, -side * 0.7)).get_euler())
			for j in 9:
				var u := lerpf(-1.25, 1.25, j / 8.0)
				k.ball(mid + face * Vector3(sin(u) * 0.48, cos(u) * 0.54, 0.05 + (j % 2) * 0.05), Vector3(0.12, 0.1, 0.1), green.lightened(0.12))


func _shelf(k: Kit, r: Rect2, c: Vector3, rng: RandomNumberGenerator) -> void:
	k.block(c + Vector3(0, 0.1, 0), Vector3(r.size.x / 2 + 0.03, 0.12, r.size.y / 2 + 0.03), TEAL)
	k.crate(c + Vector3(0, 0.75, 0), Vector3(0.3, 0.65, r.size.y / 2 - 0.1), CREAM.darkened(0.12))
	k.block(c + Vector3(0, 1.45, 0), Vector3(r.size.x / 2, 0.07, r.size.y / 2), CREAM)
	var brands := [Color("e2574c"), Color("f2b838"), Color("4f8fc0"), Color("8d7cc3"), Color("6fae6b"), Color("f08a4b")]
	for row in 3:
		var y := 0.24 + row * 0.4
		k.crate(c + Vector3(0, y, 0), Vector3(r.size.x / 2 - 0.02, 0.02, r.size.y / 2 - 0.03), CREAM.lightened(0.2))
		for side in [-1, 1]:
			var col: Color = brands[rng.randi() % brands.size()]
			for i in 12:
				if i % 3 == 0: col = brands[rng.randi() % brands.size()]
				k.crate(c + Vector3(side * 0.41, y + 0.16, -r.size.y / 2 + 0.28 + i * 0.367), Vector3(0.1, 0.13, 0.145), col)
				k.crate(c + Vector3(side * 0.415, y + 0.15, -r.size.y / 2 + 0.28 + i * 0.367), Vector3(0.1, 0.045, 0.1), col.lightened(0.55))


func _freezers(k: Kit, r: Rect2, rng: RandomNumberGenerator) -> void:
	for i in 4:
		var c := Vector3(r.position.x + 0.8 + i * 1.6, 0, r.get_center().y)
		k.block(c + Vector3(0, 1.0, 0), Vector3(0.79, 1.0, 0.62), Color("5f9ca3"))
		k.crate(c + Vector3(0, 0.85, 0.6), Vector3(0.64, 0.66, 0.02), Color("e4f6fb"))
		for row in 3:
			k.crate(c + Vector3(0, 0.3 + row * 0.42, 0.63), Vector3(0.64, 0.015, 0.03), Color("a9cfd8"))
			for j in 2:
				k.block(c + Vector3(-0.3 + j * 0.6, 0.43 + row * 0.42, 0.62), Vector3(0.21, 0.11, 0.04),
					[Color("b79be0"), Color("f3b95f"), Color("f2a1b5"), Color("8ad0c8")][rng.randi() % 4])
		for a in 3: # Snowflake.
			k.block(c + Vector3(0, 1.74, 0.63), Vector3(0.15, 0.02, 0.015), Color.WHITE, Vector3(0, 0, a * PI / 3))
		k.can(c + Vector3(0.7, 0.85, 0.66), Vector3(0.025, 0.28, 0.025), CREAM)


func _cheese(k: Kit, c: Vector3) -> void:
	var yellow := Color("f6c644")
	k.put(0.3, 0.6, c + Vector3(0, 0.42, 0.42), Vector3(1.6, 0.42, 0.38), Color("eeb02f"))
	k.put(0.3, 0.6, c + Vector3(0, 0.88, 0.42), Vector3(1.63, 0.06, 0.42), CREAM)
	k.crate(c + Vector3(0, 1.25, -0.72), Vector3(1.4, 1.2, 0.04), Color("c98a22"))
	for x in [-1.45, 1.45]:
		k.can(c + Vector3(x, 1.3, 0.7), Vector3(0.05, 1.1, 0.05), Color("8a5230"))
		k.crate(c + Vector3(x, 0.6, -0.3), Vector3(0.08, 0.6, 0.45), Color("eeb02f"))
	for i in 8: # Awning.
		var x := -1.54 + i * 0.44
		var col := yellow if i % 2 == 0 else Looks.CREAM
		k.block(c + Vector3(x, 2.42, 0), Vector3(0.225, 0.06, 0.95), col, Vector3(0.14, 0, 0))
		k.ball(c + Vector3(x, 2.22, 0.93), Vector3(0.22, 0.16, 0.06), col)
	k.put(0.35, 0.8, c + Vector3(0, 1.06, 0.42), Vector3(0.34, 0.14, 0.24), yellow)
	for h in [[-0.15, 0.1], [0.12, -0.02], [0.2, 0.14]]:
		k.ball(c + Vector3(h[0], 1.06 + h[1] * 0.5, 0.64), Vector3(0.05, 0.05, 0.03), Color("d99a24"))
	for x in [-0.95, 0.95]:
		k.can(c + Vector3(x, 0.96, 0.42), Vector3(0.3, 0.025, 0.25), Color.WHITE)
		for i in 5:
			var at := c + Vector3(x - 0.16 + i * 0.08, 1.03, 0.36 + (i % 2) * 0.14)
			k.block(at, Vector3(0.045, 0.045, 0.045), yellow)
			k.can(at + Vector3(0, 0.1, 0), Vector3(0.008, 0.07, 0.008), WOOD)
	k.put(0.3, 0.6, c + Vector3(0, 0.45, 0.8), Vector3(0.36, 0.2, 0.03), yellow.lightened(0.15))
	for h in [[-0.15, 0.08], [0.05, -0.06], [0.2, 0.05]]:
		k.ball(c + Vector3(h[0], 0.45 + h[1], 0.825), Vector3(0.06, 0.05, 0.015), Color("e0a02a"))


func _register(k: Kit, c: Vector3) -> void:
	k.block(c + Vector3(0, 0.4, 0), Vector3(0.45, 0.4, 1.1), Color("d7d2c8"))
	k.block(c + Vector3(0, 0.08, 0), Vector3(0.47, 0.1, 1.12), TEAL)
	k.crate(c + Vector3(0, 0.81, 0.25), Vector3(0.3, 0.02, 0.75), Color("55565c"))
	k.can(c + Vector3(0.2, 1.05, -0.75), Vector3(0.04, 0.25, 0.04), GRAY)
	k.block(c + Vector3(0.1, 1.35, -0.75), Vector3(0.26, 0.18, 0.05), Color("6d757a"), Vector3(-0.2, 0, 0))
	k.block(c + Vector3(0.1, 1.355, -0.71), Vector3(0.21, 0.13, 0.03), Color("63c7b5"), Vector3(-0.2, 0, 0))


func _ropes(k: Kit) -> void:
	var posts := [Vector3(9.95, 0, 5.15), Vector3(11.25, 0, 5.15)]
	for p in posts:
		k.can(p + Vector3(0, 0.45, 0), Vector3(0.045, 0.45, 0.045), Looks.GOLD)
		k.can(p + Vector3(0, 0.04, 0), Vector3(0.17, 0.05, 0.17), Looks.GOLD)
		k.ball(p + Vector3(0, 0.95, 0), Vector3(0.085, 0.085, 0.085), Looks.GOLD)
	for i in 13:
		var t := i / 12.0
		k.ball(posts[0].lerp(posts[1], t) + Vector3(0, 0.8 - sin(t * PI) * 0.22, 0), Vector3(0.07, 0.045, 0.045), RED)
