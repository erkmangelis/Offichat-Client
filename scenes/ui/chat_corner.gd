class_name ChatCorner
extends VBoxContainer
## The corner at the bottom left inside the game: where we are and who hears us, and the last lines of the chat.
## Enter opens the whole chat, with a tab for each conversation.

const _WIDTH := 380.0
const _HEIGHT := 330.0
const _LINES := 3
## After this long a line is gone from the corner. The chat still has it.
const _LINE_SECONDS := 25.0
const _CHECK_SECONDS := 0.2
const _NEARBY := "nearby"
const _KEY_COLOR := Color("1b202e")

var chat: ChatPanel:
	set(value):
		chat = value
		chat.line_added.connect(_on_line_added)
		chat.left.connect(close)
## Where the chat panel goes.
var slot := MarginContainer.new()

var _plate := PanelContainer.new()
var _room := UiParts.whole_label("")
var _listeners := UiParts.label("")
var _lines := UiParts.column(4)
var _write := Button.new()
var _box := PanelContainer.new()
var _tabs := UiParts.row(2)
var _open := _NEARBY
var _whispers: Array[int] = []
var _unread: Dictionary[String, int] = {}
var _wait := 0.0


func _ready() -> void:
	theme = GameTheme.get_theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 10)
	_plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var texts := UiParts.column(-2)
	_plate.add_child(texts)
	_room.theme_type_variation = "BrandLabel"
	_room.add_theme_font_size_override("font_size", 25)
	texts.add_child(_room)
	_listeners.clip_text = false
	_listeners.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_listeners.add_theme_font_size_override("font_size", 14)
	texts.add_child(_listeners)
	add_child(_plate)
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lines)

	_write.focus_mode = Control.FOCUS_NONE
	_write.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_write.pressed.connect(open)
	var row := UiParts.row()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(key_label("Enter"))
	var text := Label.new()
	text.text = "CHAT_WRITE"
	row.add_child(text)
	_write.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BOTH
	row.minimum_size_changed.connect(
		func() -> void: _write.custom_minimum_size = row.get_combined_minimum_size() + Vector2(24, 14))
	_write.custom_minimum_size = row.get_combined_minimum_size() + Vector2(24, 14)
	add_child(_write)

	_box.hide()
	_box.custom_minimum_size.y = _HEIGHT
	var column := UiParts.column(4)
	_box.add_child(column)
	column.add_child(_tabs)
	slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(slot)
	add_child(_box)
	Office.chat_received.connect(_on_chat_received)
	Office.person_left.connect(_on_person_left)
	get_viewport().size_changed.connect(_fit)
	_fit()


## A key as it is drawn everywhere in the game.
static func key_label(key: String) -> Label:
	var label := UiParts.whole_label(key)
	label.add_theme_font_override("font", preload("res://assets/fonts/jersey15.ttf"))
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", _KEY_COLOR)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box := StyleBoxFlat.new()
	box.bg_color = GameTheme.ACCENT
	box.content_margin_left = 6.0
	box.content_margin_right = 6.0
	label.add_theme_stylebox_override("normal", box)
	return label


## Puts the conversation back that was open here, after the chat panel showed another one. The box stays closed.
func show_again() -> void:
	show_chat(_open)
	close()


func is_open() -> bool:
	return _box.visible


## How wide it is at the bottom.
func width_below() -> float:
	return size.x if is_open() else _write.size.x


func open() -> void:
	show_chat(_open)
	chat.focus_input()


func close() -> void:
	_box.hide()
	_write.show()
	_lines.show()
	get_viewport().gui_release_focus()


func whisper_to(person: Person) -> void:
	if not _whispers.has(person.id):
		_whispers.append(person.id)
	_open = "@%d" % person.id
	open()


## Shows one conversation: "nearby", "#" and a channel, or "@" and the id of a person.
func show_chat(key: String) -> void:
	if key.begins_with("@") and not Office.people.has(int(key.substr(1))):
		key = _NEARBY
	_open = key
	_unread.erase(key)
	if key == _NEARBY:
		chat.show_only(ChatMessage.NEARBY)
	elif key.begins_with("@"):
		chat.show_only(ChatMessage.WHISPER, "", Office.people[int(key.substr(1))])
	else:
		chat.show_only(ChatMessage.OFFICE, key.substr(1))
	chat.set_hint("")
	_box.show()
	_write.hide()
	_lines.hide()
	_refresh_tabs()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or Office.me == null or not is_visible_in_tree():
		return
	_wait = _CHECK_SECONDS
	var zone := Office.map.area_at(Office.me.position)
	_room.text = zone.title() if zone != null else ""
	if zone != null and Talk.locked.has(zone.id):
		_room.text += " · " + tr("ROOM_LOCKED")
	var around := Office.listeners()
	_listeners.text = tr("HEARD_BY_NOBODY") if around.is_empty() else tr("VOICE_HEARD_BY") % UiParts.join_names(around)
	_plate.visible = zone != null


