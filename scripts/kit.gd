class_name Kit
extends RefCounted
## Builds soft, clay-like models out of puffy shapes and melts them into one
## mesh, so a whole person costs a phone only a handful of draws.

static var _shapes := {}
static var _mat: StandardMaterial3D

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var idx := PackedInt32Array()


static func _pow(v: float, e: float) -> float:
	return signf(v) * pow(absf(v), e)


## e1 rounds it seen from the side, e2 seen from above. 1 = ball, 0.3 = soft box.
## taper narrows the top (1 = a point).
static func _shape(e1: float, e2: float, taper: float, seg: int, rings: int) -> Array:
	var key := [e1, e2, taper, seg]
	if _shapes.has(key):
		return _shapes[key]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ix := PackedInt32Array()
	for i in rings + 1:
		var a := -PI / 2 + PI * i / rings
		var ca := maxf(cos(a), 0.0)
		for j in seg + 1:
			var w := TAU * j / seg
			var y := _pow(sin(a), e1)
			var t := 1.0 - taper * (y + 1.0) * 0.5
			v.append(Vector3(_pow(ca, e1) * _pow(sin(w), e2) * t, y, _pow(ca, e1) * _pow(cos(w), e2) * t))
			n.append(Vector3(_pow(ca, 2 - e1) * _pow(sin(w), 2 - e2), _pow(sin(a), 2 - e1) + taper * 0.5 * ca,
				_pow(ca, 2 - e1) * _pow(cos(w), 2 - e2)).normalized())
	for i in rings:
		for j in seg:
			var p := i * (seg + 1) + j
			var q := p + seg + 1
			ix.append_array([p, q, p + 1, p + 1, q, q + 1])
	_shapes[key] = [v, n, ix]
	return _shapes[key]


func put(e1: float, e2: float, at: Vector3, half: Vector3, c: Color, rot := Vector3.ZERO, taper := 0.0) -> void:
	var big := maxf(half.x, maxf(half.y, half.z))
	var s := _shape(e1, e2, taper, 8, 6) if big < 0.1 else _shape(e1, e2, taper, 16, 10)
	_add(s, Transform3D(Basis.from_euler(rot) * Basis.from_scale(half), at), c)


func ball(at: Vector3, half: Vector3, c: Color, rot := Vector3.ZERO) -> void:
	put(1, 1, at, half, c, rot)


func block(at: Vector3, half: Vector3, c: Color, rot := Vector3.ZERO) -> void:
	put(0.3, 0.3, at, half, c, rot)


func can(at: Vector3, half: Vector3, c: Color, rot := Vector3.ZERO, taper := 0.0) -> void:
	put(0.3, 1, at, half, c, rot, taper)


## A plain 12-triangle box, for shelves full of them.
func crate(at: Vector3, half: Vector3, c: Color) -> void:
	if not _shapes.has("crate"):
		var m := BoxMesh.new()
		m.size = Vector3(2, 2, 2)
		var a := m.surface_get_arrays(0)
		_shapes.crate = [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_INDEX]]
	_add(_shapes.crate, Transform3D(Basis.from_scale(half), at), c)


## A flat rectangle you can only see from its front, for walls.
func panel(at: Vector3, size: Vector2, yaw: float, c: Color) -> void:
	if not _shapes.has("panel"):
		var m := QuadMesh.new()
		var a := m.surface_get_arrays(0)
		_shapes.panel = [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_INDEX]]
	_add(_shapes.panel, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(size.x, size.y, 1)), at), c)


func _add(s: Array, t: Transform3D, c: Color) -> void:
	var base := verts.size()
	verts.append_array(t * (s[0] as PackedVector3Array))
	norms.append_array(Transform3D(t.basis.inverse().transposed(), Vector3.ZERO) * (s[1] as PackedVector3Array))
	var fill := PackedColorArray()
	fill.resize(s[0].size())
	fill.fill(c)
	cols.append_array(fill)
	for i: int in s[2]:
		idx.append(base + i)


func mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	for i in norms.size():
		norms[i] = norms[i].normalized()
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_NORMAL] = norms
	a[Mesh.ARRAY_COLOR] = cols
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, paint())
	return m


static func paint() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.85
	return _mat


static func show_mesh(parent: Node3D, m: Mesh, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = at
	parent.add_child(mi)
	return mi


static func label(parent: Node3D, text: String, at: Vector3, size := 80) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 26
	l.outline_modulate = Color("5a2a20")
	l.modulate = Color("fff6e6")
	l.pixel_size = 0.005
	l.position = at
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(l)
	return l
