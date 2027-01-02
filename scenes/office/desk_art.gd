class_name DeskArt
extends RefCounted
## Draws decorated desks. The pictures have the corner of the desk in the same place as all furniture, see MapView.

const _PATH := "res://assets/desks/%s.png"
## How far each place is from where the things in the pictures stand, in pixels of the pictures.
const _PLACES: Array[Vector2] = [Vector2(-23, -6), Vector2(23, -6), Vector2(-23, 7), Vector2(22, 7)]
const _NOTES := 3
const _NOTE := Vector2(8, 8)
const _NOTE_EDGE := Color(0.1, 0.06, 0.16, 0.35)

## Drawing doesn't hold on to them.
static var _pictures: Dictionary[String, Texture2D] = {}
static var _icons: Dictionary[String, AtlasTexture] = {}


static func picture(name: String) -> Texture2D:
	if not _pictures.has(name):
		_pictures[name] = load(_PATH % name)
	return _pictures[name]


static func chair(color: String, facing: String) -> Texture2D:
	return picture("chair_%s_%s" % [color, facing])


## "corner" is the bottom left corner of the tiles that the desk is on, and "zoom" the size of a pixel.
static func draw(canvas: CanvasItem, look: DeskLook, notes: Array[int], corner: Vector2, zoom: float) -> void:
	_lay(canvas, "top_%s_%s" % [look.top, look.screen], corner, zoom)
	for i in DeskLook.PLACES:
		if look.things[i] != "":
			_lay(canvas, "thing_" + look.things[i], corner + _PLACES[i] * zoom, zoom)
	for i in mini(notes.size(), _NOTES):
		var at := corner + Vector2(19 + i * 11, -48 + (i % 2) * 2) * zoom
		canvas.draw_rect(Rect2(at + Vector2(0, zoom), _NOTE * zoom), _NOTE_EDGE)
		canvas.draw_rect(Rect2(at, _NOTE * zoom), Desk.NOTE_COLORS[notes[notes.size() - 1 - i]])


static func draw_chair(canvas: CanvasItem, color: String, corner: Vector2, zoom: float) -> void:
	_lay(canvas, "chair_%s_up" % color, corner, zoom)


## A thing by itself.
static func icon(thing: String) -> Texture2D:
	if not _icons.has(thing):
		var whole := picture("thing_" + thing)
		var part := AtlasTexture.new()
		part.atlas = whole
		part.region = whole.get_image().get_used_rect()
		_icons[thing] = part
	return _icons[thing]


static func _lay(canvas: CanvasItem, name: String, corner: Vector2, zoom: float) -> void:
	var texture := picture(name)
	canvas.draw_texture_rect(
		texture, Rect2(corner + Vector2(-MapView.BORDER.x, MapView.BORDER.y - texture.get_height()) * zoom,
		texture.get_size() * zoom), false)
