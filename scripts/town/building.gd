class_name Building
extends StaticBody2D
## Budynek miasteczka: przezroczysty, gdy postać stoi za nim.
##
## Punkt (0,0) to środek podstawy i po nim działa sortowanie Y. Jest poprawne dla
## podstaw, których boki różnią się najwyżej o jeden kafelek. Dłuższy budynek
## trzeba podzielić na kilka scen.

const HIDDEN_ALPHA := 0.4
const FADE_TIME := 0.2

var _tween: Tween

@onready var _sprite: Sprite2D = $Sprite
@onready var _behind_area: Area2D = $BehindArea


func _ready() -> void:
	_behind_area.body_entered.connect(func(_body: Node2D) -> void: _fade_to(HIDDEN_ALPHA))
	_behind_area.body_exited.connect(func(_body: Node2D) -> void: _fade_to(1.0))


func _fade_to(alpha: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_sprite, "modulate:a", alpha, FADE_TIME)
