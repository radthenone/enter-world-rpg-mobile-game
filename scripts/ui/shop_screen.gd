class_name ShopScreen
extends MenuPanel
## Okno kupca: zakładki „Kup” i „Sprzedaj”, rzeczy z ikoną i porównaniem do tego, co postać ma na sobie.

const BETTER := Color("8fd06a")
const WORSE := Color("e0705a")

var kind := ""
var place := ""

var _hud: TalkHud
var _selling := false
var _tabs := HBoxContainer.new()


static func open(hud: TalkHud, shop: String, who: String, where: String) -> void:
	var screen := ShopScreen.new()
	screen.kind = shop
	screen.place = where
	screen.title = who
	screen.note = "%s: %s" % [who, (Shops.KINDS[shop]["hello"] as Array).pick_random()]
	screen._hud = hud
	hud.open_panel(screen)


func _refresh() -> void:
	_note.text = note
	_purse.text = "Złoto: %d" % Adventure.current().gold
	for child in _list.get_children():
		_list.remove_child(child)
		if child != _tabs:
			child.queue_free()
	_list.add_child(_tabs)
	_fill_tabs()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_list.add_child(grid)
	if _selling:
		_fill_sale(grid)
	else:
		_fill_goods(grid)
	if grid.get_child_count() == 0:
		_list.add_child(_label("Plecak jest pusty. Wróć z łupami." if _selling else "Wszystko wykupione. Nowy towar będzie niedługo.", 21, MUTED))


func _fill_tabs() -> void:
	for child in _tabs.get_children():
		_tabs.remove_child(child)
		child.queue_free()
	_tabs.add_theme_constant_override("separation", 10)
	for tab: Array in [["Kup", false], ["Sprzedaj", true]]:
		var button := _button(tab[0])
		button.custom_minimum_size = Vector2(170, 56)
		if tab[1] == _selling:
			button.add_theme_stylebox_override("normal", _box(Color(0.36, 0.13, 0.12), Color("ffe2a0"), 3, 10))
		button.pressed.connect(func() -> void:
			_selling = tab[1]
			_refresh())
		_tabs.add_child(button)


func _fill_goods(grid: GridContainer) -> void:
	var state := Adventure.current()
	var about: Dictionary = Shops.KINDS[kind]
	if about.get("brews", false):
		for i in Shops.BREWS.size():
			var brew: Array = Shops.BREWS[i]
			_card(grid, null, brew[0], PARCHMENT, brew[1], "%d zł" % Shops.brew_price(i), state.gold >= Shops.brew_price(i), func() -> void:
				if Shops.drink(i, _hud.player.fighter):
					note = "%s działa od razu. Trochę szczypie w język." % brew[0])
	var bag := Survival.current()
	for food: String in about.get("food", []):
		var item: Array = Survival.FOODS[food]
		_card(grid, null, item[0], PARCHMENT, "Masz %d. Prowiant na drogę" % bag.amount(food), "%d zł" % item[1],
				state.gold >= int(item[1]) and bag.amount(food) < Survival.MAX_EACH, func() -> void:
					if bag.buy(food):
						note = "Zapakowane: %s." % String(item[0]).to_lower())
	var room := Equipment.current().bag.has("")
	for id in Shops.goods(kind, place):
		_card(grid, Items.icon(id), Items.data(id)["name"], Items.RARITY_COLORS[Items.data(id)["rarity"]], _describe(id), "%d zł" % Shops.price(id),
				room and state.gold >= Shops.price(id), func() -> void:
					if Shops.buy(id):
						note = "%s jest w twoim plecaku. Niech dobrze służy." % Items.data(id)["name"])
	if not room and not (about["slots"] as Array).is_empty():
		note = "Plecak jest pełny. Najpierw sprzedaj coś w zakładce obok."
		_note.text = note


func _fill_sale(grid: GridContainer) -> void:
	var gear := Equipment.current()
	for i in gear.bag.size():
		var id := gear.bag[i]
		if id != "":
			_card(grid, Items.icon(id), Items.data(id)["name"], Items.RARITY_COLORS[Items.data(id)["rarity"]], _describe(id), "+%d zł" % Shops.offer(id), true,
					func() -> void:
						note = "Biorę. %s znajdzie nowego właściciela." % Items.data(id)["name"]
						Shops.sell(i))


## Statystyki i różnica względem założonej rzeczy.
func _describe(id: String) -> String:
	var item := Items.data(id)
	var gear := Equipment.current()
	var parts := PackedStringArray([Items.SLOT_NAMES[item["slot"]]])
	if not gear.can_wear(id):
		return "%s, dla innej roli" % parts[0]
	var worn: String = gear.worn.get(item["slot"], "")
	var now: Dictionary = {} if worn == "" else Items.data(worn)["stats"]
	for stat in Items.STATS:
		var value := int(item["stats"].get(stat, 0))
		var change := value - int(now.get(stat, 0))
		if value != 0 or change != 0:
			parts.append("%s %d%s" % [Items.STAT_NAMES[stat], value, "" if change == 0 else " [color=#%s](%+d)[/color]" % [(BETTER if change > 0 else WORSE).to_html(false), change]])
	return "  ".join(parts)


func _card(grid: GridContainer, icon: Texture2D, name_: String, color: Color, about: String, price: String, active: bool, action: Callable) -> void:
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", _box(Color(0.15, 0.1, 0.1, 0.9), color.darkened(0.35) if icon else Color(0.45, 0.36, 0.22), 2 if icon else 1, 8))
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_theme_constant_override("separation", 10)
	frame.add_child(line)
	if icon:
		var picture := TextureRect.new()
		picture.texture = icon
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2(68, 68)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(picture)
	var texts := VBoxContainer.new()
	texts.mouse_filter = Control.MOUSE_FILTER_PASS
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 2)
	var head := _label(name_, 21, color.lightened(0.15))
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(head)
	var details := RichTextLabel.new()
	details.bbcode_enabled = true
	details.fit_content = true
	details.scroll_active = false
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.add_theme_font_size_override("normal_font_size", 17)
	details.add_theme_color_override("default_color", MUTED)
	details.text = about
	texts.add_child(details)
	line.add_child(texts)
	var button := _action(price, active, action)
	button.custom_minimum_size = Vector2(104, 60)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(button)
	grid.add_child(frame)
