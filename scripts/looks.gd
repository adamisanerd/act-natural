class_name Looks
extends RefCounted
## Who's who, from the concept art. Returns the meshes for one person.
## Costumes are always identical: a player's Santa must match an NPC's Santa,
## or hiders get caught for the wrong reason. Only plain shoppers vary.

const INK := Color("2a1f1f")
const HAIR := Color("4a2c22")
const PEACH := Color("f2b58d")
const NAVY := Color("34406f")
const GOLD := Color("f5bd32")
const CREAM := Color("fff1dc")
const SKINS := [Color("f2b58d"), Color("e8a274"), Color("c98256"), Color("99603d"), Color("6f4530")]
const HAIRS := [Color("4a2c22"), Color("2b2026"), Color("7a4526"), Color("e8e4e6"), Color("f2708c"), Color("b89ad8"), Color("d99a45")]
const TOPS := [Color("ef7f66"), Color("7fb685"), Color("f0c04a"), Color("8f86c9"), Color("5f93b8"), Color("e58fa5"),
	Color("8b8f99"), Color("2f7d72"), Color("f3ead9"), Color("c9503f")]
const PANTS := [Color("d9b88a"), Color("7d5aa0"), Color("41536f"), Color("5a3d31"), Color("2f5f5a"), Color("4b4b55")]
const SHOES := [Color("6b4130"), Color("8d78b5"), Color("3a3136"), Color("c9503f")]

static var _cache := {}


## { head, body, arm_l, arm_r, leg_l, leg_r, hip, shoulder, holds }
static func get_look(costume: int, cop: bool, tint: float) -> Dictionary:
	var key: Variant = "cop" if cop else (costume if costume != 0 else tint)
	if costume != 0 or cop:
		if not _cache.has(key): _cache[key] = _make(costume, cop, tint)
		return _cache[key]
	return _make(costume, cop, tint)


static func _make(costume: int, cop: bool, tint: float) -> Dictionary:
	var head := Kit.new()
	var body := Kit.new()
	var arms := [Kit.new(), Kit.new()]
	var legs := [Kit.new(), Kit.new()]
	var out := { hip = 0.16, shoulder = 0.33, holds = false }
	if cop: _cop(head, body, arms, legs, out)
	else:
		match costume:
			-1: _chef(head, body, arms, legs)
			Tuning.Costume.SANTA: _santa(head, body, arms, legs, out)
			Tuning.Costume.COWBOY: _cowboy(head, body, arms, legs)
			Tuning.Costume.LOBSTER: _lobster(head, body, arms, legs)
			Tuning.Costume.SCUBA: _scuba(head, body, arms, legs)
			_: _shopper(head, body, arms, legs, out, tint)
	out.head = head.mesh()
	out.body = body.mesh()
	out.arm_l = arms[0].mesh()
	out.arm_r = arms[1].mesh()
	out.leg_l = legs[0].mesh()
	out.leg_r = legs[1].mesh()
	return out


# --- Shared parts. Heads are built around (0,0,0); arms and legs hang down. ---

static func _face(k: Kit, skin: Color, brow: Color, angry := 0.12, thick := 0.028) -> void:
	k.put(0.8, 0.85, Vector3.ZERO, Vector3(0.35, 0.31, 0.31), skin)
	for s in [-1, 1]:
		k.ball(Vector3(s * 0.35, -0.03, 0), Vector3(0.06, 0.08, 0.05), skin.darkened(0.06))
		k.ball(Vector3(s * 0.125, 0.02, 0.297), Vector3(0.032, 0.042, 0.025), INK)
		k.block(Vector3(s * 0.135, 0.125, 0.285), Vector3(0.085, thick, 0.035), brow, Vector3(0, s * 0.2, s * angry))
	k.ball(Vector3(0, -0.03, 0.315), Vector3(0.04, 0.032, 0.035), skin.lerp(Color("e07a5a"), 0.35))
	k.block(Vector3(0, -0.125, 0.297), Vector3(0.045, 0.01, 0.015), INK)


static func _torso(k: Kit, c: Color, fat := 1.0) -> void:
	k.put(0.65, 0.8, Vector3(0, 0.63, 0), Vector3(0.29 * fat, 0.29, 0.22 * fat), c)


