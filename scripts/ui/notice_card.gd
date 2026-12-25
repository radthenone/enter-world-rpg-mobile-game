class_name NoticeCard
extends Button
## Kartka z ogłoszeniem: postrzępiony pergamin, gwóźdź, rysunek tuszem, pieczęć z kategorią i zapłata.
## Mała wisi na tablicy, duża (large) pokazuje całą treść.

const INK := Color("33241a")
const FADED := Color("6b5440")

var job := {}
var large := false
## Zlecenie powyżej kategorii gracza.
var dimmed := false:
	set(value):
		dimmed = value
		modulate = Color(0.62, 0.58, 0.56) if value else Color.WHITE


static func make(what: Dictionary, big := false) -> NoticeCard:
	var result := NoticeCard.new()
	result.job = what
	result.large = big
	return result


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP if large else Control.MOUSE_FILTER_PASS
	for look: String in ["normal", "hover", "pressed"]:
		add_theme_stylebox_override(look, StyleBoxEmpty.new())
	if large:
		_text(Missions.title(job), Rect2(40, 44, 430, 44), 32, INK)
		_text("Zlecenie kategorii %s, %s" % [Missions.GRADES[job["grade"]], job["from"]], Rect2(40, 92, 430, 28), 19, FADED)
		_text("„%s”" % NoticeBoard.words(job), Rect2(40, 142, 560, 60), 22, INK)
		_text(NoticeBoard.client(job), Rect2(40, 206, 560, 28), 19, FADED, HORIZONTAL_ALIGNMENT_RIGHT)
		_text(Missions.goal(job), Rect2(40, 254, 560, 60), 23, INK)
		_text(Missions.hint(job), Rect2(40, 318, 560, 84), 19, FADED)
		var state := "" if not Adventure.current().jobs.has(job) else "  (%s)" % ("zgłoszone" if job["signed"] else "zgłoś w okienku")
		_text("Zapłata: %d zł%s" % [job["pay"], state], Rect2(40, 420, 560, 36), 26, Color("7a4a12"))
	else:
		_text(Missions.title(job), Rect2(14, 26, 136, 52), 19, INK)
		_text(Missions.goal(job).trim_suffix("."), Rect2(14, 84, 186, 66), 15, FADED)
		_text("%d zł" % job["pay"], Rect2(14, 160, 100, 26), 20, Color("7a4a12"))


func _text(what: String, area: Rect2, font: int, color: Color, side := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var label := Label.new()
	label.text = what
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = side
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("line_spacing", -1)
	label.position = area.position
	label.size = area.size
	add_child(label)


func _draw() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(job["id"])
	var edge := _torn(random)
	draw_colored_polygon(Transform2D(0.0, Vector2(4, 6)) * edge, Color(0, 0, 0, 0.35))
	var paper := Color("e4d2a6").lerp(Color("d2b985"), random.randf())
	draw_colored_polygon(edge, paper)
	var line := edge.duplicate()
	line.append(edge[0])
	draw_polyline(line, paper.darkened(0.35), 1.5, true)
	for i in 3:
		draw_circle(Vector2(random.randf() * size.x * 0.7 + size.x * 0.15, random.randf() * size.y * 0.7 + size.y * 0.15), random.randf_range(8, 20), Color(paper.darkened(0.2), 0.16))
	# gwóźdź
	draw_circle(Vector2(size.x * 0.5 + 1, 13), 6, Color(0, 0, 0, 0.35))
	draw_circle(Vector2(size.x * 0.5, 11), 6, Color("4b4640"))
	draw_circle(Vector2(size.x * 0.5 - 2, 9), 2, Color("b9b0a2"))
	if large:
		_seal(Vector2(size.x - 84, 82), 42, 40)
		_picture(Vector2(size.x - 176, 82), 1.5)
	else:
		_picture(Vector2(size.x - 38, 50), 1.0)
		_seal(Vector2(size.x - 38, size.y - 34), 22, 22)


## Brzeg pergaminu z drobnymi nierównościami.
func _torn(random: RandomNumberGenerator) -> PackedVector2Array:
	var result := PackedVector2Array()
	var corners: Array[Vector2] = [Vector2(3, 3), Vector2(size.x - 3, 3), size - Vector2(3, 3), Vector2(3, size.y - 3)]
	for i in 4:
		var a := corners[i]
		var b := corners[(i + 1) % 4]
		var steps := int(a.distance_to(b) / 18.0)
		for k in steps:
			result.append(a.lerp(b, float(k) / steps) + Vector2(random.randf_range(-2, 2), random.randf_range(-2, 2)))
	return result


## Lakowa pieczęć z literą kategorii.
func _seal(at: Vector2, radius: float, font: int) -> void:
	var color := Missions.GRADE_COLORS[job["grade"]]
	var blob := PackedVector2Array()
	for i in 28:
		blob.append(at + Vector2.from_angle(TAU * i / 28.0) * radius * (1.0 + 0.07 * sin(i * 1.9 + job["grade"])))
	draw_colored_polygon(Transform2D(0.0, Vector2(2, 3)) * blob, Color(0, 0, 0, 0.3))
	draw_colored_polygon(blob, color)
	draw_arc(at, radius * 0.76, 0, TAU, 32, color.darkened(0.35), 2.0, true)
	draw_arc(at, radius * 0.9, PI * 1.05, PI * 1.6, 12, color.lightened(0.35), 2.0, true)
	var letter := Missions.GRADES[job["grade"]]
	var face := get_theme_default_font()
	var wide := face.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font).x
	draw_string(face, at + Vector2(-wide * 0.5, font * 0.36), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font, Color("fbeecb"))


