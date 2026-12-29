extends TextureRect

var meowScene: PackedScene = preload("res://meow.tscn")

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
var path: String
func _process(delta: float) -> void:
	scale = Vector2.ONE * (1.0 + sin(Time.get_ticks_msec() * 0.005) * 0.1)
	rotation = sin((Time.get_ticks_msec() + 100) * 0.0025) * 0.1
	if Input.is_action_just_pressed("meow"):
		rpc("DoMeow", multiplayer.get_unique_id())

@rpc("any_peer", "call_local", "reliable")
func DoMeow(id):
	path = "../"+str(id)
	var meow := meowScene.instantiate()
	if get_node_or_null(path) != null:
		get_node(path).add_child(meow)
	else:
		add_child(meow)
