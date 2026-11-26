extends CharacterBody3D

## Link automatically skates after the laser pointer, with low ice drag.
@export var chase_acceleration := 5.5
@export var ice_drag := 0.72
@export var max_speed := 12.0
@export var world_limit := 47.0
@export var z_limit := 30.0
@export var gravity := 24.0
@export var fall_limit := -5.0

@onready var sprite: AnimatedSprite3D = $AnimatedSprite3D

var hint_layer: CanvasLayer

func _ready() -> void:
	position.x = -46.0
	position.y = 1.02
	collision_mask = 3
	var camera: Camera3D = $Camera3D
	camera.position = Vector3(-8.0, 14.0, 12.0)
	camera.look_at(global_position, Vector3.UP)

func _physics_process(delta: float) -> void:
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta

	var laser := get_parent().get_node_or_null("LaserTarget")
	var chase_direction := Vector2.ZERO
	if laser:
		var offset := Vector2(laser.global_position.x - global_position.x, laser.global_position.z - global_position.z)
		if offset.length_squared() > 0.04:
			chase_direction = offset.normalized()

	velocity.x += chase_direction.x * chase_acceleration * delta
	velocity.z += chase_direction.y * chase_acceleration * delta
	velocity.x = move_toward(velocity.x, 0.0, ice_drag * delta)
	velocity.z = move_toward(velocity.z, 0.0, ice_drag * delta)
	velocity.x = clampf(velocity.x, -max_speed, max_speed)
	velocity.z = clampf(velocity.z, -max_speed, max_speed)
	move_and_slide()
	if global_position.y < fall_limit:
		var manager := get_parent()
		if manager.has_method("player_fell"):
			manager.player_fell()

	if global_position.x <= -world_limit or global_position.x >= world_limit:
		global_position.x = clampf(global_position.x, -world_limit, world_limit)
		velocity.x *= -0.25
	if absf(global_position.z) > z_limit:
		global_position.z = clampf(global_position.z, -z_limit, z_limit)
		velocity.z *= -0.25

	if Vector2(velocity.x, velocity.z).length() > 0.15:
		sprite.play("run")
		if absf(velocity.x) > 0.15:
			sprite.flip_h = velocity.x < 0.0
	else:
		sprite.play("idle")

func show_pointer_hint() -> void:
	hint_layer = CanvasLayer.new()
	hint_layer.layer = 5
	add_child(hint_layer)
	var label := Label.new()
	label.text = "ARRASTRA PARA MOVER EL LÁSER"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = 42
	label.offset_bottom = 126
	label.add_theme_font_size_override("font_size", 39)
	label.add_theme_color_override("font_color", Color(0.78, 0.95, 1.0, 0.9))
	hint_layer.add_child(label)
