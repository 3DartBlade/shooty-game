extends RigidBody3D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
@onready var sc: ShapeCast3D = $ShapeCast3D
func _process(delta: float) -> void:
	print(sc.is_colliding())
