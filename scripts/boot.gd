extends Node
## Start gry: bez zapisanego wyglądu najpierw kreator, potem miasteczko.


func _ready() -> void:
	var next := "res://scenes/main.tscn" if CharacterAppearance.has_saved() \
			else "res://scenes/creator/character_creator.tscn"
	get_tree().change_scene_to_file.call_deferred(next)
