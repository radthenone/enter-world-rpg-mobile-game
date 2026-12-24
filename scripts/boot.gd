extends Node
## Start gry: bez zapisanego wyglądu najpierw kreator, potem miasteczko albo ostatnio zapisane miejsce.


func _ready() -> void:
	var next := SavePoint.resume() if CharacterAppearance.has_saved() \
			else "res://scenes/creator/character_creator.tscn"
	get_tree().change_scene_to_file.call_deferred(next)