func _fit() -> void:
	custom_minimum_size.x = minf(_WIDTH, get_viewport_rect().size.x - 24.0)


func _on_line_added(line: ChatPanel.Line) -> void:
	if Office.me == null or (line.message != null and line.message.scope == ChatMessage.WHISPER and line.message.from == Office.me.id):
		return
	var panel := PanelContainer.new()
	panel.theme_type_variation = "DarkPanel"
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text := RichTextLabel.new()
	text.fit_content = true
	text.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if line.message != null:
		text.push_color(_color_of(line.message))
		text.push_bold()
		text.add_text(line.message.sender_name)
		if line.message.scope == ChatMessage.OFFICE:
			text.add_text(" " + ChatPanel.channel_title(line.message.channel))
		text.pop()
		text.pop()
		text.add_text("  " + _shorten(line.message.text))
	else:
		text.push_color(line.color)
		text.add_text(_shorten(line.text))
		text.pop()
	panel.add_child(text)
	_lines.add_child(panel)
	while _lines.get_child_count() > _LINES:
		var oldest := _lines.get_child(0)
		_lines.remove_child(oldest)
		oldest.queue_free()
	var tween := panel.create_tween()
	tween.tween_interval(_LINE_SECONDS)
	tween.tween_property(panel, "modulate:a", 0.0, 0.6)
	tween.tween_callback(panel.queue_free)


func _shorten(text: String) -> String:
	return text if text.length() <= 46 else text.left(45) + "…"


## The colour of their shirt, light enough to read.
func _color_of(message: ChatMessage) -> Color:
	var person: Person = Office.people.get(message.from)
	return Look.SHIRT_COLORS[person.look.shirt].lightened(0.35) if person != null else GameTheme.ACCENT


func _on_chat_received(message: ChatMessage) -> void:
	var key := _NEARBY
	if message.scope == ChatMessage.OFFICE:
		key = "#" + message.channel
	elif message.scope == ChatMessage.WHISPER:
		var other := message.to if message.from == Office.me.id else message.from
		if not _whispers.has(other):
			_whispers.append(other)
		key = "@%d" % other
	if not is_open() or key != _open:
		_unread[key] = _unread.get(key, 0) + 1
	_refresh_tabs()


func _on_person_left(person: Person) -> void:
	_whispers.erase(person.id)
	if is_open() and _open == "@%d" % person.id:
		show_chat(_NEARBY)
	_refresh_tabs()


func _refresh_tabs() -> void:
	UiParts.clear(_tabs)
	var area := HFlowContainer.new()
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.add_theme_constant_override("h_separation", 2)
	area.add_theme_constant_override("v_separation", 2)
	_tabs.add_child(area)
	_add_tab(area, _NEARBY, tr("CHAT_HERE"))
	for i in maxi(Office.text_channels.size(), 1):
		var channel := "" if i == 0 else Office.text_channels[i]
		_add_tab(area, "#" + channel, ChatPanel.channel_title(channel))
	for id in _whispers:
		if Office.people.has(id):
			_add_tab(area, "@%d" % id, Office.people[id].display_name)
	var close_button := UiParts.button("", preload("res://assets/ui/close.png"), close, "PlainButton")
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_tabs.add_child(close_button)


func _add_tab(area: Control, key: String, text: String) -> void:
	var unread: int = _unread.get(key, 0)
	var tab := UiParts.button(text + (" (%d)" % unread if unread > 0 else ""), null, func() -> void:
		show_chat(key)
		chat.focus_input(), "PlainButton")
	tab.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tab.custom_minimum_size = Vector2(0, 34)
	tab.add_theme_font_size_override("font_size", 14)
	tab.toggle_mode = true
	tab.set_pressed_no_signal(key == _open)
	area.add_child(tab)
