class_name Shops
extends RefCounted
## Kupcy: co kto sprzedaje, ceny i skup. Towar wynika z miejsca, czasu i poziomu bohatera, więc nie trzeba go zapisywać.

## Rodzaj sklepu: name (szyld), slots (miejsca na postaci, puste = wszystkie), look (duszek), hello (powitania), opcjonalnie food i brews.
const KINDS := {
	"bron": {"name": "Broń", "slots": ["weapon"], "look": "rzemieslnik", "hello": ["Ostre, proste, uczciwe. Tak samo jak ja.", "Machnij na próbę, tylko nie w moją stronę."]},
	"zbroja": {"name": "Zbroje", "slots": ["chest", "helm", "shield", "gloves", "boots"], "look": "wedrowiec", "hello": ["Lepiej wydać złoto niż krew.", "Wgniecenia? To pamiątki po tych, co przeżyli."]},
	"stroje": {"name": "Stroje", "slots": ["cloak", "belt", "gloves", "boots"], "look": "mieszczka", "hello": ["Ten płaszcz grzeje, a nie tylko wygląda.", "Dobre buty to połowa wyprawy."]},
	"bizuteria": {"name": "Biżuteria", "slots": ["amulet", "ring"], "look": "kupiec", "hello": ["Oglądać wolno, gryźć nie.", "Ten pierścień szeptał. Potem przestał, więc jest taniej."]},
	"ziola": {"name": "Zioła", "slots": [], "look": "staruszka", "food": ["warzywa"], "brews": true, "hello": ["Na ból, na strach, na zimę. Mów, co dolega.", "Gorzkie? To znaczy, że działa."]},
	"jadlo": {"name": "Jadło", "slots": [], "look": "gospodyni", "food": ["chleb", "mieso", "warzywa"], "hello": ["Chleb jeszcze parzy w palce!", "Na pusty brzuch nikt daleko nie zaszedł."]},
	"starocie": {"name": "Starocie", "slots": ["weapon", "chest", "helm", "cloak", "ring", "amulet", "boots"], "look": "kupiec", "food": ["chleb", "mieso"], "hello": ["Wszystko z drugiej ręki, a niektóre z trzeciej.", "Nie pytaj skąd. Pytaj za ile."]},
}
## Kolejność straganów na targu. Miasto z jednym straganem ma starocie, czyli po trochu wszystkiego.
const ORDER: Array[String] = ["bron", "ziola", "zbroja", "jadlo", "bizuteria", "stroje", "starocie"]
## Napary: nazwa, opis, cena na pierwszym poziomie.
const BREWS := [["Napar leczący", "Od razu przywraca całe życie i manę", 10], ["Wywar na zmęczenie", "Przez 15 minut skille odnawiają się o jedną piątą szybciej", 18],
		["Miodowy syrop", "Przez 10 minut biegasz szybciej", 9]]
## Co tyle sekund kupiec wykłada nowy towar.
const TURN := 1200
const GOODS := 8
## Cena zakupu i skupu względem wartości przedmiotu. Skup musi być lepszy niż rozbicie w plecaku, a gorszy niż zakup.
const BUY := 4.0
const SELL := 1.5
const FRIEND := 0.8

static var _stalls: Array[Dictionary] = []


## Wszystkie stragany: {cell, kind, town}.
static func stalls() -> Array[Dictionary]:
	if _stalls.is_empty():
		var per_town := {}
		for cell in Routes.stalls():
			var town := Routes.town_at(cell)
			if not town.is_empty():
				per_town.get_or_add(town[0], []).append(cell)
		for town: String in per_town:
			var cells: Array = per_town[town]
			cells.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y if a.y != b.y else a.x < b.x)
			for i in cells.size():
				_stalls.append({"cell": cells[i], "kind": "starocie" if cells.size() == 1 else ORDER[i % ORDER.size()], "town": town})
	return _stalls


static func stalls_with(food_or_kind: String) -> Array:
	return stalls().filter(func(stall: Dictionary) -> bool: return stall["kind"] == food_or_kind).map(func(stall: Dictionary) -> Vector2: return stall["cell"])


## Przedmioty na półce tego kupca. Bohater dostaje rzeczy dla swojej roli, na swój poziom.
static func goods(kind: String, place: String) -> Array[String]:
	var result: Array[String] = []
	var slots: Array = KINDS[kind]["slots"]
	if slots.is_empty():
		return result
	var now := int(Time.get_unix_time_from_system())
	var level := Hero.current().progress.level
	var random := RandomNumberGenerator.new()
	random.seed = hash([kind, place, (now + absi(hash(place + kind)) % TURN) / TURN, level])
	var outfit := Equipment.current().outfit()
	for i in GOODS:
		var luck := random.randf()
		var rarity := 2 if luck < 0.12 else 1 if luck < 0.5 else 0
		# jedna rzecz na wystawie jest zawsze lepsza
		if i == 0:
			rarity = 3 if luck < 0.06 and level >= 8 else 2
		var slot: String = slots[i % slots.size()]
		var fits := Items.ALL.keys().any(func(base: String) -> bool: return Items.ALL[base]["slot"] == slot and base not in Items.SIMPLE and Items.usable(base, outfit))
		if not fits:
			continue
		var item := Items.roll(maxi(1, level + random.randi_range(-1, 1 + int(i == 0))), rarity, outfit, slot, random)
		if not Adventure.current().bought.has(item) and not result.has(item):
			result.append(item)
	return result


static func price(id: String) -> int:
	return roundi(Items.price(id) * BUY * (FRIEND if Adventure.is_merchant() else 1.0))


static func offer(id: String) -> int:
	return roundi(Items.price(id) * SELL / (FRIEND if Adventure.is_merchant() else 1.0))


static func buy(id: String) -> bool:
	var state := Adventure.current()
	var gear := Equipment.current()
	if not gear.bag.has("") or not state.pay(price(id)):
		return false
	gear.add(id)
	state.bought[id] = int(Time.get_unix_time_from_system())
	state.save()
	return true


static func sell(index: int) -> void:
	var gear := Equipment.current()
	var id := gear.bag[index]
	if id != "":
		var gold := offer(id)
		gear.remove(index)
		Adventure.current().earn(gold)


static func brew_price(number: int) -> int:
	return roundi(BREWS[number][2] * (1.0 + 0.15 * (Hero.current().progress.level - 1)) * (FRIEND if Adventure.is_merchant() else 1.0))


static func drink(number: int, fighter: HeroFighter) -> bool:
	var state := Adventure.current()
	if not state.pay(brew_price(number)):
		return false
	match number:
		0:
			fighter.life = fighter.max_life
			fighter.mana = fighter.max_mana
			fighter.changed.emit()
		1:
			state.rested = maxf(state.rested, Adventure.RESTED_TIME)
		2:
			state.fed = maxf(state.fed, 600.0)
	state.save()
	return true
