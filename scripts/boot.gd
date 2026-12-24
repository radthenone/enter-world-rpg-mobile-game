extends Node
## Start gry: bez zapisanego wyglądu najpierw kreator, potem miasteczko albo ostatnio zapisane miejsce.
## Wersja 3D ma na razie jeden model bohatera, więc od razu zaczyna w miasteczku jako Wojownik.


func _ready() -> void:
	if Travel.is_3d():
		if not CharacterAppearance.has_saved():
			var look := CharacterAppearance.new()
			look.values["outfit"] = CharacterAppearance.OUTFITS.find("knight")
			look.save()
		get_tree().change_scene_to_file.call_deferred(Travel.TOWN)
		return
	var next := SavePoint.resume() if CharacterAppearance.has_saved() \
			else "res://scenes/creator/character_creator.tscn"
	get_tree().change_scene_to_file.call_deferred(next)
