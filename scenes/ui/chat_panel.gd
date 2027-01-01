class_name ChatPanel
extends PanelContainer
## The chat log, and a box that always shows who will read what is typed in it.

const _SCOPE_COLORS: Dictionary[String, Color] = {
	ChatMessage.NEARBY: Color("e8ebf2"),
	ChatMessage.OFFICE: Color("8fc1ff"),
	ChatMessage.WHISPER: Color("f0a6dc"),
}
const _NOTE_COLOR := Color("98a2ba")
const _ERROR_COLOR := Color("ff9a94")
const _MAX_LINES := 300
const _NAME_COLOR := Color("f2c063")
const _TIME_COLOR := Color("8f9ab3")
const _WHISPER_COMMANDS: Array[String] = ["/w ", "/pm ", "/f "]


## A line in the log: a message, or only a text.
class Line:
	extends RefCounted
	var message: ChatMessage
	var text: String
	var color: Color
	## Whether it is about what we did ourselves, so that it is shown in every conversation.
	var is_ours := false


var _scope := ChatMessage.NEARBY
var _whisper_to: Person
## The text channel that we write to. "" is the first one.
var _channel := ""
## In the quick interface the log has one conversation at a time, and there is no button for the scope.
var _is_single := false
var _lines: Array[Line] = []

@onready var _log: RichTextLabel = %Log
@onready var _listeners: Label = %Listeners
@onready var _scope_button: Button = %Scope
@onready var _input: LineEdit = %Input


func _ready() -> void:
	_scope_button.pressed.connect(_on_scope_pressed)
	_input.text_submitted.connect(_on_submitted)
	Office.entered.connect(_show_history)
	Office.chat_received.connect(_add_message)
	Hands.shown.connect(_on_hands_shown)
	Office.error_received.connect(func(key: String) -> void: add_note(tr(key), _ERROR_COLOR))
	Office.person_joined.connect(
		func(person: Person) -> void:
			add_note(tr("CHAT_BACK" if person.is_back else "CHAT_JOINED") % person.display_name))
	Office.call_missed.connect(
		func(person: Person) -> void: add_note(tr("CHAT_CALL_MISSED") % person.display_name))
	Office.person_left.connect(_on_person_left)
	_show_history()


func _process(_delta: float) -> void:
	if Office.me != null:
		_listeners.text = _describe_listeners()


func _shortcut_input(event: InputEvent) -> void:
	if _input.has_focus() and event.is_action_pressed("leave_chat"):
		_input.release_focus()
		if not _is_single:
			_set_scope(ChatMessage.NEARBY)
		get_viewport().set_input_as_handled()


func focus_input() -> void:
	_input.grab_focus()


## Shows only this conversation from now on, and writes to it.
func show_only(scope: String, channel := "", person: Person = null) -> void:
	_is_single = true
	_scope_button.hide()
	_listeners.hide()
	_channel = channel
	_set_scope(scope, person)
	_redraw()


## Everything in one log again.
func show_all() -> void:
	_is_single = false
	_scope_button.show()
	_listeners.show()
	set_hint("")
	_channel = ""
	_set_scope(ChatMessage.NEARBY)
	_redraw()


## What the empty box says. "" is for the usual.
func set_hint(text: String) -> void:
	_input.placeholder_text = text if text != "" else "CHAT_PLACEHOLDER"


func whisper_to(person: Person) -> void:
	_set_scope(ChatMessage.WHISPER, person)
	focus_input()


func _on_scope_pressed() -> void:
	# Nearby first, and then the text channels one after the other.
	if _scope != ChatMessage.OFFICE:
		_channel = ""
		_set_scope(ChatMessage.OFFICE)
		return
	var next := maxi(Office.text_channels.find(_channel), 0) + 1
	if next < Office.text_channels.size():
		_channel = Office.text_channels[next]
		_set_scope(ChatMessage.OFFICE)
	else:
		_set_scope(ChatMessage.NEARBY)


static func channel_title(channel: String) -> String:
	if channel == "" and not Office.text_channels.is_empty():
		channel = Office.text_channels[0]
	return "#" + channel if channel != "" else String(TranslationServer.translate("SCOPE_OFFICE"))


func _set_scope(scope: String, person: Person = null) -> void:
	_scope = scope
	_whisper_to = person
	_refresh_scope()


func _refresh_scope() -> void:
	match _scope:
		ChatMessage.NEARBY:
			_scope_button.text = tr("SCOPE_NEARBY")
		ChatMessage.OFFICE:
			_scope_button.text = channel_title(_channel)
		ChatMessage.WHISPER:
			_scope_button.text = tr("SCOPE_WHISPER") % _whisper_to.display_name.left(12)
	_scope_button.add_theme_color_override("font_color", _SCOPE_COLORS[_scope])


func _describe_listeners() -> String:
	match _scope:
		ChatMessage.OFFICE:
			return tr("HEARD_BY_ALL")
		ChatMessage.WHISPER:
			return tr("HEARD_BY_ONE") % _whisper_to.display_name
	var names := PackedStringArray()
	for person in Office.listeners():
		names.append(person.display_name)
	return tr("HEARD_BY_NOBODY") if names.is_empty() else tr("HEARD_BY") % ", ".join(names)


func _on_submitted(text: String) -> void:
	text = text.strip_edges()
	if text == "":
		_input.release_focus()
		return
	_input.clear()

	for command in _WHISPER_COMMANDS:
		if text.begins_with(command):
			_send_whisper_command(text.trim_prefix(command).strip_edges())
			return
	_send(_scope, text, _whisper_to)


