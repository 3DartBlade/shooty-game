extends RigidBody3D

@onready var camera: Camera3D = $MeshInstance3D2/Camera3D
@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var muzzle_flash: GPUParticles3D = $MeshInstance3D2/Camera3D/pistol/GPUParticles3D
@onready var raycast: RayCast3D = $MeshInstance3D2/Camera3D/RayCast3D
@onready var floorcast: ShapeCast3D = $FloorCast
#@onready var afterimage: ShapeCast3D = $Afterimage
@onready var gunshot_sound: AudioStreamPlayer3D = %GunshotSound

## Number of shots before a player dies
@export var health : int = 1
## The xyz position of the random spawns, you can add as many as you want!
@export var spawns: PackedVector3Array = ([
	Vector3(-18, 0.2, 0),
	Vector3(18, 0.2, 0),
	Vector3(-2.8, 0.2, -6),
	Vector3(-17,0,17),
	Vector3(17,0,17),
	Vector3(17,0,-17),
	Vector3(-17,0,-17)
])
var fov_low: float = 75
var fov_high: float = 160
var speedShakeAmount: float = 0.00001

var sensitivity : float =  .005
var controller_sensitivity : float =  .010
var target_rotation: Vector3 = Vector3.ZERO
var axis_vector : Vector2
var	mouse_captured : bool = true
var acceleration: float = 0.2
var min_air_acceleration: float = 0.5
var max_air_acceleration: float = 3.0
var air_acceleration: float = 1.5
var deceleration: float = 0.2
var breakDeceleration: float = 2.0
var groundedStamp: float = 0.0
var jumpBufferStamp: float = 0.0
var isGrounded: bool = false
var isJumpBuffered: bool = false
var maxAirJumps: int = 1
var currentAirJumps: int = 1

const SPEED_LOW = 2.0
const SPEED_HIGH = 10.0
var SPEED: float = SPEED_LOW
const JUMP_VELOCITY = 4.5
var boolets: int = 4

#var last_pos: Vector3 = Vector3.ZERO

var spawnStamp: int = 0

func _enter_tree() -> void:
	set_multiplayer_authority(str(name).to_int())
	spawnStamp = Time.get_ticks_msec()

func _ready() -> void:
	#last_pos = global_position
	if not is_multiplayer_authority(): return
	raycast.add_exception($CollisionShape3D)
	$MeshInstance3D.visible = false
	$"../TextureRect".visible = true
	$"../TextureRect2".visible = true
	$"../Menu/boolets".visible = true
	$MeshInstance3D2/Camera3D/GPUParticles3D.visible = true
	
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	camera.current = true
	position = spawns[randi() % spawns.size()]
var timeSlowCooldown: float = 0
var isTimeSlowCooled: bool = true

var jumpCharge: float = 0
var jumpChargeReleaseStamp: float = 0

var isInAirplaneMode: bool = false
var musicValue: float = 0

var speedDecay: float = 0

func setBoolets(amount: int):
	if amount > boolets:
		addBoolets(amount - boolets)
	else:
		removeBoolet(amount - boolets)

func addBoolets(amount: int):
	for i in amount:
		boolets += 1
		var booletRect: Node = preload("res://booletRect.tscn").instantiate()
		booletRect.name = str(boolets)
		$"../Menu/boolets/VFlowContainer".add_child(booletRect)
		
func removeBoolet(amount: int):
	amount = abs(amount)
	for i in amount:
		($"../Menu/boolets/VFlowContainer".find_child(str(boolets), false, false)).queue_free()
		boolets -= 1

@rpc("any_peer", "call_local", "reliable")
func spawnFake(pos: Vector3):
	var newFake: Node3D = preload("res://evil_ammo_pickup.tscn").instantiate()
	newFake.position = pos
	newFake.position.y = 0
	get_parent().add_child(newFake)

