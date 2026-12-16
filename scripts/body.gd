class_name Body
extends RefCounted
## One person in the store, as the host sees them. Clients never get this
## object, so they can't tell from network data who is a real player.

enum Kind { NPC, HIDER, COP }
enum Act { NONE, MELON, QUEUE, FREEZER, SIGNATURE, SALUTE, TANTRUM, CAUGHT, SWING, WORRY, SAMPLE }

var id := 0
var kind := Kind.NPC
var peer := 0 ## 0 means the computer is driving.
var costume := 0
var tint := 0.0

var pos := Vector2.ZERO
var yaw := 0.0
var want_yaw := 0.0
var moving := false

var act := Act.NONE
var act_seq := 0
var act_left := 0.0

var input := Vector2.ZERO
var idle_for := 0.0
var caught := false

# Computer-driven shoppers only.
var path := PackedVector2Array()
var goal := {}
var wait := 0.0
var queue_slot := -1
var bump_left := 0.0
var bump_dir := Vector2.ZERO
var react_in := -1.0
var next_signature := 10.0
var suspicion := 0.0


func start(new_act: Act, seconds: float) -> void:
	act = new_act
	act_left = seconds
	act_seq = (act_seq + 1) % 1000


func face(point: Vector2) -> void:
	var d := point - pos
	if d.length() > 0.05:
		want_yaw = atan2(d.x, d.y)


func forward() -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


func is_bot() -> bool:
	return peer == 0
