class_name CampMenu
extends RefCounted
## Ognisko: gotowanie, jedzenie, sen i zapis. Działa w obozowisku i w strefach odpoczynku lochów.

const REST_MINUTES := 8


## Przycisk „Obóz”: rozbija obóz tam, gdzie stoi gracz, a przy rozbitym otwiera ognisko.
static func start(hud: TalkHud) -> void:
	if is_instance_valid(Camp.active) and Camp.active.position.distance_to(hud.player.position) < 260.0:
		open(hud)
		return
	var refusal := Camp.refusal(hud.player)
	var at := Camp.find_space(hud.player) if refusal == "" else Vector2.INF
	if refusal == "" and at == Vector2.INF:
		refusal = "Za ciasno na namiot i ognisko. Znajdź kawałek wolnej ziemi."
	if refusal != "":
		hud.say("Obóz", refusal)
		return
	hud.blink(func() -> void:
		Camp.pitch(hud.player, at).seat_player()
		hud.say("Obóz", "Namiot stoi, ogień płonie. Podejdź do ogniska, żeby gotować albo spać."))


static func open(hud: TalkHud) -> void:
	var food := Survival.current()
	var camp := Camp.active if is_instance_valid(Camp.active) else null
	var panel := MenuPanel.new()
	panel.title = "Obozowisko" if camp else "Ognisko"
	panel.note = "Ogień trzaska. Można coś zjeść i odpocząć."
	panel.rows = func() -> Array:
		var needs := food.stew_needs()
		var rows: Array = [["Ugotuj gulasz", "Dla całej drużyny. Potrzeba: mięso %d (masz %d), warzywa %d (masz %d)" % [needs,
				food.amount("mieso"), needs, food.amount("warzywa")], "Gotuj", food.can_cook(), func() -> void:
					if food.cook():
						panel.note = "Gulasz gotowy. Wszyscy najedzeni, przez %d min biegacie szybciej." % Survival.STEW_MINUTES]]
		if camp:
			rows.append(["Usiądź przy ogniu", "Ruch joystickiem wstaje", "Siadaj", not hud.player.seated, func() -> void:
				panel.close()
				camp.seat_player()])
		if DayTime.is_day():
			rows.append(["Posiedź do wieczora", "Czas minie do zmierzchu, a w miastach zapalą się światła", "Czekaj", true, func() -> void:
				panel.close()
				hud.blink(DayTime.wait_for_evening)])
		rows.append(["Połóż się spać", "Do rana. Pełne życie i many, drużyna wypoczęta przez %d min%s" % [REST_MINUTES,
				". Zapisuje grę" if camp else ""], "Śpij", true, func() -> void:
					panel.close()
					if camp:
						camp.sleep(hud)
					else:
						hud.blink(rest.bind(hud))])
		rows.append_array(food_rows(panel))
		if camp:
			rows.append(["Zapisz grę", "Po powrocie zaczniesz w tym miejscu", "Zapisz", true, func() -> void:
				panel.note = "Gra zapisana." if camp.save() else "Nie udało się zapisać gry."])
			rows.append(["Zwiń obóz", "Drużyna rusza dalej", "Zwiń", true, func() -> void:
				panel.close()
				camp.strike()])
		return rows
	hud.open_panel(panel)


## Zawartość worka z jedzeniem, z przyciskami „Zjedz”.
static func food_rows(panel: MenuPanel) -> Array:
	var food := Survival.current()
	var rows: Array = []
	for kind: String in Survival.FOODS:
		var about: Array = Survival.FOODS[kind]
		rows.append(["%s: %d" % [about[0], food.amount(kind)], "Syci o %d. Twoja sytość: %d z 100" % [about[2], int(food.satiety)],
				"Zjedz", food.amount(kind) > 0 and food.satiety < 99.0, func() -> void:
					if food.eat(kind):
						panel.note = "Smacznego!"])
	return rows


## Skutki snu: leczenie gracza i drużyny oraz wypoczynek.
static func rest(hud: TalkHud) -> void:
	DayTime.sleep()
	hud.player.fighter.revive()
	var crew := hud.player.get_parent().get_node_or_null(^"PartyCrew") as PartyCrew
	if crew:
		crew.restore()
	var state := Adventure.current()
	state.rested = maxf(state.rested, REST_MINUTES * 60.0)
	state.save()
	hud.say("Poranek", "Wszyscy wypoczęci. Można ruszać dalej.")
