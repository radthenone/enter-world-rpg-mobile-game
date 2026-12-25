class_name DayTime
extends RefCounted
## Pora dnia: dzień, zmierzch, noc i świt. Zegar idzie w świecie, wnętrzach i lochach, a po śnie jest ranek.

const SAVE_PATH := "user://time.cfg"
## Doba trwa tyle sekund gry.
const LENGTH := 1200.0
const MORNING := 7.0
const EVENING := 19.6
const NIGHT := Color(0.21, 0.28, 0.52)
## Godzina -> kolor światła na dworze. Między godzinami kolor płynnie przechodzi.
const SKY := [[0.0, NIGHT], [4.6, NIGHT], [5.8, Color(0.62, 0.56, 0.74)], [6.8, Color(1.0, 0.88, 0.80)], [8.0, Color.WHITE], [17.0, Color.WHITE],
	[18.4, Color(1.0, 0.80, 0.64)], [19.6, Color(0.64, 0.53, 0.66)], [21.0, NIGHT], [24.0, NIGHT]]
## Godzina -> ile jest mroku: od tego zależą lampy, okna i światło gracza.
const DARK := [[0.0, 1.0], [5.0, 1.0], [6.8, 0.0], [18.0, 0.0], [19.6, 0.8], [21.0, 1.0], [24.0, 1.0]]
## Godzina -> jaka część okien już zgasła.
const ASLEEP := [[0.0, 0.62], [1.5, 0.84], [5.0, 0.84], [6.0, 0.4], [12.0, 0.0], [21.0, 0.0], [24.0, 0.62]]
## Godzina -> jaka część mieszkańców jest na dworze. Reszta siedzi w domach.
const OUTSIDE := [[0.0, 0.0], [5.2, 0.0], [7.0, 1.0], [19.5, 1.0], [22.0, 0.0], [24.0, 0.0]]
## W tych godzinach mieszkańcy śpią także we wnętrzach.
const BED := 22.0
const RISE := 6.0
const NEWS := {6: "Świta.", 18: "Zapada zmierzch. W oknach zapalają się światła.", 21: "Zapadła noc. Mieszkańcy wracają do domów."}

static var _hour := -1.0


static func hour() -> float:
	if _hour < 0.0:
		var file := ConfigFile.new()
		file.load(SAVE_PATH)
		_hour = fposmod(float(file.get_value("time", "hour", 9.0)), 24.0)
	return _hour


static func set_hour(value: float) -> void:
	_hour = fposmod(value, 24.0)
	var file := ConfigFile.new()
	file.set_value("time", "hour", _hour)
	var error := file.save(SAVE_PATH)
	if error != OK:
		push_error("Nie udało się zapisać pory dnia (błąd %d)." % error)


static func tick(delta: float) -> void:
	var before := int(hour())
	_hour = fposmod(_hour + delta * 24.0 / LENGTH, 24.0)
	# zapis co godzinę gry, czyli co 50 sekund
	if int(_hour) != before:
		set_hour(_hour)
		if NEWS.has(int(_hour)):
			Adventure.current().news.emit(NEWS[int(_hour)])


static func sleep() -> void:
	set_hour(MORNING)


static func wait_for_evening() -> void:
	set_hour(EVENING)


static func is_day() -> bool:
	return hour() >= 5.0 and hour() < 18.0


## 0 w dzień, 1 w nocy.
static func night() -> float:
	return _read(DARK)


static func sky() -> Color:
	return _read(SKY)


static func asleep() -> float:
	return _read(ASLEEP)


static func outside() -> float:
	return _read(OUTSIDE)


static func bedtime() -> bool:
	return hour() >= BED or hour() < RISE


static func text() -> String:
	return "%d:%02d" % [int(hour()), int(fmod(hour(), 1.0) * 6.0) * 10]


static func _read(steps: Array) -> Variant:
	for i in range(1, steps.size()):
		if hour() <= steps[i][0]:
			return lerp(steps[i - 1][1], steps[i][1], inverse_lerp(steps[i - 1][0], steps[i][0], hour()))
	return steps[-1][1]
