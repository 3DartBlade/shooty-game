extends Node3D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$AudioStreamPlayer3D.pitch_scale += randf_range(-0.2, 0.2)
	$AudioStreamPlayer3D.finished.connect(die)
	$AudioStreamPlayer3D.play()


func die():
	queue_free()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
