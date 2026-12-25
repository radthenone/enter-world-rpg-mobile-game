class_name GuildMenu
extends RefCounted
## Okienko gildii (zgłaszanie kartek z tablicy, zapłata, porzucanie) i rozmowa z mistrzem o rangach i kategoriach.


static func open(hud: TalkHud) -> void:
	var state := Adventure.current()
	var panel := MenuPanel.new()
	panel.title = "Okienko: " + Travel.place.trim_prefix("Gildia: ")
	panel.note = _greeting(state)
	panel.rows = func() -> Array:
		if not state.member:
			return [_join(panel)]
		var rows: Array = []
		for job: Dictionary in state.jobs:
			rows.append(_row(job, panel))
		if rows.is_empty():
			rows.append(["Nie masz żadnej kartki", "Podejdź do dużej tablicy na ścianie i zdejmij ogłoszenie, a potem wróć z nim tutaj", "", false, Callable()])
		return rows
	hud.open_panel(panel)


static func master(hud: TalkHud) -> void:
	var state := Adventure.current()
	var news := state.heard("mistrz")
	var panel := MenuPanel.new()
	panel.title = "Mistrz gildii"
	panel.note = "Mistrz: " + (news if news != "" else "Kartki wiszą na tablicy, a formalności załatwisz w okienku." if state.member
			else "Gildia żyje z ludzi, którzy znają drogi. Dołączysz?")
	panel.rows = func() -> Array:
		if not state.member:
			return [_join(panel)]
		var next := state.rank() + 1
		var grade := Missions.my_grade()
		return [
			["Ranga: " + Adventure.RANKS[state.rank()], "Wykonane zlecenia: %d.%s Każda ranga podnosi zapłatę o 10%%." % [state.done_jobs,
					" Następna ranga od %d." % Adventure.RANK_STEPS[next] if next < Adventure.RANKS.size() else ""], "", false, Callable()],
			["Twoja kategoria: " + Missions.GRADES[grade], "Możesz brać zlecenia tej kategorii i niższych.%s" % (
					" Kategoria %s od %d poziomu postaci." % [Missions.GRADES[grade + 1], Missions.GRADE_LEVELS[grade + 1]]
					if grade + 1 < Missions.GRADES.size() else " Wyższej nie ma."), "", false, Callable()],
		]
	hud.open_panel(panel)


static func _greeting(state: Adventure) -> String:
	if not state.member:
		return "Urzędnik: Pierwszy raz? Najpierw wpis do księgi gildii, potem zlecenia."
	if state.jobs.any(Missions.is_ready):
		return "Urzędnik: Widzę, że robota zrobiona. Proszę podejść po zapłatę."
	if state.jobs.any(func(job: Dictionary) -> bool: return not job["signed"]):
		return "Urzędnik: Kartka z tablicy? Proszę podać, wpiszę do księgi."
	return "Urzędnik: Następny! W czym mogę pomóc?"


static func _join(panel: MenuPanel) -> Array:
	return ["Wstąp do gildii", "Za darmo. Dostaniesz dostęp do płatnych zleceń", "Dołącz", true, func() -> void:
		Adventure.current().member = true
		Adventure.current().save()
		panel.note = "Witaj wśród swoich, %s." % Adventure.RANKS[0].to_lower()]


static func _row(job: Dictionary, panel: MenuPanel) -> Array:
	var state := Adventure.current()
	var give_back := func() -> void:
		state.drop(job)
		panel.note = "Urzędnik: Szkoda. Kartka wraca na tablicę."
	var name_ := "[%s] %s" % [Missions.GRADES[job["grade"]], Missions.title(job)]
	if not job["signed"]:
		return [name_, Missions.goal(job) + " Zapłata: %d zł." % job["pay"], "Zgłoś", true, func() -> void:
			state.register(job)
			var team := Roster.current()
			panel.note = "Urzędnik: Wpisane i ostemplowane. " + ("Dorożka spod bramy skróci drogę." if team.team.is_empty()
					else "Drużyna już tu idzie (%s), zaczekaj na nią przed wyjściem z miasta." % team.names() if team.waiting_for_team()
					else "Powodzenia."), "Oddaj", give_back]
	var ready := Missions.is_ready(job)
	var about := "Zrobione, zapłata czeka" if ready else Missions.goal(job)
	if not ready and job["kind"] not in ["list", "straz"]:
		about += " Postęp: %d z %d." % [Missions.progress(job), job["need"]]
	var row := [name_, about, "%d zł" % job["pay"], ready, func() -> void:
		panel.note = "Urzędnik: Pieczęć, podpis, złoto. " + state.hand_in(job)]
	return row if ready else row + ["Oddaj", give_back]
