extends PanelContainer
## An iron plate: the theme's panel with a bolt in each corner.

const INSET := 24.0


func _draw() -> void:
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var at := Vector2(INSET, INSET) + corner * (size - Vector2(INSET * 2.0, INSET * 2.0 + 6.0))
		draw_circle(at, 8.0, Color("1a1a24"))
		draw_circle(at, 5.5, Color("6f7598"))
		draw_circle(at + Vector2(-1.5, -1.5), 2.0, Color("b4b9d2"))
