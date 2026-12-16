class_name Puppet
extends Node3D
## What everyone sees: a capsule with big eyes, noodle arms and a hat.

var costume := 0
var is_cop := false
var act := 0
var act_seq := -1
var act_time := 0.0
var goal_pos := Vector3.ZERO
var goal_yaw := 0.0
var walk := 0.0
var speed := 0.0
var seen_once := false

var rig := Node3D.new()
var arms: Array[Node3D] = []
var feet: Array[MeshInstance3D] = []
var net: Node3D
var bubble: Label3D
var bubble_left := 0.0


func setup(p_costume: int, p_cop: bool, tint: float) -> void:
	costume = p_costume
	is_cop = p_cop
	walk = tint * TAU
	add_child(rig)
	var skin := Color.from_hsv(tint, 0.38, 0.95)
	if is_cop: skin = Color("3d5a98")
	var cap := CapsuleMesh.new()
	cap.radius = 0.32
	cap.height = 1.35
	Store.add_mesh(rig, cap, skin, Vector3(0, 0.82, 0))
	for side in [-1, 1]:
		Store.ball(rig, 0.12, Color.WHITE, Vector3(side * 0.13, 1.2, 0.25))
		Store.ball(rig, 0.055, Color.BLACK, Vector3(side * 0.12, 1.2 + side * 0.015, 0.35))
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.34, 0.98, 0)
		rig.add_child(arm)
		var a := CapsuleMesh.new()
		a.radius = 0.075
		a.height = 0.55
		Store.add_mesh(arm, a, skin.darkened(0.12), Vector3(0, -0.25, 0))
		arms.append(arm)
		var foot := Store.ball(self, 0.14, Color("3b3340"), Vector3(side * 0.15, 0.1, 0.05))
		foot.scale = Vector3(1, 0.7, 1.4)
		feet.append(foot)
	_dress()
	bubble = Store.sign_text(self, "", Vector3(0, 2.15, 0), 64)
	bubble.modulate = Color.WHITE
	bubble.no_depth_test = true
	bubble.visibility_range_begin = 0.0
	bubble.fixed_size = true # Readable up close and across the store.
	bubble.pixel_size = 0.0007
	bubble.outline_size = 18
	bubble.visible = false


func _cyl(parent: Node3D, top: float, bottom: float, h: float, c: Color, at: Vector3) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 20
	return Store.add_mesh(parent, m, c, at)