func _process(_delta: float) -> void:
	$shieldPlayer.play("shield_rotate")
	if not is_multiplayer_authority(): return
	if Time.get_ticks_msec() - spawnStamp <= spawnProtection:
		$shieldPivot.visible = true
	else:
		$shieldPivot.visible = false
	if Input.is_action_just_pressed("spawnFake") and timeSlowCooldown >= 20:
		var newFake: Node3D = preload("res://evil_ammo_pickup.tscn").instantiate()
		rpc("spawnFake", position)
		timeSlowCooldown -= 20
		
	if Input.is_action_just_pressed("meow"):
		print($Area3D.get_overlapping_areas())
		for area in $Area3D.get_overlapping_areas():
			if !(area.get_parent_node_3d() as Node3D).has_method("MoveTo"): continue
			var am = area.get_parent_node_3d().amount
			if am > 0:
				addBoolets(area.get_parent_node_3d().amount)
				area.get_parent_node_3d().rpc("MoveTo", Vector3(randf_range(-240, 240), 0, randf_range(-240, 240)))
			else:
				recieve_damage(1)
				addBoolets(2)
				area.get_parent_node_3d().rpc("RemoveYourself")
	if Input.is_action_just_pressed("airplaneMode"):
		isInAirplaneMode = !isInAirplaneMode
		print(isInAirplaneMode)
	if Input.is_action_just_released("jump"):
		jumpChargeReleaseStamp = Time.get_ticks_msec()
	if Input.is_action_pressed("jump"):
		jumpCharge+=_delta
	elif is_on_floor():
		if jumpCharge > 0.2 and Time.get_ticks_msec() - jumpChargeReleaseStamp <= 200:
			var horVel = linear_velocity
			horVel.y = 0
			var mult = clampf(jumpCharge, 0, 1)
			const coeff = 0.75
			const coeff2 = 0.75
			linear_velocity.y = maxf(linear_velocity.y + (horVel.length() * mult * coeff), horVel.length() * mult * coeff)
			linear_velocity -= horVel * mult * coeff2
		jumpCharge = 0
	$Label.visible = true
	$pivot.visible = false
	camera.current = true
	var stepAmount = 0.1
	if clampf(linear_velocity.length() / 100.0, 0, 1) < musicValue:
		stepAmount = 0.05
	musicValue = move_toward(musicValue, clampf(linear_velocity.length() / 100.0, 0, 1), stepAmount * _delta)
	($"../Base" as AudioStreamPlayer).volume_linear = lerpf(0, 0.65, 1.0 - musicValue)
	($"../Drums" as AudioStreamPlayer).volume_linear = lerpf(0, 0.65, musicValue)
	sensitivity = Global.sensitivity
	controller_sensitivity = Global.controller_sensitivity
	
	target_rotation.y += -axis_vector.x * controller_sensitivity
	camera.rotate_x(-axis_vector.y * controller_sensitivity)
	camera.rotation.x = deg_to_rad(clampf(camera.rotation_degrees.x, -89.9, 89.9))
	var target_fov = lerpf(fov_low, fov_high, clamp(pow(linear_velocity.length()/150.0, 0.35), 0, 1))
	if Input.is_action_pressed("zoom"):
		sensitivity = Global.sensitivity * 0.5
		if isTimeSlowCooled:
			rpc("timescale_set", 0.25)
			target_fov = 40
			timeSlowCooldown -= _delta * 10 * 4
			if timeSlowCooldown <= 0:
				isTimeSlowCooled = false
				rpc("timescale_set", 1.0)
	else:
		sensitivity = Global.sensitivity
		if timeSlowCooldown > 10:
			isTimeSlowCooled = true
	if linear_velocity.length() > SPEED:
		timeSlowCooldown = max(min(timeSlowCooldown + (((linear_velocity.length() - SPEED) * (1.0 + (global_position.y / 75.0))) * _delta * 0.05), 100.0), 0)
	else:
		if Time.get_ticks_msec() - spawnStamp > spawnProtection: 
			timeSlowCooldown = max(min(timeSlowCooldown + ((linear_velocity.length() - SPEED) * _delta * 2.0), 100.0), 0)
	$"../TextureRect/ColorRect".scale.x = timeSlowCooldown/100.0
	if Input.is_action_just_released("zoom"):
		rpc("timescale_set", 1.0)
	
	if target_fov > camera.fov:
		camera.fov = lerpf(camera.fov, target_fov, 0.25)
	else:
		camera.fov = lerpf(camera.fov, target_fov, 0.01)
	camera.h_offset = randf_range(-speedShakeAmount, speedShakeAmount) * linear_velocity.length_squared()
	camera.v_offset = randf_range(-speedShakeAmount, speedShakeAmount) * linear_velocity.length_squared()
	
	var part :GPUParticles3D= $MeshInstance3D2/Camera3D/GPUParticles3D
	#(part.process_material as ParticleProcessMaterial).direction = -linear_velocity.normalized()
	part.look_at(global_position + linear_velocity)
	part.rotation_degrees.y -= 90
	(part.process_material as ParticleProcessMaterial).initial_velocity_min = linear_velocity.length()
	(part.process_material as ParticleProcessMaterial).initial_velocity_max = linear_velocity.length()
	(part.draw_pass_1 as RibbonTrailMesh).size = linear_velocity.length() * 0.01
	part.amount_ratio = linear_velocity.length() / 200.0

	if linear_velocity.length_squared() > 0.01 and linear_velocity.normalized().dot(Vector3.UP) < 0.99:
		#print(linear_velocity.length_squared(), ", ", linear_velocity.normalized().dot(Vector3.UP))
		$pivot.look_at(global_position + linear_velocity)
	$pivot.scale = lerp($pivot.scale, Vector3.ONE * linear_velocity.length() * 0.2, 0.5)


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority(): return
	axis_vector = Input.get_vector("look_left", "look_right", "look_up", "look_down")
	
	if event is InputEventMouseMotion:
		target_rotation.y -= fmod((event.relative.x * sensitivity), TAU)
		camera.rotate_x(-event.relative.y * sensitivity)
	camera.rotation.x = clamp(camera.rotation.x, -PI/2, PI/2)
		
	if Input.is_action_just_pressed("shoot") and boolets > 0 :
		removeBoolet(1)
		play_shoot_effects.rpc()
		gunshot_sound.play()
		if raycast.is_colliding() && str(raycast.get_collider()).contains("RigidBody3D") :
			var hit_player: Object = raycast.get_collider()
			timeSlowCooldown += 20
			if hit_player.name != str(multiplayer.get_unique_id()):
				hit_player.recieve_damage.rpc_id(hit_player.get_multiplayer_authority())
			
	
	if Input.is_action_just_pressed("capture"):
		if mouse_captured:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			mouse_captured = false
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			mouse_captured = true

