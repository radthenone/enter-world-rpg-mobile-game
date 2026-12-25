class_name Progress
extends RefCounted
## Poziom i doświadczenie jednej postaci: gracza albo towarzysza.

signal leveled(level: int)
signal changed

const MAX_LEVEL := 60

## Klucz z Classes.ALL (ten sam co strój w CharacterAppearance.OUTFITS).
var class_id := "traveler"
var level := 1
## Doświadczenie zebrane na bieżącym poziomie.
var xp := 0


func _init(class_id_ := "traveler", level_ := 1, xp_ := 0) -> void:
	class_id = class_id_ if Classes.ALL.has(class_id_) else "traveler"
	level = clampi(level_, 1, MAX_LEVEL)
	xp = maxi(xp_, 0)


## Ile doświadczenia trzeba zebrać, żeby wejść z tego poziomu na następny.
static func xp_to_next(level_: int) -> int:
	# tyle pokonanych potworów ze swojego poziomu: ok. 15 na początku, 75 na 10. i 210 na 30. poziomie
	return roundi((12.0 + 6.0 * level_) * (8.0 + 6.7 * level_))


func gain(amount: int) -> void:
	if amount <= 0 or level >= MAX_LEVEL:
		return
	xp += amount
	while level < MAX_LEVEL and xp >= xp_to_next(level):
		xp -= xp_to_next(level)
		level += 1
		leveled.emit(level)
	if level >= MAX_LEVEL:
		xp = 0
	changed.emit()


func to_dict() -> Dictionary:
	return {"class": class_id, "level": level, "xp": xp}


static func from_dict(data: Dictionary) -> Progress:
	return Progress.new(str(data.get("class", "traveler")), int(data.get("level", 1)), int(data.get("xp", 0)))
