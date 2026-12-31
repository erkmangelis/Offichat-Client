class_name CaptionsPanel
extends PanelContainer
## What people around us are saying, for those who turned captions on for their own voice.

const _MOST_LINES := 3
const _SECONDS := 6.0
const _WIDTH := 460.0

## The newest last: {id, name, text, final, left}.
var _lines: Array[Dictionary] = []

@onready var _text: Label = %Text


func _ready() -> void:
	Voice.captioned.connect(add)
	hide()


func _process(delta: float) -> void:
	if _lines.is_empty():
		return
	for line in _lines:
		line["left"] -= delta
	var before := _lines.size()
	_lines.assign(_lines.filter(func(line: Dictionary) -> bool: return line["left"] > 0.0))
	if _lines.size() != before:
		_refresh()


func add(person: Person, text: String, final: bool) -> void:
	for line in _lines:
		if line["id"] == person.id and not line["final"]:
			_lines.erase(line)
			break
	_lines.append({
		"id": person.id, "name": person.display_name, "text": text, "final": final, "left": _SECONDS})
	if _lines.size() > _MOST_LINES:
		_lines.pop_front()
	_refresh()


func _refresh() -> void:
	visible = not _lines.is_empty()
	var rows := PackedStringArray()
	for line in _lines:
		rows.append("%s: %s" % [line["name"], line["text"]])
	_text.text = "\n".join(rows)
	_text.custom_minimum_size.x = _WIDTH
