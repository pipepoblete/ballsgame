extends CharacterBody2D

@export var gravity: float = 700.0
@export var entropy: float = 1.0 # Multiplier applied to speed after each bounce
@export var linear_entropy: float = 4.0 # Added to speed after each bounce
@export var base_velocity: float = 400.0
@export var max_velocity: float = 1000.0
@export var ball_radius: float = 15.0:
	set(value):
		ball_radius = value
		scale = Vector2(value, value)

func _ready():
	velocity = Vector2.DOWN * base_velocity

func _physics_process(delta):
	velocity.y += gravity * delta
	
	# Cap speed generalmente to prevent tunneling
	if velocity.length() > max_velocity:
		velocity = velocity.normalized() * max_velocity

	var collision = move_and_collide(velocity * delta)

	if collision:
		# Entropy Physics:
		# Multiply current velocity by entropy factor AND add linear entropy on every bounce.
		var bounce_dir = velocity.bounce(collision.get_normal())
		var new_speed = bounce_dir.length() * entropy + linear_entropy
		velocity = bounce_dir.normalized() * new_speed
		
		# Optional: Add random deviation
		velocity = velocity.rotated(randf_range(-0.05, 0.05))
		
	# Animation support
	if has_node("AnimationPlayer"):
		var ap = $AnimationPlayer
		if collision and ap.has_animation("squash"):
			ap.play("squash")

func boost_speed(factor: float):
	velocity *= factor

func jump(force: float):
	velocity.y = -force
