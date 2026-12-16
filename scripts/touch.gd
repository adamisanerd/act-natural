class_name TouchPad
extends Control
## Phone controls: left thumb walks, right thumb looks, two big buttons.

signal looked(delta: Vector2)
signal pushed(button: int)

const STICK_R := 90.0
const BIG := 82.0
const SMALL := 62.0

var move := Vector2.ZERO
var is_cop := false
var stick_finger := -1
var stick_at := Vector2.ZERO
var look_finger := -1
var lit := [0.0, 0.0]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func reset() -> void:
	move = Vector2.ZERO
	stick_finger = -1
	look_finger = -1


func _spots() -> Array:
	return [[size - Vector2(125, 130), BIG], [size - Vector2(290, 95), SMALL]]


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventScreenTouch:
		if not e.pressed:
			if e.index == stick_finger:
				stick_finger = -1
				move = Vector2.ZERO
			elif e.index == look_finger:
				look_finger = -1
			return
		if e.position.y < 70: # Leave the Leave button alone.
			return
		var spots := _spots()
		for i in (1 if is_cop else 2):
			if e.position.distance_to(spots[i][0]) < spots[i][1] + 12:
				lit[i] = 0.2
				pushed.emit(i)
				return
		if e.position.x < size.x * 0.5:
			if stick_finger < 0:
				stick_finger = e.index
				stick_at = e.position
		elif look_finger < 0:
			look_finger = e.index
	elif e is InputEventScreenDrag:
		if e.index == stick_finger:
			var d: Vector2 = (e.position - stick_at) / STICK_R
			move = Vector2(d.x, -d.y).limit_length(1.0)
		elif e.index == look_finger:
			looked.emit(e.relative)


func _process(dt: float) -> void:
	for i in 2: lit[i] -= dt
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var base := stick_at if stick_finger >= 0 else Vector2(150, size.y - 150)
	draw_circle(base, STICK_R, Color(0.17, 0.13, 0.25, 0.35))
	draw_circle(base + Vector2(move.x, -move.y) * STICK_R * 0.7, 38, Color(1, 1, 1, 0.75))
	var names := [["SWING", "NET"]] if is_cop else [["ACT", "NATURAL"], ["COSTUME", "MOVE"]]
	var spots := _spots()
	for i in names.size():
		var at: Vector2 = spots[i][0]
		var r: float = spots[i][1]
		draw_circle(at, r, Color("ffd23f") if lit[i] > 0 else Color(0.17, 0.13, 0.25, 0.75))
		draw_arc(at, r, 0, TAU, 48, Color("ffd23f"), 4, true)
		var fs := 26 if i == 0 else 19
		for j in 2:
			draw_string(font, at + Vector2(-r, fs * (j + 0.35) - fs * 0.45 + 2), names[i][j],
				HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, Color("2b2140") if lit[i] > 0 else Color.WHITE)