func _dress() -> void:
	if is_cop:
		_cyl(rig, 0.34, 0.28, 0.2, Color("22345f"), Vector3(0, 1.52, 0))
		Store.box(rig, Vector3(0.42, 0.04, 0.25), Color("11182c"), Vector3(0, 1.44, 0.3))
		Store.ball(rig, 0.07, Color("ffd23f"), Vector3(0, 1.54, 0.31))
		net = Node3D.new()
		net.position = Vector3(0, -0.5, 0)
		arms[1].add_child(net)
		var stick := _cyl(net, 0.03, 0.03, 1.2, Color("8a5a35"), Vector3(0, 0, 0.6))
		stick.rotation.x = PI / 2
		var ring := TorusMesh.new()
		ring.inner_radius = 0.36
		ring.outer_radius = 0.42
		Store.add_mesh(net, ring, Color("eeeeee"), Vector3(0, 0, 1.55))
		var bag := _cyl(net, 0.38, 0.08, 0.6, Color(1, 1, 1, 0.45), Vector3(0, -0.3, 1.55))
		(bag.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		return
	match costume:
		Tuning.Costume.SANTA:
			_cyl(rig, 0.02, 0.3, 0.55, Color("d62839"), Vector3(0, 1.7, 0))
			_cyl(rig, 0.34, 0.34, 0.12, Color.WHITE, Vector3(0, 1.43, 0))
			Store.ball(rig, 0.1, Color.WHITE, Vector3(0, 1.99, 0))
			var beard := Store.ball(rig, 0.22, Color.WHITE, Vector3(0, 0.98, 0.22))
			beard.scale = Vector3(1, 1.1, 0.6)
		Tuning.Costume.COWBOY:
			_cyl(rig, 0.58, 0.58, 0.05, Color("8a5a35"), Vector3(0, 1.42, 0))
			_cyl(rig, 0.2, 0.28, 0.32, Color("9c6b41"), Vector3(0, 1.6, 0))
			var scarf := _cyl(rig, 0.35, 0.35, 0.12, Color("d62839"), Vector3(0, 0.98, 0))
			scarf.scale = Vector3(1, 1, 1.02)
		Tuning.Costume.LOBSTER:
			_cyl(rig, 0.2, 0.34, 0.28, Color("e63946"), Vector3(0, 1.5, 0))
			for side in [-1, 1]:
				var feeler := _cyl(rig, 0.015, 0.03, 0.6, Color("e63946"), Vector3(side * 0.2, 1.85, 0.05))
				feeler.rotation.z = -side * 0.4
			for arm in arms:
				var claw := Store.ball(arm, 0.2, Color("e63946"), Vector3(0, -0.6, 0))
				claw.scale = Vector3(0.7, 1.3, 1)


func wear_clown_shoes(count: int) -> void:
	for f in feet:
		(f.material_override as StandardMaterial3D).albedo_color = Color("ff3b6b")
		f.scale = Vector3(1.2, 0.8, 1.4) * (1.0 + 0.35 * mini(count, 6))


func say(text: String) -> void:
	bubble.text = text
	bubble.visible = true
	bubble_left = 2.4


func sync(p: Vector2, yaw: float, p_act: int, seq: int) -> void:
	goal_pos = Vector3(p.x, 0, p.y)
	goal_yaw = yaw
	if not seen_once:
		seen_once = true
		position = goal_pos
		rotation.y = yaw
	if seq != act_seq:
		act_seq = seq
		act_time = 0.0
	act = p_act


func _process(dt: float) -> void:
	var k := 1.0 - exp(-14.0 * dt)
	var before := position
	position = position.lerp(goal_pos, k)
	rotation.y = lerp_angle(rotation.y, goal_yaw, k)
	speed = lerpf(speed, before.distance_to(position) / maxf(dt, 0.001), 1.0 - exp(-12.0 * dt))
	act_time += dt
	if bubble_left > 0:
		bubble_left -= dt
		bubble.visible = bubble_left > 0
	_animate(dt)


func _animate(dt: float) -> void:
	var t := act_time
	var stride := clampf(speed / 1.9, 0, 1)
	walk += dt * 9.0 * stride
	var s := sin(walk)
	# Default: a waddle.
	var at := Vector3(0, absf(s) * 0.07 * stride, 0)
	var rot := Vector3(0.1 * stride, 0, s * 0.16 * stride)
	var l := Vector3(s * 0.7 * stride, 0, -0.25)
	var r := Vector3(-s * 0.7 * stride, 0, 0.25)
	feet[0].position.z = 0.05 - s * 0.2 * stride
	feet[1].position.z = 0.05 + s * 0.2 * stride
	match act:
		Body.Act.MELON: # Leaning in to whisper.
			rot.x = 0.5 + sin(t * 3) * 0.06
			l = Vector3(-2.0, 0, 0.4)
			r = Vector3(-1.3, 0, 0.2)
		Body.Act.QUEUE: # Shifting weight, checking a watch that isn't there.
			rot.z = sin(t * 2) * 0.1
			r = Vector3(-1.6 if fmod(t, 3.0) > 1.6 else 0.0, 0, 0.1)
		Body.Act.FREEZER: # The long sigh.
			var sigh := sin(t * 1.6)
			rot.x = 0.12 + sigh * 0.1
			at.y = sigh * 0.03
			l = Vector3(0, 0, -0.25 - sigh * 0.15)
			r = Vector3(0, 0, 0.25 + sigh * 0.15)
		Body.Act.SIGNATURE:
			match costume:
				Tuning.Costume.SANTA: # Belly laugh.
					at.y = absf(sin(t * 9)) * 0.12
					rot.x = -0.2
					l = Vector3(-0.9, 0, 0.5)
					r = Vector3(-0.9, 0, -0.5)
				Tuning.Costume.COWBOY: # Lasso.
					r = Vector3(PI, 0, 0.35 * sin(t * 14))
					l = Vector3(0, 0, -0.9)
					rot.z = sin(t * 14) * 0.12
				Tuning.Costume.LOBSTER: # Scuttle.
					at.x = sin(t * 8) * 0.2
					l = Vector3(-2.2, 0, -0.5 + sin(t * 20) * 0.25)
					r = Vector3(-2.2, 0, 0.5 - sin(t * 20) * 0.25)
		Body.Act.SALUTE: # Hand to forehead, chest out.
			rot.x = -0.1
			at.y = absf(sin(t * 4)) * 0.03
			r = Vector3(-2.5, 0, -0.75)
			l = Vector3.ZERO
		Body.Act.TANTRUM:
			at.y = absf(sin(t * 12)) * 0.3
			rot.z = sin(t * 17) * 0.25
			l = Vector3(0, 0, -2.4 + sin(t * 22) * 0.5)
			r = Vector3(0, 0, 2.4 - sin(t * 22) * 0.5)
		Body.Act.CAUGHT: # Lying down, accepting it.
			rot.x = -PI / 2
			at = Vector3(0, 0.35, 0.6)
			l = Vector3(0, 0, -1.2)
			r = Vector3(0, 0, 1.2)
		Body.Act.SWING:
			var w := clampf(t / 0.3, 0, 1)
			r = Vector3(lerpf(-2.8, -0.2, w), 0, 0.1)
			rot.x = w * 0.3
		Body.Act.WORRY: # Pointing.
			r = Vector3(-PI / 2, 0, 0)
			at.y = absf(sin(t * 10)) * 0.06
	var k := 1.0 - exp(-18.0 * dt)
	rig.position = rig.position.lerp(at, k)
	rig.rotation = rig.rotation.lerp(rot, k)
	arms[0].rotation = arms[0].rotation.lerp(l, k)
	arms[1].rotation = arms[1].rotation.lerp(r, k)
