class_name SignBoard
extends Node2D
## Szyld nad drzwiami: znaczek taki jak na mapie i nazwa, czytelne z daleka.

## Wysokość nad progiem w pikselach świata.
const HEIGHT := 118.0
## Rysujemy cztery razy większy i zmniejszamy, żeby napis był ostry mimo zbliżenia kamery.
const FINE := 4.0

var kind := ""
var text := ""


func _ready() -> void:
	scale = Vector2.ONE / FINE
	# zawsze nad budynkami i drzewami
	z_index = 20
	# czytelne także w nocy
	material = Fx.unshaded(false)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var font_size := 52
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var area := Rect2(-(wide + 130.0) / 2.0, -42.0, wide + 130.0, 84.0)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("3a2418")
	box.border_color = Color("e8c070")
	box.set_border_width_all(6)
	box.set_corner_radius_all(20)
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 8
	draw_style_box(box, area)
	MapView.icon(self, kind, Vector2(area.position.x + 46.0, 0), 112.0)
	draw_string(font, Vector2(area.position.x + 108.0, 18.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("fff2d6"))
