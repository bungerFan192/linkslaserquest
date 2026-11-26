extends Node3D

const LEVEL_START := -50.0
const LEVEL_END := 145.0
const WORLD_Z_LIMIT := 38.0
const CELL_SIZE := 7.0
const PATH_WIDTH := 5.6

var lives := 9
var rng := RandomNumberGenerator.new()
var player: CharacterBody3D
var laser: Node3D
var goal_area: Area3D
var lives_label: Label
var game_over_screen: Control
var win_screen: Control
var game_over := false
var goal_position := Vector3.ZERO

func _ready() -> void:
	rng.randomize()
	player = $Link
	laser = $LaserTarget
	goal_area = $ChuruGoal
	game_over_screen = $EndScreens/GameOverPanel
	win_screen = $EndScreens/WinPanel
	$EndScreens/GameOverPanel/Center/Card/Content/RestartButton.pressed.connect(get_tree().reload_current_scene)
	$EndScreens/WinPanel/Center/Card/Content/NextTrackButton.pressed.connect(get_tree().reload_current_scene)
	goal_area.body_entered.connect(_on_churu_body_entered)
	player.set("world_limit", LEVEL_END + 5.0)
	player.set("z_limit", WORLD_Z_LIMIT)
	laser.call("set_world_bounds", LEVEL_START - 2.0, LEVEL_END + 5.0, -WORLD_Z_LIMIT, WORLD_Z_LIMIT)
	_generate_level()
	_build_hud()

func _generate_level() -> void:
	var old_floor := get_node_or_null("StaticBody3D")
	if old_floor:
		remove_child(old_floor)
		old_floor.free()

	var ice_texture := load("res://assets/Ice.webp") as Texture2D
	var ice_material := StandardMaterial3D.new()
	ice_material.albedo_texture = ice_texture
	ice_material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	ice_material.uv1_scale = Vector3(5.0, 5.0, 1.0)
	ice_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var obstacle_color = Color(0.792, 0.792, 0.792, 1.0)
	var obstacle_material := StandardMaterial3D.new()
	obstacle_material.albedo_texture = ice_texture
	obstacle_material.albedo_color = obstacle_color
	obstacle_material.roughness = 0.85
	obstacle_material.uv1_scale = Vector3(3.0, 1.5, 3.0)
	obstacle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var bridge_material := StandardMaterial3D.new()
	bridge_material.albedo_texture = ice_texture
	bridge_material.albedo_color = obstacle_color
	bridge_material.uv1_scale = Vector3(3.0, 1.5, 3.0)
	bridge_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Wide spawn deck, followed by a randomly winding corridor made from
	# alternating straight runs and 90-degree turns.
	_add_platform(Vector3(-46.0, -0.5, 0.0), Vector3(13.0, 1.0, 8.0), ice_material)
	var cells: Array[Dictionary] = []
	var point := Vector2(-36.0, 0.0)
	var direction := Vector2.RIGHT
	cells.append({"point": point, "direction": direction})
	var run_count := rng.randi_range(4, 6)
	for run_index in range(run_count):
		var straight_steps := rng.randi_range(2, 4)
		for _step in range(straight_steps):
			point += Vector2(CELL_SIZE, 0.0)
			cells.append({"point": point, "direction": Vector2.RIGHT})
		direction = Vector2.RIGHT
		if run_index == run_count - 1:
			break
		var turn_z := 1.0 if rng.randf() < 0.5 else -1.0
		if absf(point.y) > 7.0:
			turn_z = -signf(point.y)
		var side_steps := rng.randi_range(1, 4)
		direction = Vector2(0.0, turn_z)
		for _step in range(side_steps):
			point += direction * CELL_SIZE
			cells.append({"point": point, "direction": direction})

	for index in range(cells.size()):
		var cell: Dictionary = cells[index]
		var cell_point: Vector2 = cell["point"]
		var cell_direction: Vector2 = cell["direction"]
		var is_turn := false
		if index > 0:
			is_turn = is_turn or cells[index - 1]["direction"] != cell_direction
		if index < cells.size() - 1:
			is_turn = is_turn or cells[index + 1]["direction"] != cell_direction
		var center := Vector3(cell_point.x, -0.5, cell_point.y)
		var platform_size := Vector3(CELL_SIZE + 0.8, 1.0, PATH_WIDTH) if cell_direction.x != 0.0 else Vector3(PATH_WIDTH, 1.0, CELL_SIZE + 0.8)
		if is_turn:
			platform_size = Vector3(CELL_SIZE + 0.8, 1.0, CELL_SIZE + 0.8)
		var has_pit := not is_turn and index > 1 and index < cells.size() - 2 and rng.randf() < rng.randf_range(0.12, 0.34)
		if has_pit:
			_add_pit_platform(center, platform_size, cell_direction, rng.randf_range(1.6, 2.8), ice_material, bridge_material)
		else:
			_add_platform(center, platform_size, ice_material)
		if not is_turn:
			_add_corridor_walls(center, cell_direction, platform_size, obstacle_material)
			if not has_pit and index > 1 and rng.randf() < rng.randf_range(0.2, 0.42):
				_add_obstacle(center, cell_direction, obstacle_material)

	var last_cell: Dictionary = cells.back()
	var last_point: Vector2 = last_cell["point"]
	var last_direction: Vector2 = last_cell["direction"]
	goal_position = Vector3(last_point.x + last_direction.x * 4.5, 0.0, last_point.y + last_direction.y * 4.5)
	var goal_size := Vector3(12.0, 1.0, 10.0) if last_direction.x != 0.0 else Vector3(10.0, 1.0, 12.0)
	_add_platform(Vector3(goal_position.x, -0.5, goal_position.z), goal_size, ice_material)
	goal_area.global_position = goal_position

