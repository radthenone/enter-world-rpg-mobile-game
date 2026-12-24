extends Button
## Przycisk w miasteczku otwierający kreator wyglądu.


func _ready() -> void:
	pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/creator/character_creator.tscn"))
