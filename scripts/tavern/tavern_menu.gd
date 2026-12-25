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
							Survival.current().fill(30.0 + dish[2] * 4.0)
							panel.note = "Smacznego! %s znika w mgnieniu oka." % dish[0]])
		rows.append(["Towarzysze", "Zwerbuj kogoś do drużyny albo zostaw go tu na odpoczynek", "Pokaż", true, func() -> void:
			panel.close()
			recruits(hud)])
		var food := Survival.current()
		for kind: String in Survival.FOODS:
			var about: Array = Survival.FOODS[kind]
			rows.append(["Na drogę: " + String(about[0]).to_lower(), "Masz %d. Z mięsa i warzyw ugotujesz gulasz przy ognisku" % food.amount(kind),
					"%d zł" % about[1], state.gold >= int(about[1]) and food.amount(kind) < Survival.MAX_EACH, func() -> void:
						if food.buy(kind):
							panel.note = "Karczmarz: Zapakowane. Nie zgłodniejesz w trasie."])
		rows.append(["Zapisz grę", "Po ponownym uruchomieniu zaczniesz w tej karczmie", "Zapisz", true, func() -> void:
			panel.note = "Gra zapisana." if SavePoint.save("karczma", Travel.return_position) else "Nie udało się zapisać gry."])
		if DayTime.is_day():
			rows.append(["Posiedź do wieczora", "Czas minie do zmierzchu, a w oknach zapalą się światła", "Czekaj", true, func() -> void:
				panel.close()
				hud.blink(DayTime.wait_for_evening)])
		var nights := state.nights(tavern)
		rows.append(["Pokój na noc", "Opłacone noce: %d. Śpisz do rana. Sen daje wypoczynek: skille odnawiają się o jedną piątą szybciej" % nights,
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


## Stół najemników: kto szuka pracy i kto z drużyny odpoczywa.
static func recruits(hud: TalkHud) -> void:
	var team := Roster.current()
	var panel := MenuPanel.new()
	panel.title = "Towarzysze"
	panel.note = "Drużyna: %d z %d. Doświadczenie dzielicie po równo, a kto zostaje w karczmie, nie traci poziomów." % [
			team.team.size(), Roster.TEAM_SIZE]
	panel.rows = func() -> Array:
		var rows: Array = []
		for someone in team.chosen():
			rows.append([someone.name, someone.title() + ". W drużynie", "Zostaw", true, func() -> void:
				team.bench(someone.id)
				panel.note = "%s zostaje w karczmie i zaczeka na ciebie." % someone.name])
		for someone in team.resting():
			rows.append([someone.name, someone.title() + ". Odpoczywa w karczmie", "Zabierz", team.team.size() < Roster.TEAM_SIZE,
					func() -> void:
						team.call_up(someone.id)
						panel.note = "%s znów jest w drużynie." % someone.name])
		for someone in team.offers(Travel.place, Hero.current().progress.level):
			var cost := Roster.price(someone)
			rows.append([someone.name, "%s. Szuka pracy. %s" % [someone.title(), someone.path_info()[2]], "%d zł" % cost,
					Adventure.current().gold >= cost and team.known.size() < Roster.MAX_KNOWN, func() -> void:
						if team.hire(someone):
							panel.note = "%s dołącza! %s" % [someone.name, "Drużyna zbiera się po wzięciu misji z gildii."
									if team.team.has(someone.id) else "Drużyna jest pełna, więc na razie zostaje w karczmie."]])
		return rows
	hud.open_panel(panel)