func _add_platform(center: Vector3, size: Vector3, material: StandardMaterial3D) -> void:
	var platform := StaticBody3D.new()
	platform.name = "IcePlatform"
	platform.position = center
	platform.collision_layer = 2
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	platform.add_child(shape_node)
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	mesh_node.mesh = mesh
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	platform.add_child(mesh_node)
	add_child(platform)

func _add_pit_platform(center: Vector3, full_size: Vector3, direction: Vector2, gap_width: float, material: StandardMaterial3D, bridge_material: StandardMaterial3D) -> void:
	var run_length := full_size.x if direction.x != 0.0 else full_size.z
	var piece_length := (run_length - gap_width) * 0.5
	for side in [-1.0, 1.0]:
		var offset = direction * side * (gap_width + piece_length) * 0.5
		var piece_center := center + Vector3(offset.x, 0.0, offset.y)
		var piece_size := full_size
		if direction.x != 0.0:
			piece_size.x = piece_length
		else:
			piece_size.z = piece_length
		_add_platform(piece_center, piece_size, material)
	# The pit stays visible, but a wide, brightly marked floor bridge always
	# connects both sides so crossing never depends on a jump.
	var bridge_size := Vector3(gap_width + 0.35, 1.0, 1.8) if direction.x != 0.0 else Vector3(1.8, 1.0, gap_width + 0.35)
	_add_platform(center, bridge_size, bridge_material)

func _add_corridor_walls(center: Vector3, direction: Vector2, platform_size: Vector3, material: StandardMaterial3D) -> void:
	var wall_height := 1.55
	var wall_thickness := 0.42
	for side in [-1.0, 1.0]:
		var wall_size: Vector3
		var wall_position := center + Vector3(0.0, wall_height * 0.5, 0.0)
		if direction.x != 0.0:
			wall_size = Vector3(platform_size.x, wall_height, wall_thickness)
			wall_position.z += side * (platform_size.z * 0.5 + wall_thickness * 0.5)
		else:
			wall_size = Vector3(wall_thickness, wall_height, platform_size.z)
			wall_position.x += side * (platform_size.x * 0.5 + wall_thickness * 0.5)
		_add_solid_box("IceWall", wall_position, wall_size, material, 1)

func _add_obstacle(center: Vector3, direction: Vector2, material: StandardMaterial3D) -> void:
	var obstacle_size := Vector3(rng.randf_range(1.8, 4.0), rng.randf_range(0.55, 1.1), 0.85) if direction.x != 0.0 else Vector3(0.85, rng.randf_range(0.55, 1.1), rng.randf_range(1.8, 4.0))
	var lane_offset := rng.randf_range(-0.7, 0.7)
	var obstacle_position := center + Vector3(0.0, obstacle_size.y * 0.5, 0.0)
	if direction.x != 0.0:
		obstacle_position.z += lane_offset
	else:
		obstacle_position.x += lane_offset
	_add_solid_box("IceObstacle", obstacle_position, obstacle_size, material, 1)

func _on_churu_body_entered(body: Node3D) -> void:
	if body == player and not game_over:
		_show_win()

func _add_solid_box(node_name: String, center: Vector3, size: Vector3, material: StandardMaterial3D, layer: int) -> void:
	var obstacle := StaticBody3D.new()
	obstacle.name = node_name
	obstacle.position = center
	obstacle.collision_layer = layer
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	obstacle.add_child(shape_node)
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	mesh_node.mesh = mesh
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obstacle.add_child(mesh_node)
	add_child(obstacle)

func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 4
	add_child(canvas)
	lives_label = Label.new()
	lives_label.position = Vector2(36, 126)
	lives_label.add_theme_font_size_override("font_size", 54)
	lives_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.76))
	canvas.add_child(lives_label)
	_update_lives_label()

func _update_lives_label() -> void:
	lives_label.text = "VIDAS  " + "♥".repeat(lives) + "♡".repeat(9 - lives)

func player_fell() -> void:
	if game_over:
		return
	lives -= 1
	_update_lives_label()
	if lives <= 0:
		_show_game_over()
		return
	player.global_position = Vector3(LEVEL_START + 3.5, 1.02, 0.0)
	player.velocity = Vector3.ZERO
	laser.set("target_position", player.global_position + Vector3(5.0, -0.9, 0.0))

func _show_game_over() -> void:
	game_over = true
	player.set_physics_process(false)
	game_over_screen.visible = true

func _show_win() -> void:
	game_over = true
	player.set_physics_process(false)
	win_screen.visible = true
