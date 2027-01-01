class_name RoomBanner
extends PanelContainer
## The name of the room that we just walked into, at the top and only for a moment.

const _SECONDS := 2.2
const _FADE_SECONDS := 0.25
## The game stays visible behind it.
const _OPACITY := 0.7
const _FONT_SIZE := 32

var _room := ""
var _name := UiParts.whole_label("", "BrandLabel")
var _about := UiParts.whole_label("")
var _tween: Tween


func _ready() -> void:
	theme = GameTheme.get_theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := GameTheme.frame(Color(GameTheme.PANEL, _OPACITY))
	frame.border_color.a = _OPACITY
	add_theme_stylebox_override("panel", frame)
	var column := UiParts.column(0)
	_name.add_theme_font_size_override("font_size", _FONT_SIZE)
	for label: Label in [_name, _about]:
		label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(label)
	add_child(column)
	modulate.a = 0.0


func is_shown() -> bool:
	return modulate.a > 0.0


func _process(_delta: float) -> void:
	if Office.me == null:
		return
	var zone := Office.map.area_at(Office.me.position)
	if zone == null or zone.id == _room or zone.id == "outside":
		return
	_room = zone.id
	# In the quick interface the name is elsewhere.
	if not is_visible_in_tree():
		return
	_name.text = zone.title()
	_about.text = tr("BANNER_PRIVATE" if zone.is_private else "STAGE_HINT" if zone.stage_of != "" else "BANNER_OPEN")
	reset_size()
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, _FADE_SECONDS)
	_tween.tween_interval(_SECONDS)
	_tween.tween_property(self, "modulate:a", 0.0, _FADE_SECONDS)