static func _hips(k: Kit, c: Color, fat := 1.0) -> void:
	k.put(0.6, 0.8, Vector3(0, 0.42, 0), Vector3(0.275 * fat, 0.13, 0.21 * fat), c)


static func _belt(k: Kit, c: Color, buckle: Color, fat := 1.0, y := 0.5) -> void:
	k.can(Vector3(0, y, 0), Vector3(0.298 * fat, 0.04, 0.232 * fat), c)
	k.block(Vector3(0, y, 0.232 * fat), Vector3(0.065, 0.05, 0.02), buckle)
	k.block(Vector3(0, y, 0.246 * fat), Vector3(0.038, 0.026, 0.014), c)


static func _arm(k: Kit, sleeve: Color, skin: Color, long := false) -> void:
	k.put(0.7, 1, Vector3(0, -0.11, 0), Vector3(0.095, 0.15, 0.095), sleeve)
	k.put(0.7, 1, Vector3(0, -0.26, 0), Vector3(0.078, 0.13, 0.078), sleeve if long else skin)
	k.ball(Vector3(0, -0.4, 0), Vector3(0.085, 0.085, 0.085), skin)


static func _leg(k: Kit, pants: Color, shoe: Color, shorts := Color.TRANSPARENT) -> void:
	k.put(0.5, 1, Vector3(0, -0.15, 0), Vector3(0.115, 0.2, 0.115), pants)
	if shorts.a > 0:
		k.put(0.5, 1, Vector3(0, -0.07, 0), Vector3(0.14, 0.13, 0.14), shorts)
	k.put(0.7, 0.8, Vector3(0, -0.34, 0.05), Vector3(0.115, 0.075, 0.18), shoe)


static func _curls(k: Kit, c: Color) -> void:
	for s in [-1, 1]:
		k.ball(Vector3(s * 0.31, 0.06, -0.1), Vector3(0.1, 0.11, 0.12), c)
		k.ball(Vector3(s * 0.29, -0.09, -0.14), Vector3(0.09, 0.09, 0.11), c)
	for x in [-0.15, 0.0, 0.15]:
		k.ball(Vector3(x, -0.05, -0.28), Vector3(0.13, 0.13, 0.09), c)


static func _mop(k: Kit, c: Color) -> void:
	k.put(0.85, 0.9, Vector3(0, 0.1, -0.05), Vector3(0.375, 0.27, 0.33), c)
	k.ball(Vector3(-0.1, 0.25, 0.17), Vector3(0.2, 0.09, 0.14), c, Vector3(0, 0, 0.2))
	k.ball(Vector3(0.16, 0.25, 0.15), Vector3(0.16, 0.08, 0.14), c, Vector3(0, 0, -0.25))


# --- The cast ---

static func _cop(h: Kit, b: Kit, a: Array, l: Array, out: Dictionary) -> void:
	out.hip = 0.19
	out.shoulder = 0.42
	_face(h, PEACH, HAIR, 0.42, 0.036)
	_curls(h, HAIR)
	for s in [-1, 1]: # The mustache does most of the policing.
		h.ball(Vector3(s * 0.09, -0.09, 0.32), Vector3(0.115, 0.055, 0.06), HAIR, Vector3(0, 0, -s * 0.3))
		h.ball(Vector3(s * 0.2, -0.115, 0.29), Vector3(0.06, 0.035, 0.04), HAIR, Vector3(0, 0, s * 0.5))
	h.can(Vector3(0, 0.33, 0), Vector3(0.2, 0.018, 0.2), NAVY.darkened(0.25)) # Very small hat.
	h.can(Vector3(0, 0.42, 0), Vector3(0.14, 0.1, 0.14), NAVY)
	h.can(Vector3(0, 0.365, 0), Vector3(0.147, 0.022, 0.147), INK)
	h.ball(Vector3(0, 0.43, 0.14), Vector3(0.05, 0.055, 0.02), GOLD)
	_hips(b, NAVY, 1.35)
	_torso(b, NAVY, 1.36)
	_belt(b, INK, GOLD, 1.36)
	b.put(0.6, 0.6, Vector3(0.15, 0.74, 0.275), Vector3(0.07, 0.08, 0.025), GOLD)
	b.block(Vector3(-0.17, 0.74, 0.28), Vector3(0.045, 0.075, 0.03), INK)
	b.can(Vector3(-0.19, 0.84, 0.27), Vector3(0.01, 0.06, 0.01), INK)
	for i in 2:
		_arm(a[i], NAVY, PEACH)
		_leg(l[i], NAVY, INK)


