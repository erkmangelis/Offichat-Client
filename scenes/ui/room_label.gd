extends PanelContainer
## Says which room we are in, and whether what we say here is private.

var _shown := ""

@onready var _text: Label = $Text


func _process(_delta: float) -> void:
	if Office.me == null:
		return
	var zone := Office.map.zone_at(Office.me.position)
	var text := zone.title() if zone != null else ""
	if zone != null and zone.is_private:
		text += "  ·  " + tr("PRIVATE_ROOM")
		if Talk.locked.has(zone.id):
			text += "  ·  " + tr("ROOM_LOCKED")
	if zone != null and zone.stage_of != "" and Talk.has("stage"):
		text += "  ·  " + tr("STAGE_HINT")
	if text == _shown:
		return
	_shown = text
	_text.text = text
	visible = text != ""
	reset_size()
