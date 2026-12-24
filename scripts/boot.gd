extends Node
## Start gry: bez zapisanego wyglądu najpierw kreator, potem miasteczko albo ostatnio zapisane miejsce.


func _ready() -> void:
	var next := Travel.CREATOR
	if Travel.is_3d():
		if CharacterAppearance.has_face():
			next = Travel.TOWN
	elif CharacterAppearance.has_saved():
		next = SavePoint.resume()
	get_tree().change_scene_to_file.call_deferred(next)