func _physics_process(delta: float) -> void:
	$aabb.global_rotation = Vector3.ZERO
	#last_pos = global_position
	if multiplayer.multiplayer_peer != null:
		if not is_multiplayer_authority(): return
	
	if is_on_floor():
		$Label2.visible = true
		currentAirJumps = maxAirJumps
		if !isGrounded:
			groundedStamp = Time.get_ticks_msec()
			if isJumpBuffered and Time.get_ticks_msec() - jumpBufferStamp <= 100:
				linear_velocity.y = maxf(JUMP_VELOCITY, linear_velocity.y + JUMP_VELOCITY)
				isJumpBuffered = false
		isGrounded = true
	else:
		isGrounded = false
		$Label2.visible = false
	
	var lift = abs(linear_velocity.dot(-camera.global_basis.z)) * 0.05
	linear_velocity += camera.global_basis.y * lift * delta
	linear_velocity += -linear_velocity.normalized() * ((linear_velocity.length_squared()) * 0.001) * delta
	air_acceleration = lerpf(min_air_acceleration, max_air_acceleration, clampf(global_position.y / 150.0, 0, 1))
	
	if global_position.y < -10:
		recieve_damage(health)
	
	speedDecay = move_toward(speedDecay, clamp(linear_velocity.length() / 50.0, 0, 1), 0.01 * delta)
	SPEED = lerpf(SPEED_LOW, SPEED_HIGH, speedDecay)
	if Time.get_ticks_msec() - spawnStamp <= spawnProtection:
		SPEED = SPEED_HIGH
	
	(($"../WorldEnvironment" as WorldEnvironment).environment as Environment).adjustment_saturation = lerp(0.5, 2.0, speedDecay * speedDecay)
	# Handle jump.
	if Input.is_action_just_pressed("jump"):
		if is_on_floor() or currentAirJumps > 0:
			linear_velocity.y = maxf(JUMP_VELOCITY, linear_velocity.y + JUMP_VELOCITY)
			if !is_on_floor():
				currentAirJumps -= 1
		else:	
			isJumpBuffered = true
			jumpBufferStamp = Time.get_ticks_msec()
	
	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.
	var input_dir := Vector2(Input.get_axis("left", "right"), Input.get_axis("up", "down"))
	var target_direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y))
	target_direction *= maxf(target_direction.length(), 1.0)
	target_direction *= maxf(input_dir.y * 2.0, 1.0)
	if Input.is_action_pressed("sprint"):
		target_direction *= 2.0
	if isGrounded:
		if target_direction:
			if Input.is_action_pressed("break"):
				linear_velocity.x = move_toward(linear_velocity.x, (target_direction.normalized() * linear_velocity.length()).x, breakDeceleration)
				linear_velocity.z = move_toward(linear_velocity.z, (target_direction.normalized() * linear_velocity.length()).z, breakDeceleration)
			linear_velocity.x = move_toward(linear_velocity.x, (target_direction.x * SPEED), acceleration)
			linear_velocity.z = move_toward(linear_velocity.z, (target_direction.z * SPEED), acceleration)
		else:
			var target_deceleration: float = breakDeceleration if Input.is_action_pressed("break") else deceleration
			var blendValue: float = 1.0 if Input.is_action_pressed("break") else clampf((Time.get_ticks_msec() - groundedStamp) / 1000, 0, 1)
			var new_target: Vector3 = Vector3(move_toward(linear_velocity.x, 0, target_deceleration), 0, move_toward(linear_velocity.z, 0, target_deceleration))
			linear_velocity.x = lerp(linear_velocity.x, new_target.x, blendValue)
			linear_velocity.z = lerp(linear_velocity.z, new_target.z, blendValue)
	else:
		apply_force(target_direction * air_acceleration)
	if Input.is_action_just_pressed("dash") and timeSlowCooldown > 20:
		apply_central_impulse(target_direction.normalized() * 50)
		global_position += target_direction.normalized() * 50
		timeSlowCooldown -= 20
	
	if anim_player.current_animation == "shoot":
		pass
	elif input_dir != Vector2.ZERO and is_on_floor() :
		anim_player.play("move")
	else:
		anim_player.play("idle")
	
	rotation = target_rotation
	
	#var toHere: Vector3 = global_position - last_pos
	#if afterimage:
	#	afterimage.global_position = last_pos
	#	afterimage.target_position = toHere
	#	afterimage.force_shapecast_update()
	#	if afterimage.is_colliding():
	#		global_position = afterimage.global_position + (afterimage.get_closest_collision_safe_fraction() * toHere)
	#else:
	#	printerr("Afterimage is null")
	#last_pos = global_position