static func _santa(h: Kit, b: Kit, a: Array, l: Array, out: Dictionary) -> void:
	var red := Color("c8323a")
	var fur := Color("fff8ee")
	out.shoulder = 0.38
	_face(h, PEACH, fur)
	h.put(0.85, 0.9, Vector3(0, -0.05, -0.1), Vector3(0.36, 0.25, 0.27), fur)
	for p in [[0, -0.27, 0.2, 0.2], [-0.16, -0.2, 0.2, 0.14], [0.16, -0.2, 0.2, 0.14], [-0.26, -0.1, 0.13, 0.11], [0.26, -0.1, 0.13, 0.11],
			[-0.1, -0.34, 0.2, 0.12], [0.1, -0.34, 0.2, 0.12]]:
		h.ball(Vector3(p[0], p[1], p[2]), Vector3(p[3], p[3], p[3] * 0.75), fur)
	for s in [-1, 1]:
		h.ball(Vector3(s * 0.09, -0.085, 0.335), Vector3(0.11, 0.05, 0.05), fur.lightened(0.5), Vector3(0, 0, -s * 0.25))
	h.put(0.8, 1, Vector3(0, 0.27, -0.03), Vector3(0.33, 0.2, 0.31), red, Vector3.ZERO, 0.45)
	h.put(0.8, 1, Vector3(-0.14, 0.43, -0.05), Vector3(0.17, 0.14, 0.16), red, Vector3(0, 0, 0.9), 0.4)
	h.can(Vector3(0, 0.17, 0), Vector3(0.365, 0.055, 0.335), fur)
	h.ball(Vector3(-0.33, 0.39, -0.05), Vector3(0.095, 0.095, 0.095), fur)
	_hips(b, red, 1.25)
	_torso(b, red, 1.28)
	b.can(Vector3(0, 0.39, 0), Vector3(0.39, 0.055, 0.31), fur)
	b.put(0.4, 0.6, Vector3(0, 0.64, 0.265), Vector3(0.05, 0.22, 0.04), fur)
	_belt(b, INK, GOLD, 1.3)
	for i in 2:
		_arm(a[i], red, fur, true)
		a[i].can(Vector3(0, -0.33, 0), Vector3(0.1, 0.04, 0.1), fur)
		_leg(l[i], red, INK)
		l[i].can(Vector3(0, -0.24, 0), Vector3(0.14, 0.045, 0.14), fur)


static func _cowboy(h: Kit, b: Kit, a: Array, l: Array) -> void:
	var tan_hat := Color("cf9a5b")
	var leather := Color("8a5230")
	_face(h, PEACH, HAIR)
	_mop(h, HAIR)
	h.put(0.6, 1, Vector3(0, 0.25, -0.02), Vector3(0.6, 0.035, 0.44), tan_hat)
	for s in [-1, 1]: # Curled brim.
		h.ball(Vector3(s * 0.52, 0.31, -0.02), Vector3(0.13, 0.045, 0.33), tan_hat, Vector3(0, 0, s * 0.6))
		h.ball(Vector3(s * 0.1, 0.48, 0), Vector3(0.15, 0.12, 0.22), tan_hat)
	h.can(Vector3(0, 0.37, -0.01), Vector3(0.27, 0.13, 0.26), tan_hat, Vector3.ZERO, 0.15)
	h.can(Vector3(0, 0.3, -0.01), Vector3(0.28, 0.025, 0.27), leather)
	_hips(b, HAIR)
	_torso(b, CREAM.darkened(0.06))
	for s in [-1, 1]: # Vest.
		b.put(0.6, 0.7, Vector3(s * 0.18, 0.66, 0.0), Vector3(0.135, 0.23, 0.24), Color("4a659c"))
	_belt(b, leather, GOLD)
	b.put(0.8, 1, Vector3(0, 0.86, 0.03), Vector3(0.24, 0.07, 0.22), Color("c8323a"))
	b.put(0.7, 0.7, Vector3(0, 0.77, 0.22), Vector3(0.1, 0.1, 0.035), Color("c8323a"), Vector3(0.2, 0, PI), 0.8)
	for i in 2:
		_arm(a[i], CREAM.darkened(0.06), PEACH)
		_leg(l[i], HAIR, leather)
		l[i].can(Vector3(0, -0.25, 0), Vector3(0.13, 0.1, 0.13), leather)


