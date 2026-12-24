extends Fx
## Podstawia się pod warstwę efektów 2D i przekazuje każdy efekt walki do widoku 3D.

var spells: Node3D


func _process(_delta: float) -> void:
	for item in _items:
		spells.call(&"cast", item)
	_items.clear()


func _draw() -> void:
	pass
