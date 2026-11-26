extends Node3D

@export var left_limit := -43.0
@export var right_limit := 43.0
@export var near_limit := -30.0
@export var far_limit := 30.0

var player: CharacterBody3D
var beam: MeshInstance3D
var target_position := Vector3(-32.0, 0.0, 0.0)
var is_dragging := false

func _ready() -> void:
	player = get_parent().get_node("Link")
	target_position = player.global_position + Vector3(5.0, -0.9, 0.0)
	player.call("show_pointer_hint")
	var orb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.32
	sphere.height = 0.64
	orb.mesh = sphere
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.12, 0.22)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.02, 0.1)
	glow.emission_energy_multiplier = 3.0
	orb.material_override = glow
	add_child(orb)

	beam = MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.035
	cylinder.bottom_radius = 0.035
	cylinder.height = 1.0
	beam.mesh = cylinder
	beam.material_override = glow
	add_child(beam)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		is_dragging = event.pressed
		if event.pressed:
			_move_pointer(event.position)
	elif event is InputEventScreenDrag:
		_move_pointer(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		is_dragging = event.pressed
		if event.pressed:
			_move_pointer(event.position)
	elif event is InputEventMouseMotion and is_dragging:
		_move_pointer(event.position)

func _move_pointer(screen_position: Vector2) -> void:
	# Cast from the camera through the finger to the ice plane. Since the camera
	# follows Link, its angle naturally aims the laser ahead/behind and across
	# the runway as the player turns or changes position.
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var ray_start := camera.project_ray_origin(screen_position)
	var ray_end := ray_start + camera.project_ray_normal(screen_position) * 200.0
	var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end, 2, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var point: Vector3 = hit.position
	target_position = Vector3(
		clampf(point.x, left_limit, right_limit),
		0.0,
		clampf(point.z, near_limit, far_limit)
	)

func _process(_delta: float) -> void:
	global_position = target_position + Vector3(0.0, 0.65, 0.0)
	var a := player.global_position + Vector3(0, 0.65, 0)
	var b := global_position
	beam.global_position = (a + b) * 0.5
	beam.look_at_from_position(beam.global_position, b, Vector3.UP)
	beam.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	beam.scale.y = maxf(a.distance_to(b), 0.05)

func set_world_bounds(min_x: float, max_x: float, min_z: float, max_z: float) -> void:
	left_limit = min_x
	right_limit = max_x
	near_limit = min_z
	far_limit = max_z
	target_position.x = clampf(target_position.x, left_limit, right_limit)