static func _lobster(h: Kit, b: Kit, a: Array, l: Array) -> void:
	var red := Color("dc3d3a")
	_face(h, PEACH, HAIR)
	h.put(0.9, 0.9, Vector3(0, 0.05, -0.08), Vector3(0.42, 0.4, 0.34), red)
	for i in 30: # Hood opening.
		var w := TAU * i / 30.0
		h.ball(Vector3(sin(w) * 0.33, cos(w) * 0.29 + 0.01, 0.17), Vector3(0.1, 0.1, 0.09), red)
	for s in [-1, 1]:
		h.can(Vector3(s * 0.17, 0.46, 0.06), Vector3(0.045, 0.08, 0.045), red)
		h.ball(Vector3(s * 0.17, 0.57, 0.08), Vector3(0.095, 0.095, 0.09), Color.WHITE)
		h.ball(Vector3(s * 0.15, 0.575, 0.16), Vector3(0.04, 0.045, 0.025), INK)
		for i in 16: # Feelers.
			var t := i / 15.0
			h.ball(Vector3(s * (0.24 + t * 0.3), 0.45 + sin(t * 2.3) * 0.38, 0.0), Vector3(0.034, 0.05, 0.034), red)
	_hips(b, red, 1.05)
	_torso(b, red, 1.08)
	for i in 4:
		b.put(0.5, 0.8, Vector3(0, 0.45 + i * 0.1, 0.12), Vector3(0.19, 0.052, 0.155), Color("f3cf9f"))
	for i in 3:
		b.ball(Vector3(0, 0.36 - i * 0.06, -0.25 - i * 0.1), Vector3(0.17 - i * 0.02, 0.08, 0.1), red)
	for i in 2:
		var s := -1 if i == 0 else 1
		a[i].put(0.7, 1, Vector3(0, -0.13, 0), Vector3(0.1, 0.17, 0.1), red)
		a[i].ball(Vector3(0, -0.4, 0), Vector3(0.15, 0.2, 0.16), red)
		a[i].ball(Vector3(-s * 0.05, -0.6, 0.06), Vector3(0.075, 0.14, 0.085), red, Vector3(0.2, 0, s * 0.25))
		a[i].ball(Vector3(s * 0.09, -0.57, -0.04), Vector3(0.055, 0.11, 0.065), red, Vector3(-0.2, 0, -s * 0.3))
		_leg(l[i], red, red)


static func _scuba(h: Kit, b: Kit, a: Array, l: Array) -> void:
	var suit := Color("34363f")
	var teal := Color("37a69b")
	_face(h, PEACH, HAIR)
	_mop(h, HAIR)
	for p in [[-0.3, 0.22, -0.1], [0.3, 0.22, -0.1], [-0.2, 0.3, -0.2], [0.2, 0.32, -0.2], [0, 0.36, -0.12], [-0.32, 0.02, -0.18], [0.32, 0.02, -0.18]]:
		h.ball(Vector3(p[0], p[1], p[2]), Vector3(0.1, 0.1, 0.1), HAIR)
	h.can(Vector3(0, 0.2, -0.02), Vector3(0.385, 0.03, 0.345), suit)
	h.put(0.5, 0.6, Vector3(0, 0.27, 0.27), Vector3(0.25, 0.13, 0.08), teal, Vector3(-0.4, 0, 0))
	h.put(0.5, 0.6, Vector3(0, 0.285, 0.315), Vector3(0.2, 0.09, 0.055), Color("dfe9ec"), Vector3(-0.4, 0, 0))
	_hips(b, suit)
	_torso(b, suit)
	_belt(b, suit.lightened(0.2), teal)
	for s in [-1, 1]:
		b.block(Vector3(s * 0.14, 0.7, 0.19), Vector3(0.03, 0.17, 0.03), suit.lightened(0.2))
	b.ball(Vector3(0.13, 0.66, 0.235), Vector3(0.06, 0.06, 0.035), GOLD)
	b.put(0.5, 1, Vector3(0, 0.64, -0.32), Vector3(0.135, 0.27, 0.135), GOLD)
	b.can(Vector3(0, 0.95, -0.32), Vector3(0.05, 0.05, 0.05), suit)
	b.can(Vector3(0, 0.62, -0.32), Vector3(0.143, 0.025, 0.143), suit)
	for i in 2:
		_arm(a[i], suit, PEACH)
		_leg(l[i], PEACH, teal, suit)
		l[i].put(0.5, 0.7, Vector3(0, -0.385, 0.24), Vector3(0.16, 0.025, 0.2), teal, Vector3(0.05, 0, 0))


