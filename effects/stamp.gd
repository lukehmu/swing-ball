class_name Stamp
## Draws the character and object art, turned and stretched.


## Centres a square texture on the item. The stretch applies along the given axis,
## whichever way the art is facing.
static func draw(item: CanvasItem, texture: Texture2D, size: float, facing: float,
		tint := Color.WHITE, axis := 0.0, stretch := Vector2.ONE, at := Vector2.ZERO) -> void:
	item.draw_set_transform_matrix(
		Transform2D(axis, stretch, 0.0, at) * Transform2D(facing - axis, Vector2.ZERO))
	item.draw_texture_rect(texture, Rect2(Vector2.ONE * size / -2.0, Vector2.ONE * size), false, tint)
	item.draw_set_transform_matrix(Transform2D.IDENTITY)
