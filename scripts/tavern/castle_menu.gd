class_name CastleMenu
extends RefCounted
## Rozmowa ze strażą przy bramie zamku: opłata za wejście, stała przepustka albo umiejętność kupca.


static func open(hud: TalkHud, town: String) -> void:
	var state := Adventure.current()
	var news := state.heard("straznik")
	if state.may_enter(town):
		hud.say("Strażnik zamku", news if news != "" else "Droga wolna.")
		return
	var panel := MenuPanel.new()
	panel.title = "Brama zamku"
	panel.note = news if news != "" else "Strażnik: Stój! Do zamku nie wchodzi byle kto. Pokaż przepustkę albo zapłać."
	var admit := func(price: int, forever: bool) -> void:
		if state.pay(price):
			state.admit(town, forever)
			panel.close()
			hud.say("Strażnik zamku", "Przepustka w porządku. Pokazuj ją przy bramie, a zawsze przejdziesz." if forever
					else "Zapłacone. Wchodź, zanim się rozmyślę.")
	panel.rows = func() -> Array:
		return [
			["Opłata za wejście", "Jedna wizyta. Po odejściu od bramy płacisz znowu", "%d zł" % Adventure.ENTRY_PRICE,
					state.gold >= Adventure.ENTRY_PRICE, admit.bind(Adventure.ENTRY_PRICE, false)],
			["Przepustka na stałe", "Ważna tylko w tym zamku. Dostaniesz ją też za darmo, gdy przyniesiesz tu rozkaz dla straży z gildii",
					"%d zł" % Adventure.PASS_PRICE, state.gold >= Adventure.PASS_PRICE, admit.bind(Adventure.PASS_PRICE, true)],
			["Umiejętność kupca", "Kto ją zna, wchodzi do każdego zamku bez opłat. Tobie jeszcze jej brakuje", "", false, Callable()],
		]
	hud.open_panel(panel)
