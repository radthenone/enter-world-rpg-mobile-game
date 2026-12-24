class_name GuildMenu
extends RefCounted
## Rozmowa z mistrzem gildii: wstąpienie, zlecenia i ranga.


static func open(hud: TalkHud) -> void:
	var state := Adventure.current()
	var news := state.heard("mistrz")
	var town := Travel.town
	var panel := MenuPanel.new()
	panel.title = Travel.place
	panel.note = news if news != "" else ("Mistrz: Gildia żyje z ludzi, którzy znają drogi. Dołączysz?" if not state.member
			else "Mistrz: Wybierz zlecenie. Zapłatę dostaniesz na miejscu.")
	panel.rows = func() -> Array:
		if not state.member:
			return [["Wstąp do gildii", "Za darmo. Dostaniesz dostęp do płatnych zleceń", "Dołącz", true, func() -> void:
				state.member = true
				state.save()
				panel.note = "Mistrz: Witaj wśród swoich, %s." % Adventure.RANKS[0].to_lower()]]
		var rows: Array = []
		if state.job.is_empty():
			for offer in state.offers(town):
				rows.append([Adventure.JOBS[offer["kind"]][0], Adventure.describe(offer), "%d zł" % offer["pay"], true, func() -> void:
					state.take(offer)
					panel.note = "Mistrz: Ruszaj. Dorożka spod bramy skróci ci drogę."])
		else:
			rows.append([Adventure.JOBS[state.job["kind"]][0], Adventure.describe(state.job), "Porzuć", true, func() -> void:
				state.drop()
				panel.note = "Mistrz: Szkoda. Zlecenie wraca na tablicę."])
		var next := state.rank() + 1
		rows.append(["Ranga: " + Adventure.RANKS[state.rank()], "Wykonane zlecenia: %d%s" % [state.done_jobs,
				". Następna ranga od %d" % Adventure.RANK_STEPS[next] if next < Adventure.RANKS.size() else ""], "", false, Callable()])
		return rows
	hud.open_panel(panel)
