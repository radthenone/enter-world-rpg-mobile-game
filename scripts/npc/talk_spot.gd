class_name TalkSpot
extends Node2D
## Miejsce, przy którym pojawia się przycisk działania (karczmarz, łóżko, tablica, dorożka).

var label := ""
var action: Callable
## Im mniej, tym chętniej przycisk wybiera to miejsce zamiast stojących obok osób.
var weight := 0.6


static func make(text: String, call_when_used: Callable) -> TalkSpot:
	var result := TalkSpot.new()
	result.label = text
	result.action = call_when_used
	return result


func _ready() -> void:
	add_to_group(&"talk")


func talk_label() -> String:
	return label


func talk(hud: TalkHud) -> void:
	action.call(hud)
