class_name TavernMenu
extends RefCounted
## Rozmowa z karczmarzem: jedzenie i pokój na noc.

## Potrawy: nazwa, cena, na ile minut syci.
const DISHES := [["Chleb z serem", 3, 3], ["Kufel miodu i kiełbasa", 5, 5], ["Gorący gulasz", 8, 9], ["Pieczeń z dzika", 14, 18]]


static func open(hud: TalkHud) -> void:
	var state := Adventure.current()
	var news := state.heard("karczmarz")
	var tavern := Travel.place
	var panel := MenuPanel.new()
	panel.title = tavern
	panel.note = news if news != "" else "Karczmarz: Siadaj, siadaj! Coś na ząb czy łóżko na noc?"
	panel.rows = func() -> Array:
		var rows: Array = []
		for dish: Array in DISHES:
			rows.append([dish[0], "Najedzony przez %d min: biegasz szybciej" % dish[2], "%d zł" % dish[1], state.gold >= dish[1],
					func() -> void:
						if state.eat(dish[1], dish[2]):
							panel.note = "Smacznego! %s znika w mgnieniu oka." % dish[0]])
		var nights := state.nights(tavern)
		rows.append(["Pokój na noc", "Opłacone noce: %d. Sen daje wypoczynek: Zryw odnawia się dwa razy szybciej" % nights,
				"%d zł" % Adventure.NIGHT_PRICE, state.gold >= Adventure.NIGHT_PRICE,
				func() -> void:
					if state.rent(tavern):
						panel.note = "Karczmarz: Oto klucz. Schodami na górę, drzwi po lewej."])
		if nights > 0:
			rows.append(["Idź do pokoju", "Łóżko już pościelone", "Na górę", true, func() -> void:
				panel.close()
				Travel.upstairs(hud.get_tree())])
		return rows
	hud.open_panel(panel)
