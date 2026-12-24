class_name SavePoint
extends RefCounted
## Miejsce, od którego gra zaczyna się po ponownym uruchomieniu: karczma, pokój albo obozowisko.
## Postępy (złoto, poziomy, plecaki, misja) zapisują się same przy każdej zmianie, tu razem z miejscem.

const SAVE_PATH := "user://checkpoint.cfg"
const SECTION := "checkpoint"


## Zapisuje grę. back to miejsce w świecie, w którym postać stanie po wyjściu lub wczytaniu.
static func save(room: String, back: Vector2) -> bool:
	Adventure.current().save()
	Survival.current().save()
	Roster.current().save()
	Hero.current().save()
	var file := ConfigFile.new()
	file.set_value(SECTION, "room", room)
	file.set_value(SECTION, "place", Travel.place)
	file.set_value(SECTION, "town", Travel.town)
	file.set_value(SECTION, "position", back)
	return file.save(SAVE_PATH) == OK


## Ustawia miejsce z zapisu i zwraca scenę startową.
static func resume() -> String:
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) != OK:
		return Travel.TOWN
	var back: Variant = file.get_value(SECTION, "position", Vector2.INF)
	if back is Vector2 and (back as Vector2).is_finite():
		Travel.return_position = back
	Travel.place = str(file.get_value(SECTION, "place", Travel.place))
	Travel.town = str(file.get_value(SECTION, "town", ""))
	var room := str(file.get_value(SECTION, "room", ""))
	if room.is_empty():
		return Travel.TOWN
	Travel.room = room
	return Travel.INTERIOR
