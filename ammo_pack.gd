extends Node3D

var amount: int = 3

var r: float
func _ready() -> void:
	r = randf_range(0, 1)
	$AnimationPlayer.current_animation = &"animations/rotate"

func _process(delta: float) -> void:
	$Sprite3D.position.y = 1 + (sin(Time.get_ticks_msec() * 0.005 + r) * 0.25)

@rpc("any_peer", "call_local", "reliable")
func MoveTo(pos: Vector3):
	global_position = pos
