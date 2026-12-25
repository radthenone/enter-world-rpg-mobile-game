class_name Journal
extends RefCounted
## Dziennik misji: wszystkie misje od mieszkańców i zlecenia gildii, wybór śledzonej (strzałka na mapce) i porzucanie.


static func open(hud: TalkHud) -> void:
	var state := Adventure.current()
	var panel := MenuPanel.new()
	panel.title = "Dziennik misji"
	panel.rows = func() -> Array:
		panel.note = "Strzałka na mapce prowadzi do śledzonej misji. Znaczki na mapie pokazują wszystkie." if not (state.jobs + state.errands).is_empty() else ""
		var rows: Array = []
		for errand: Dictionary in state.errands:
			rows.append(_row(errand["id"], Errands.title(errand), "%s\nZlecenie od: %s\nNagroda: %s" % [Errands.goal(errand), Errands.home(errand), Errands.reward(errand)])
					+ ["Porzuć", Errands.drop.bind(errand)])
		for job: Dictionary in state.jobs:
			rows.append(_row(job["id"], "[%s] %s" % [Missions.GRADES[job["grade"]], Missions.title(job)], "%s %s\nZapłata w gildii: %d zł" % [
					"Zgłoś kartkę w okienku gildii." if not job["signed"] else "Gotowe, zapłata czeka w okienku gildii." if Missions.is_ready(job) else Missions.goal(job),
					Missions.hint(job), job["pay"]]))
		if rows.is_empty():
			rows.append(["Nie masz żadnej misji", "Szukaj ludzi z wykrzyknikiem nad głową: w zamkach, karczmach, na targu i przy bramach. Kartki ze zleceniami wiszą też w gildii.", "", false, Callable()])
		return rows
	hud.open_panel(panel)


static func _row(id: String, title: String, about: String) -> Array:
	var state := Adventure.current()
	var chosen := state.tracked_quest() == id
	return [title, about, "Śledzona" if chosen else "Śledź", not chosen, func() -> void:
		state.tracked = id
		MapView.goal = {}
		state.save()]
