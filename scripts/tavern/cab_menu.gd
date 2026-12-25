class_name CabMenu
extends RefCounted
## Dorożkarz przy bramie: przejazd do innego miasta za złoto.


static func price(from: String, to: String) -> int:
	return 4 + int(Routes.distance(from, to) / 16.0)


## Czy w tym mieście czeka odbiorca przesyłki, nagroda albo cel zlecenia.
static func _is_wanted(town: String) -> bool:
	var state := Adventure.current()
	return state.jobs.any(func(job: Dictionary) -> bool: return job["signed"] and job["kind"] in ["list", "straz", "wiesci"] and job["to"] == town) \
			or state.errands.any(func(errand: Dictionary) -> bool:
				return errand["giver"]["town"] == town if Errands.is_ready(errand) else errand["to"].get("town", "") == town)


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
			var about := "Tu masz misję albo zlecenie" if _is_wanted(town) else "Przejazd pod samą bramę"
			rows.append([town, about, "%d zł" % cost, state.gold >= cost, func() -> void:
				if state.pay(cost):
					state.save()
					var spot := Routes.arrival(town)
					Travel.ride(hud.get_tree(), Travel.iso(spot.x, spot.y))])
		return rows
	hud.open_panel(panel)
