extends Node2D

@export var ring_scene: PackedScene
@export_group("Configuration")
@export var total_rings: int = 100 # Total intended rings
@export var base_radius: float = 30.0
@export var ring_thickness: float = 25.0
@export var ring_gap: float = 15.0 # Space between rings
@export var rotation_speed_base: float = 20.0 # Degrees per second
@export var rotation_alternating: bool = false
@export var spawn_radius_limit: float = 600.0 # Only spawn rings below this radius (e.g., screen height/width)
@export var spawn_gap_deviance_deg: float = 15.0 # Random +/- range for next ring gap

@export_group("Rotation Constraints")
@export var use_rotation_range: bool = true
@export var min_rotation_deg: float = 40
@export var max_rotation_deg: float = 140 # Top half is 180-360 if 0 is right, 90 is down
# Godot 2D: 0 = Right, 90 = Down, 180 = Left, 270 = Up. 
# Top half usually means 180 -> 270 -> 0/360.

@export_group("Gameplay")
@export var shrink_speed: float = 5.0
@export var min_radius_despawn: float = 10.0
@export var size_speed_multiplier: float = 0.01 # Controls the "1" point for exponential curve (1/target_radius)
@export var shrink_exponent: float = 3.0 # The power of the exponential curve

# State
var rings: Array = [] # Array of active ring NODES
var spawned_count: int = 0 # How many rings we have physically instantiated so far
var global_shrink_offset: float = 0.0
var current_active_index: int = 0 # Index of the physically active ring node
var completed_rings_count: int = 0 # Total count of rings passed (logical index)
var ball_node: Node2D = null
var last_spawned_base_rot: float = 0.0

# Used for ping-pong rotation logic
var rotation_timers: Array = []

func _ready():
	# Initial spawn: only spawn what fits the limit
	check_lazy_spawn()
	update_active_rings()
	
	get_tree().create_timer(0.1).timeout.connect(func():
		var balls = get_tree().get_nodes_in_group("Ball")
		if balls.size() > 0:
			ball_node = balls[0]
	)

func _physics_process(delta):
	# Calculate dynamic shrink speed (Exponential)
	var current_dynamic_speed = shrink_speed
	var logical_active_idx = completed_rings_count
	
	var active_radius = base_radius + (logical_active_idx * (ring_thickness + ring_gap)) - global_shrink_offset
	
	var factor = active_radius * size_speed_multiplier
	current_dynamic_speed = shrink_speed * pow(factor, shrink_exponent)
	
	global_shrink_offset += current_dynamic_speed * delta
	
	check_lazy_spawn()
	
	if is_instance_valid(ball_node):
		check_ring_passing()
	
	# Update all spawned ring nodes
	for i in range(rings.size()):
		var ring = rings[i]
		if not is_instance_valid(ring): continue
		
		var logical_index = completed_rings_count + i
		var target_radius = base_radius + (logical_index * (ring_thickness + ring_gap)) - global_shrink_offset
		
		ring.radius = target_radius
		
		# Rotation logic
		update_ring_rotation(ring, logical_index, delta)
		
		if target_radius < min_radius_despawn:
			_on_ring_collapsed(i)

func update_ring_rotation(ring, logical_index, delta):
	var rot_dir = 1 if logical_index % 2 == 0 else -1
	if not rotation_alternating: rot_dir = 1
	
	if use_rotation_range:
		# Ping-pong between min and max
		var current_rot = wrapf(ring.rotation_degrees, 0, 360)
		var speed = rotation_speed_base
		
		# We need a way to track direction per ring if we want smooth bounce
		# For simplicity, let's use a time-based sine or triangle wave
		var time = Time.get_ticks_msec() / 1000.0
		var phase = (time * (rotation_speed_base / (max_rotation_deg - min_rotation_deg))) + (logical_index * 0.5)
		var t = abs(fmod(phase, 2.0) - 1.0) # 0 to 1 back and forth
		ring.rotation_degrees = lerp(min_rotation_deg, max_rotation_deg, t)
	else:
		ring.rotation_degrees += rotation_speed_base * rot_dir * delta

func check_lazy_spawn():
	var total_spawned_so_far = completed_rings_count + rings.size()
	
	while total_spawned_so_far < total_rings:
		var next_radius = base_radius + (total_spawned_so_far * (ring_thickness + ring_gap)) - global_shrink_offset
		
		if next_radius <= spawn_radius_limit:
			spawn_ring_at_index(total_spawned_so_far)
			total_spawned_so_far += 1
		else:
			break

func spawn_ring_at_index(logical_index: int):
	var ring = ring_scene.instantiate()
	add_child(ring)
	rings.append(ring)
	ring.thickness = ring_thickness
	ring.set_active(false)
	
	# Determine gap rotation
	var next_rot = last_spawned_base_rot + randf_range(-spawn_gap_deviance_deg, spawn_gap_deviance_deg)
	
	# Vertical Alignment Request:
	# "make it so that when rotating_alternating true, the gaps align vertically instead of horizontally"
	if rotation_alternating:
		ring.base_rotation_offset = 90.0 + next_rot
	else:
		ring.base_rotation_offset = next_rot
		
	last_spawned_base_rot = next_rot
	
	ring.radius = base_radius + (logical_index * (ring_thickness + ring_gap)) - global_shrink_offset

func update_active_rings():
	for i in range(rings.size()):
		var ring = rings[i]
		if not is_instance_valid(ring): continue
		
		if i == 0 or i == 1:
			ring.set_active(true)
			if i == 0:
				ring.color = Color(1, 0, 0) # Current = Red
			else:
				ring.color = Color(1, 0.5, 0) # Next = Orange
		else:
			ring.set_active(false)
			var t = float(i) / 10.0
			ring.color = Color(0.93, 0.0, 0.93).lerp(Color(0,0,1), clamp(t, 0, 1))

func check_ring_passing():
	if rings.is_empty(): return
	
	var ball_dist = ball_node.global_position.distance_to(global_position)
	
	# Only check the first ring in the array (the innermost spawned)
	while not rings.is_empty():
		var ring = rings[0]
		if not is_instance_valid(ring):
			rings.remove_at(0)
			continue
			
		var inner_boundary = ring.radius - (ring.thickness * 0.5)
		var ball_radius = ball_node.ball_radius if "ball_radius" in ball_node else 0.0
		var escape_threshold = inner_boundary - ball_radius
		
		if ball_dist > escape_threshold:
			pass_ring(0)
		else:
			break

func pass_ring(index: int):
	var ring = rings[index]
	print("Escaped Ring ", completed_rings_count)
	
	if is_instance_valid(ring):
		ring.queue_free()
	
	rings.remove_at(index)
	completed_rings_count += 1
	update_active_rings()

func _on_ring_passed(index):
	# Redundant signal from Area2D (we now assume it hits rings[0])
	pass_ring(0)

func _on_ring_collapsed(index):
	var ring = rings[index]
	if is_instance_valid(ring):
		ring.queue_free()
	rings.remove_at(index)
	completed_rings_count += 1
	update_active_rings()