static func _chef(h: Kit, b: Kit, a: Array, l: Array) -> void:
	_face(h, PEACH, HAIR, -0.1)
	h.can(Vector3(0, 0.29, 0), Vector3(0.24, 0.1, 0.23), Color.WHITE)
	for i in 6:
		var w := TAU * i / 6.0
		h.ball(Vector3(sin(w) * 0.16, 0.45, cos(w) * 0.16), Vector3(0.15, 0.13, 0.15), Color.WHITE)
	_hips(b, CREAM)
	_torso(b, Color.WHITE)
	b.put(0.5, 0.7, Vector3(0, 0.6, 0.12), Vector3(0.18, 0.22, 0.12), Color("c8323a"))
	for i in 2:
		_arm(a[i], Color.WHITE, PEACH, true)
		_leg(l[i], PANTS[5], INK)


static func _shopper(h: Kit, b: Kit, a: Array, l: Array, out: Dictionary, tint: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(tint * 1000003) + 17 # Same look on every player's screen.
	var skin: Color = SKINS[r.randi() % SKINS.size()]
	var hair: Color = HAIRS[r.randi() % HAIRS.size()]
	var top: Color = TOPS[r.randi() % TOPS.size()]
	var pants: Color = PANTS[r.randi() % PANTS.size()]
	var shoe: Color = SHOES[r.randi() % SHOES.size()]
	_face(h, skin, hair if hair.v < 0.6 else hair.darkened(0.25))
	match r.randi() % 9:
		0: # Bald on top, busy on the sides.
			_curls(h, hair)
		1: # Bob.
			_mop(h, hair)
			h.put(0.7, 0.85, Vector3(0, -0.08, -0.12), Vector3(0.41, 0.28, 0.25), hair)
			h.put(0.6, 0.8, Vector3(0, 0.21, 0.2), Vector3(0.29, 0.07, 0.13), hair)
		2: # Bun.
			_mop(h, hair)
			h.ball(Vector3(0, 0.45, -0.08), Vector3(0.15, 0.14, 0.15), hair)
		3: # Space buns.
			_mop(h, hair)
			for s in [-1, 1]: h.ball(Vector3(s * 0.26, 0.36, -0.05), Vector3(0.14, 0.14, 0.14), hair)
		4: # Cap.
			_mop(h, hair)
			h.put(0.8, 1, Vector3(0, 0.22, -0.02), Vector3(0.36, 0.2, 0.34), top.lightened(0.15))
			h.put(0.6, 1, Vector3(0, 0.17, 0.33), Vector3(0.25, 0.03, 0.18), pants.lightened(0.1))
		5: # Beanie.
			_mop(h, hair)
			h.put(0.8, 1, Vector3(0, 0.25, -0.02), Vector3(0.37, 0.22, 0.35), GOLD)
			h.can(Vector3(0, 0.16, -0.01), Vector3(0.385, 0.05, 0.36), GOLD.darkened(0.12))
			h.ball(Vector3(0, 0.49, -0.02), Vector3(0.08, 0.08, 0.08), CREAM)
		6: # Sun hat.
			_mop(h, hair)
			h.put(0.6, 1, Vector3(0, 0.2, 0), Vector3(0.56, 0.035, 0.52), Color("ecc986"))
			h.put(0.7, 1, Vector3(0, 0.31, 0), Vector3(0.3, 0.14, 0.28), Color("ecc986"))
			h.can(Vector3(0, 0.24, 0), Vector3(0.31, 0.03, 0.29), top)
		7: # Hard hat, off duty.
			h.put(0.8, 1, Vector3(0, 0.22, -0.02), Vector3(0.37, 0.2, 0.36), GOLD)
			h.put(0.6, 1, Vector3(0, 0.15, 0.04), Vector3(0.42, 0.03, 0.42), GOLD)
			h.block(Vector3(0, 0.4, -0.02), Vector3(0.05, 0.04, 0.28), GOLD.lightened(0.15))
		8: # Grandma perm.
			h.put(0.85, 0.9, Vector3(0, 0.1, -0.05), Vector3(0.375, 0.27, 0.32), Color("e8e4e6"))
			for p in [[0, 0.28, 0], [-0.2, 0.22, 0.05], [0.2, 0.22, 0.05], [-0.31, 0.05, -0.05], [0.31, 0.05, -0.05], [0, 0.2, -0.22],
					[-0.2, 0.05, -0.24], [0.2, 0.05, -0.24], [0, -0.1, -0.24], [0, 0.28, 0.17], [-0.17, 0.25, 0.17], [0.17, 0.25, 0.17]]:
				h.ball(Vector3(p[0], p[1], p[2]), Vector3(0.15, 0.14, 0.14), Color("e8e4e6"))
	match r.randi() % 5:
		0: # Glasses.
			for s in [-1, 1]:
				for i in 10:
					var w := TAU * i / 10.0
					h.ball(Vector3(s * 0.125 + sin(w) * 0.085, 0.02 + cos(w) * 0.085, 0.325), Vector3(0.018, 0.018, 0.014), INK)
			h.block(Vector3(0, 0.03, 0.33), Vector3(0.035, 0.01, 0.01), INK)
		1: # Headphones.
			for s in [-1, 1]: h.ball(Vector3(s * 0.39, -0.02, 0), Vector3(0.07, 0.11, 0.11), GOLD)
	_hips(b, pants)
	_torso(b, top)
	match r.randi() % 4:
		0: b.put(0.5, 0.7, Vector3(0, 0.63, 0.125), Vector3(0.07, 0.25, 0.11), CREAM) # Open cardigan.
		1: # Backpack.
			b.put(0.5, 0.6, Vector3(0, 0.66, -0.27), Vector3(0.2, 0.21, 0.12), shoe.lightened(0.2))
			b.put(0.5, 0.6, Vector3(0, 0.58, -0.38), Vector3(0.12, 0.09, 0.04), GOLD)
		2: # Stripes.
			for i in 3: b.can(Vector3(0, 0.52 + i * 0.11, 0), Vector3(0.297, 0.022, 0.228), CREAM)
	if r.randf() < 0.4: # Shopping, allegedly.
		out.holds = true
		match r.randi() % 3:
			0:
				b.ball(Vector3(0, 0.67, 0.37), Vector3(0.16, 0.16, 0.16), Color("b5c96a"))
				b.can(Vector3(0, 0.84, 0.37), Vector3(0.015, 0.03, 0.015), Color("6f8f3c"))
			1:
				b.block(Vector3(0, 0.67, 0.34), Vector3(0.13, 0.17, 0.06), Color("c9402f"))
				b.block(Vector3(0, 0.65, 0.4), Vector3(0.07, 0.06, 0.01), GOLD)
			2:
				b.put(0.3, 0.4, Vector3(0, 0.6, 0.4), Vector3(0.2, 0.1, 0.13), Color("d94f45"), Vector3(PI, 0, 0), 0.2)
				b.block(Vector3(0.05, 0.72, 0.4), Vector3(0.06, 0.08, 0.05), GOLD)
				b.ball(Vector3(-0.08, 0.71, 0.4), Vector3(0.07, 0.07, 0.07), Color("8fce5a"))
	var shorts := r.randf() < 0.3
	for i in 2:
		_arm(a[i], top, skin, r.randf() < 0.0)
		if shorts: _leg(l[i], skin, shoe, pants)
		else: _leg(l[i], pants, shoe)
