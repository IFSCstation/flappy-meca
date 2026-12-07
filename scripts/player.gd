extends CharacterBody2D

signal died

@export var gravity_force: float = 1200.0
@export var jump_force: float = -420.0
@export var max_fall_speed: float = 900.0
@export var rotation_speed: float = 3.0

@onready var jump_sfx: AudioStreamPlayer2D = $JumpSFX

var alive: bool = true

func _ready() -> void:
	velocity = Vector2.ZERO

func flap() -> void:
	velocity.y = jump_force
	if jump_sfx:
		jump_sfx.play()

func _physics_process(delta: float) -> void:
	if not alive:
		return

	velocity.y += gravity_force * delta
	if velocity.y > max_fall_speed:
		velocity.y = max_fall_speed

	move_and_slide()

	# If we hit the ground/ceiling (static bodies), die.
	for i in range(get_slide_collision_count()):
		var col = get_slide_collision(i)
		var collider = col.get_collider()
		if collider and not collider.is_in_group("player"):
			# Ground/ceiling collisions should kill
			if collider.name == "Ground" or collider.name == "Ceiling":
				die()
				return

	# Rotate based on velocity for a flappy feel.
	if velocity.y < 0:
		rotation = lerp_angle(rotation, deg_to_rad(-25), rotation_speed * delta)
	else:
		rotation = lerp_angle(rotation, deg_to_rad(70), min(rotation_speed * delta, 1.0))

	# Die if out of bounds (safety)
	if global_position.y < -200 or global_position.y > 1000:
		die()

func die() -> void:
	if not alive:
		return
	alive = false
	emit_signal("died")
