extends Node2D

signal ring_passed

# Visual Properties
@export var radius: float = 200:
	set(value):
		radius = value
		queue_redraw()
		if is_active:
			update_collision_polygon()

@export var thickness: float = 20:
	set(value):
		thickness = value
		queue_redraw()

@export var color: Color = Color(0.93, 0.0, 0.93, 1.0):
	set(value):
		color = value
		queue_redraw()

@export var gap_angle_deg: float = 40:
	set(value):
		gap_angle_deg = value
		queue_redraw()

@export var base_rotation_offset: float = 0.0:
	set(value):
		base_rotation_offset = value
		queue_redraw()

# State
var is_active: bool = false
var ring_index: int = 0

# Nodes
@onready var collision_poly = $CollisionPolygon2D
@onready var gap_area = $Area2D
# Note: Polygon2D node is no longer used for visuals, we use _draw

func _ready():
	# Initial state: inactive, no collision
	collision_poly.disabled = true
	# Hide or remove the old Polygon2D if it exists in the scene
	if has_node("Polygon2D"):
		$Polygon2D.visible = false
	
	setup_gap_detector()
	
	# Initial draw
	queue_redraw()

func _draw():
	# Draw the ring using draw_arc for constant thickness
	var gap_rad = deg_to_rad(gap_angle_deg)
	var start_angle = (gap_rad / 2.0) + deg_to_rad(base_rotation_offset)
	var end_angle = (TAU - (gap_rad / 2.0)) + deg_to_rad(base_rotation_offset)
	
	draw_arc(Vector2.ZERO, radius, start_angle, end_angle, 128, color, thickness, true)

func update_collision_polygon():
	# Only update physics if we are active or about to be
	var points = generate_ring_points(radius, thickness, gap_angle_deg, 128)
	collision_poly.polygon = points
	
	update_gap_detector_pos()

func generate_ring_points(r, t, gap_deg, segments:=256):
	var points = PackedVector2Array()
	var gap_rad = deg_to_rad(gap_deg)
	var rot_offset = deg_to_rad(base_rotation_offset)
	var start = (gap_rad / 2.0) + rot_offset
	var end = (TAU - (gap_rad / 2.0)) + rot_offset
	
	# INNER-ONLY COLLISION:
	# We create a very thin shell at the inner radius (r - t/2).
	# This avoids the ball hitting the "thickness" edges of the gap.
	var inner_r = r - (t * 0.5)
	var collision_thickness = 1.0 # Minimal thickness for the physics engine
	
	# Inner arc
	for i in range(segments + 1):
		var a = start + (end - start) * i / segments
		points.append(Vector2(cos(a), sin(a)) * inner_r)
		
	# Outer arc of the thin shell (reverse)
	for i in range(segments + 1):
		var a = end - (end - start) * i / segments
		points.append(Vector2(cos(a), sin(a)) * (inner_r - collision_thickness))
		
	return points

func setup_gap_detector():
	# Gap is at angle 0 (Right) + base_rotation_offset. 
	gap_area.monitoring = true
	if not gap_area.is_connected("body_entered", _on_gap_entered):
		gap_area.body_entered.connect(_on_gap_entered)

func update_gap_detector_pos():
	# Gap detector needs to move with the visual gap
	var gap_angle = deg_to_rad(base_rotation_offset)
	gap_area.position = Vector2(cos(gap_angle) * radius, sin(gap_angle) * radius)

func set_active(active: bool):
	is_active = active
	collision_poly.disabled = not active
	if active:
		update_collision_polygon()
		update_gap_detector_pos()
		gap_area.monitoring = true
	else:
		gap_area.monitoring = false

func _on_gap_entered(body):
	if body.is_in_group("Ball"):
		emit_signal("ring_passed")
