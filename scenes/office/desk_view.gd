class_name DeskView
extends Node2D
## A desk on the map. Its origin is the bottom left corner of its tiles.

## What it looks like while it is nobody's own.
var plain: Texture2D
var desk: Desk:
	set(value):
		desk = value
		queue_redraw()


func _init(new_plain: Texture2D) -> void:
	plain = new_plain
	material = MapView.PIXELS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _draw() -> void:
	if desk != null and desk.look != null:
		DeskArt.draw(self, desk.look, desk.notes, Vector2.ZERO, 1.0 / MapView.DETAIL)
		return
	draw_texture_rect(
		plain, Rect2(Vector2(-MapView.BORDER.x, MapView.BORDER.y - plain.get_height()) / MapView.DETAIL,
		plain.get_size() / MapView.DETAIL), false)