var kills: int = 0
var deaths: int = 0
func is_on_floor() -> bool:
	return floorcast.is_colliding()

@rpc("any_peer", "call_local")
func timescale_set(value):
	Engine.time_scale = value

@rpc("call_local")
func play_shoot_effects() -> void:
	anim_player.stop()
	anim_player.play("shoot")
	muzzle_flash.restart()
	muzzle_flash.emitting = true

var spawnProtection: int = 5000

@rpc("any_peer", "call_remote", "reliable")
func recieve_damage(damage:= 1) -> void:
	health -= damage
	if health <= 0 and Time.get_ticks_msec() - spawnStamp > spawnProtection:
		print(multiplayer.get_unique_id(), ": ", rpc(&"confirm_kill"))
		setBoolets(4)
		deaths += 1
		$Label.text = "[img=100]res://KDE.png[/img] " + str(kills) + "/" + str(deaths)
		health = 1
		position = spawns[randi() % spawns.size()]
		spawnStamp = Time.get_ticks_msec()
		
@rpc("any_peer", "call_remote", "reliable")
func confirm_kill() -> void:
	print(multiplayer.get_unique_id(), ": kill confirmed")
	print("kb: ", kills)
	var myPlayer: Node3D = get_parent().find_child(str(multiplayer.get_unique_id()), false, false)
	print(myPlayer.get_path())
	myPlayer.kills += 1
	print("ka: ", myPlayer.kills)
	myPlayer.find_child("Label").text = "[img=100]res://KDE.png[/img] " + str(myPlayer.kills) + "/" + str(myPlayer.deaths)
	$"Bing(1)".play()

func _on_animation_player_animation_finished(anim_name: StringName) -> void:
	if anim_name == "shoot":
		anim_player.play("idle")
