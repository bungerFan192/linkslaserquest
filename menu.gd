extends Control

@onready var start_button: Button = $Background/Center/VBox/StartButton

func _ready() -> void:
	start_button.pressed.connect(_start_game)

func _start_game() -> void:
	get_tree().change_scene_to_file("res://idk.tscn")
