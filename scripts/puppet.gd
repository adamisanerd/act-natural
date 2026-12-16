class_name Puppet
extends Node3D
## What everyone sees: one person, waddling about. Looks come from looks.gd.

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
var head: Node3D
var arms: Array[Node3D] = []
var legs: Array[Node3D] = []
var holds := false
var shoes := 0
var shoe_meshes: Array[Node3D] = []
var bubble: Label3D
var bubble_left := 0.0

static var _shadow: ShaderMaterial


func setup(p_costume: int, p_cop: bool, tint: float) -> void:
	costume = p_costume
	is_cop = p_cop
	walk = tint * TAU
	add_child(rig)
	var look := Looks.get_look(costume, is_cop, tint)
	holds = look.holds
	Kit.show_mesh(rig, look.body)
	head = Kit.show_mesh(rig, look.head, Vector3(0, 1.16, 0.02))
	for i in 2:
		var side := -1 if i == 0 else 1
		legs.append(Kit.show_mesh(rig, look.leg_l if i == 0 else look.leg_r, Vector3(side * look.hip, 0.41, 0)))
		arms.append(Kit.show_mesh(rig, look.arm_l if i == 0 else look.arm_r, Vector3(side * look.shoulder, 0.81, 0)))
	if is_cop: _give_net()
	_add_shadow()
	bubble = Kit.label(self, "", Vector3(0, 2.15, 0), 64)
	bubble.no_depth_test = true
	bubble.fixed_size = true # Readable up close and across the store.
	bubble.pixel_size = 0.0007
	bubble.outline_size = 20
	bubble.visible = false


func _give_net() -> void:
	var k := Kit.new()
	var pole := Vector3(PI / 2, 0, 0)
	k.can(Vector3(0, -0.42, 0.45), Vector3(0.028, 0.62, 0.028), Looks.GOLD, pole)
	for i in 48:
		var w := TAU * i / 48.0
		k.ball(Vector3(sin(w) * 0.3, -0.42, 1.38 + cos(w) * 0.33), Vector3(0.04, 0.04, 0.04), Looks.GOLD)
	for i in 10: # Netting.
		var w := TAU * i / 10.0
		for j in 5:
			var u := (j + 0.5) / 5.0
			k.ball(Vector3(sin(w) * 0.29 * cos(u * 1.4), -0.44 - u * 0.4, 1.38 + cos(w) * 0.32 * cos(u * 1.4)), Vector3(0.022, 0.045, 0.022), Color.WHITE)
	Kit.show_mesh(arms[1], k.mesh())


## A soft blob under the feet, so people look planted even with shadows off.
func _add_shadow() -> void:
	if _shadow == null:
		_shadow = ShaderMaterial.new()
		_shadow.shader = Shader.new()
		_shadow.shader.code = """shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
void fragment() { ALBEDO = vec3(0.35, 0.2, 0.15); ALPHA = 0.38 * smoothstep(0.5, 0.15, distance(UV, vec2(0.5))); }"""
	var q := PlaneMesh.new()
	q.size = Vector2(1.15, 1.05)
	var mi := Kit.show_mesh(self, q, Vector3(0, 0.015, 0))
	mi.material_override = _shadow
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func wear_clown_shoes(count: int) -> void:
	shoes = count
	if shoe_meshes.is_empty():
		var k := Kit.new()
		k.put(0.7, 0.8, Vector3(0, -0.32, 0.12), Vector3(0.15, 0.1, 0.27), Color("ff3b5c"))
		k.ball(Vector3(0, -0.27, 0.34), Vector3(0.08, 0.08, 0.08), Looks.GOLD)
		for l in legs: shoe_meshes.append(Kit.show_mesh(l, k.mesh()))
	for m in shoe_meshes:
		var f := 1.0 + 0.16 * mini(count, 6)
		m.scale = Vector3(f, 1.0, f)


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
	var at := Vector3(0, absf(s) * 0.06 * stride, 0)
	var rot := Vector3(0.08 * stride, 0, s * 0.13 * stride)
	var l := Vector3(s * 0.8 * stride, 0, -0.22)
	var r := Vector3(-s * 0.8 * stride, 0, 0.22)
	var kick := Vector2(-s, s) * 0.75 * stride
	var nod := Vector3(0, sin(walk * 0.31 + act_time * 0.7) * 0.12, -s * 0.06 * stride)
	if holds: # Hugging the groceries.
		l = Vector3(-1.05, 0, 0.45)
		r = Vector3(-1.05, 0, -0.45)
	if costume == -1: # The cheese man loves his job.
		l = Vector3(-0.3, 0, -1.9 + sin(act_time * 3) * 0.25)
		r = Vector3(-0.3, 0, 1.9 + sin(act_time * 3) * 0.25)
		nod.z = sin(act_time * 3) * 0.12
	if is_cop: r = Vector3(-1.4 - s * 0.12 * stride, 0, 0.3)
	match act:
		Body.Act.MELON: # Leaning in to whisper.
			rot.x = 0.38 + sin(t * 3) * 0.06
			nod.y = sin(t * 2) * 0.25
			l = Vector3(-2.0, 0, 0.4)
			r = Vector3(-1.3, 0, 0.2)
		Body.Act.QUEUE: # Shifting weight, checking a watch that isn't there.
			rot.z = sin(t * 2) * 0.1
			if fmod(t, 3.0) > 1.6:
				r = Vector3(-1.6, 0, -0.3)
				nod.x = 0.3
		Body.Act.FREEZER: # The long sigh.
			var sigh := sin(t * 1.6)
			rot.x = 0.08 + sigh * 0.07
			nod.x = 0.15 + sigh * 0.2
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
				Tuning.Costume.SCUBA: # Flop about in fins.
					kick = Vector2(sin(t * 9), -sin(t * 9)) * 0.9
					at.y = absf(sin(t * 9)) * 0.08
					rot.z = sin(t * 9) * 0.15
					l = Vector3(-1.5 + sin(t * 9) * 0.6, 0, -0.5)
					r = Vector3(-1.5 - sin(t * 9) * 0.6, 0, 0.5)
		Body.Act.SAMPLE: # Take one. Chew. Be amazed by cheese.
			if t < 0.8:
				r = Vector3(-1.4, 0, 0)
			elif t < 2.0:
				r = Vector3(-2.3, 0, -0.5)
				nod.x = sin(t * 22) * 0.07
			else:
				at.y = absf(sin(t * 6)) * 0.12
				l = Vector3(0, 0, -2.3)
				r = Vector3(0, 0, 2.3)
				nod.x = -0.25
		Body.Act.SALUTE: # Hand to forehead, chest out.
			rot.x = -0.1
			at.y = absf(sin(t * 4)) * 0.03
			r = Vector3(-2.35, 0, -0.95)
			l = Vector3.ZERO
		Body.Act.TANTRUM:
			at.y = absf(sin(t * 12)) * 0.3
			rot.z = sin(t * 17) * 0.25
			l = Vector3(0, 0, -2.4 + sin(t * 22) * 0.5)
			r = Vector3(0, 0, 2.4 - sin(t * 22) * 0.5)
		Body.Act.CAUGHT: # Lying down, accepting it.
			rot.x = -PI / 2
			at = Vector3(0, 0.3, 0.7)
			kick = Vector2(sin(t * 2) * 0.15, -sin(t * 2) * 0.15)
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
	head.rotation = head.rotation.lerp(nod, k)
	legs[0].rotation.x = lerpf(legs[0].rotation.x, kick.x, k)
	legs[1].rotation.x = lerpf(legs[1].rotation.x, kick.y, k)
