class_name CabMenu
extends RefCounted
## Dorożkarz przy bramie: przejazd do innego miasta za złoto.


static func price(from: String, to: String) -> int:
	return 4 + int(Routes.distance(from, to) / 16.0)


static func open(hud: TalkHud) -> void:
	if Roster.current().waiting_for_team():
		hud.say("Dorożkarz", "Zaczekajmy na resztę: %s. Zaraz tu będą." % Roster.current().names())
		return
	var state := Adventure.current()
	var here := Travel.town
	var panel := MenuPanel.new()
	panel.title = "Dorożka"
	panel.note = "Dorożkarz: Dokąd jedziemy?"
	panel.rows = func() -> Array:
		var rows: Array = []
		var towns := Routes.towns_with_host()
		towns.sort_custom(func(a: String, b: String) -> bool: return Routes.distance(here, a) < Routes.distance(here, b))
		for town in towns:
			if town == here:
				continue
			var cost := price(here, town)
			var about := "Tu masz zlecenie" if state.job.get("to", "") == town else "Przejazd pod samą bramę"
			rows.append([town, about, "%d zł" % cost, state.gold >= cost, func() -> void:
				if state.pay(cost):
					state.save()
					var spot := Routes.arrival(town)
					Travel.ride(hud.get_tree(), Travel.iso(spot.x, spot.y))])
		return rows
	hud.open_panel(panel)