## Prosty rysunek tuszem, który z daleka mówi, o co chodzi. Mieści się w kwadracie 40x40 wokół środka.
func _picture(at: Vector2, zoom: float) -> void:
	draw_set_transform(at, 0.0, Vector2(zoom, zoom))
	var ink := Color(INK, 0.8)
	match Missions.KINDS[job["kind"]]["icon"]:
		"list":
			draw_rect(Rect2(-18, -12, 36, 24), ink, false, 2.0)
			draw_polyline([Vector2(-18, -12), Vector2(0, 3), Vector2(18, -12)], ink, 2.0, true)
		"tarcza":
			draw_polyline([Vector2(-14, -16), Vector2(14, -16), Vector2(14, 2), Vector2(0, 18), Vector2(-14, 2), Vector2(-14, -16)], ink, 2.0, true)
			draw_line(Vector2(0, -16), Vector2(0, 17), ink, 2.0)
			draw_line(Vector2(-14, -4), Vector2(14, -4), ink, 2.0)
		"dymek":
			draw_polyline([Vector2(-18, -14), Vector2(18, -14), Vector2(18, 7), Vector2(-4, 7), Vector2(-12, 16), Vector2(-11, 7), Vector2(-18, 7), Vector2(-18, -14)], ink, 2.0, true)
			for x in [-8, 0, 8]:
				draw_circle(Vector2(x, -3), 2, ink)
		"worek":
			draw_polyline([Vector2(-5, -10), Vector2(-15, 6), Vector2(-12, 17), Vector2(12, 17), Vector2(15, 6), Vector2(5, -10), Vector2(-5, -10), Vector2(-9, -17), Vector2(9, -17), Vector2(5, -10)], ink, 2.0, true)
		"drzewo":
			for y in [-18, -8, 2]:
				draw_polyline([Vector2(-6 - (y + 18) * 0.45, y + 12), Vector2(0, y), Vector2(6 + (y + 18) * 0.45, y + 12), Vector2(-6 - (y + 18) * 0.45, y + 12)], ink, 2.0, true)
			draw_line(Vector2(0, 14), Vector2(0, 20), ink, 3.0)
		"klos":
			draw_line(Vector2(0, 19), Vector2(0, -16), ink, 2.0)
			for y in [-12, -5, 2]:
				draw_line(Vector2(0, y + 6), Vector2(-9, y - 2), ink, 3.0)
				draw_line(Vector2(0, y + 6), Vector2(9, y - 2), ink, 3.0)
		"nagrobek":
			draw_arc(Vector2(0, -5), 12, PI, TAU, 16, ink, 2.0, true)
			draw_polyline([Vector2(-12, -5), Vector2(-12, 16), Vector2(12, 16), Vector2(12, -5)], ink, 2.0, true)
			draw_line(Vector2(0, -10), Vector2(0, 6), ink, 2.0)
			draw_line(Vector2(-6, -4), Vector2(6, -4), ink, 2.0)
			draw_line(Vector2(-19, 17), Vector2(19, 17), ink, 2.0)
		"lapa":
			draw_circle(Vector2(0, 6), 8, ink)
			for toe: Vector2 in [Vector2(-12, -3), Vector2(-5, -11), Vector2(5, -11), Vector2(12, -3)]:
				draw_circle(toe, 4, ink)
		"czaszka":
			draw_circle(Vector2(0, -4), 14, ink)
			draw_rect(Rect2(-7, 6, 14, 10), ink)
			for x in [-5, 5]:
				draw_circle(Vector2(x, -3), 4, Color("dcc797"))
			for x in [-3, 3]:
				draw_line(Vector2(x, 9), Vector2(x, 16), Color("dcc797"), 1.5)
		"miecze":
			for side in [-1, 1]:
				draw_line(Vector2(-15 * side, -16), Vector2(12 * side, 13), ink, 3.0, true)
				draw_line(Vector2(4 * side, 13), Vector2(13 * side, 4), ink, 2.5, true)
				draw_line(Vector2(12 * side, 13), Vector2(16 * side, 17), ink, 4.0, true)
		"schody":
			draw_polyline([Vector2(-18, -14), Vector2(-9, -14), Vector2(-9, -5), Vector2(0, -5), Vector2(0, 4), Vector2(9, 4), Vector2(9, 13), Vector2(18, 13)], ink, 3.0)
		"korona":
			draw_colored_polygon([Vector2(-16, 12), Vector2(-18, -10), Vector2(-8, 0), Vector2(0, -15), Vector2(8, 0), Vector2(18, -10), Vector2(16, 12)], ink)
	draw_set_transform(Vector2.ZERO)