## "name message". Names may contain spaces, so try the longest name first.
func _send_whisper_command(text: String) -> void:
	var words := text.split(" ", false)
	if words.size() < 2:
		add_note(tr("CHAT_WHISPER_USAGE"), _ERROR_COLOR)
		return
	for count in range(words.size() - 1, 0, -1):
		var person := Office.find_person(" ".join(words.slice(0, count)))
		if person != null:
			_send(ChatMessage.WHISPER, " ".join(words.slice(count)), person)
			return
	add_note(tr("CHAT_NOT_FOUND") % words[0], _ERROR_COLOR)


func _send(scope: String, text: String, person: Person) -> void:
	var fields := {"scope": scope, "text": text}
	if scope == ChatMessage.WHISPER:
		fields["to"] = person.id
	elif scope == ChatMessage.OFFICE and _channel != "":
		fields["channel"] = _channel
	Net.send("chat", fields)


func _on_person_left(person: Person) -> void:
	add_note(tr("CHAT_LOST" if person.is_lost else "CHAT_LEFT") % person.display_name)
	if _whisper_to == person and not _is_single:
		_set_scope(ChatMessage.NEARBY)


func _on_hands_shown(hands: Array) -> void:
	var winners: PackedStringArray = []
	for hand: Dictionary in hands:
		if hand["outcome"] == "win" and Office.people.has(int(hand["id"])):
			winners.append(Office.people[int(hand["id"])].display_name)
	add_note(tr("CHAT_HANDS_DRAW") if winners.is_empty() else tr("CHAT_HANDS_WON") % ", ".join(winners))


func _show_history() -> void:
	_lines.clear()
	add_note(tr("CHAT_WELCOME"))
	for message in Office.history:
		_add_message(message)
	# After a reconnect everyone is a new object, so an old whisper target no longer counts.
	if _is_single:
		_refresh_scope()
	else:
		_channel = ""
		_set_scope(ChatMessage.NEARBY)
	_redraw()


func _add_message(message: ChatMessage) -> void:
	var line := Line.new()
	line.message = message
	_add(line)


func add_note(text: String, color := _NOTE_COLOR) -> void:
	var line := Line.new()
	line.text = text
	line.color = color
	line.is_ours = color == _ERROR_COLOR
	_add(line)


func _add(line: Line) -> void:
	_lines.append(line)
	if _lines.size() > _MAX_LINES:
		_lines.pop_front()
	if not _belongs_here(line):
		return
	# Single messages take up several paragraphs.
	while _log.get_paragraph_count() > _MAX_LINES:
		_log.remove_paragraph(0)
	_draw_line(line)


func _redraw() -> void:
	_log.clear()
	for line in _lines:
		if _belongs_here(line):
			_draw_line(line)


## Whether the line is part of the conversation that we look at.
func _belongs_here(line: Line) -> bool:
	if not _is_single or line.is_ours:
		return true
	if line.message == null:
		return _scope == ChatMessage.OFFICE and _channel == ""
	return line.message.is_in(_scope, _channel, _whisper_to.id if _whisper_to != null else 0)


func _draw_line(line: Line) -> void:
	if line.message == null:
		_write("", line.text, line.color)
		return
	var message := line.message
	var is_mine := Office.me != null and message.from == Office.me.id
	var title := tr("CHAT_ME") if is_mine else message.sender_name
	if _is_single:
		_write_apart(title, message)
		return
	if message.scope == ChatMessage.WHISPER:
		if is_mine:
			var receiver: Person = Office.people.get(message.to)
			title = tr("CHAT_WHISPER_TO") % (receiver.display_name if receiver != null else "?")
		else:
			title = tr("CHAT_WHISPER_FROM") % message.sender_name
	elif message.scope == ChatMessage.OFFICE:
		title += " · " + channel_title(message.channel)
	_write(title + ":  ", message.text, _SCOPE_COLORS[message.scope])


## The face, and next to it the name and the time above the text.
func _write_apart(title: String, message: ChatMessage) -> void:
	_log.push_table(2)
	_log.set_table_column_expand(0, false)
	_log.set_table_column_expand(1, true)
	_log.push_cell()
	_log.set_cell_padding(Rect2(0, 4, 12, 10))
	var sender: Person = Office.people.get(message.from)
	_log.add_image(FacePicture.of(sender.look if sender != null else null))
	_log.pop()
	_log.push_cell()
	_log.set_cell_padding(Rect2(0, 0, 0, 10))
	_log.push_color(_NAME_COLOR)
	_log.push_bold()
	_log.add_text(title)
	_log.pop()
	_log.pop()
	_log.push_color(_TIME_COLOR)
	_log.push_font_size(12)
	_log.add_text("   " + message.time)
	_log.pop()
	_log.pop()
	_log.newline()
	_log.push_color(_SCOPE_COLORS[ChatMessage.NEARBY])
	_log.add_text(message.text)
	_log.pop()
	_log.pop()
	_log.pop()
	_log.newline()


## add_text never reads BBCode, so nobody can format or fake a line by typing tags.
func _write(title: String, text: String, color: Color) -> void:
	_log.push_color(color)
	_log.push_bold()
	_log.add_text(title)
	_log.pop()
	_log.add_text(text)
	_log.pop()
	_log.newline()
