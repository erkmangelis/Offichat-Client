class_name ChatPanel
extends MarginContainer
## The log of one conversation, and a box that says who will read what is typed in it. Both interfaces have tabs or a
## list for the conversations, and tell this which one is open.

## Something new is in the log, whichever conversation it is from.
signal line_added(line: Line)
## Esc was pressed in the box, or Enter while it was empty.
signal left

const _TEXT_COLOR := Color("e8ebf2")
const _NOTE_COLOR := Color("98a2ba")
const _ERROR_COLOR := Color("ff9a94")
const _MAX_LINES := 300
## In the chat, next to what they wrote.
const _FACE_SIDE := 36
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
var _lines: Array[Line] = []
## Whether the old messages are being added.
var _is_filling := false

@onready var _log: RichTextLabel = %Log
@onready var _input: LineEdit = %Input


func _ready() -> void:
	_input.text_submitted.connect(_on_submitted)
	_input.gui_input.connect(_on_input_event)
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


## Before the box itself sees the key, because that would only stop the typing and keep the focus.
func _on_input_event(event: InputEvent) -> void:
	if event.is_action_pressed("leave_chat"):
		_input.accept_event()
		_input.release_focus()
		left.emit()


func focus_input() -> void:
	_input.grab_focus()


## Shows only this conversation from now on, and writes to it.
func show_only(scope: String, channel := "", person: Person = null) -> void:
	_channel = channel
	_scope = scope
	_whisper_to = person
	_redraw()


## What the empty box says. "" is for the usual.
func set_hint(text: String) -> void:
	_input.placeholder_text = text if text != "" else "CHAT_PLACEHOLDER"


static func channel_title(channel: String) -> String:
	if channel == "" and not Office.text_channels.is_empty():
		channel = Office.text_channels[0]
	return "#" + channel if channel != "" else String(TranslationServer.translate("SCOPE_OFFICE"))


func _on_submitted(text: String) -> void:
	text = text.strip_edges()
	if text == "":
		_input.release_focus()
		left.emit()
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


func _on_hands_shown(hands: Array) -> void:
	var winners: PackedStringArray = []
	for hand: Dictionary in hands:
		if hand["outcome"] == "win" and Office.people.has(int(hand["id"])):
			winners.append(Office.people[int(hand["id"])].display_name)
	add_note(tr("CHAT_HANDS_DRAW") if winners.is_empty() else tr("CHAT_HANDS_WON") % ", ".join(winners))


func _show_history() -> void:
	_lines.clear()
	_is_filling = true
	add_note(tr("CHAT_WELCOME"))
	for message in Office.history:
		_add_message(message)
	_is_filling = false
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
	if not _is_filling:
		line_added.emit(line)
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
	if line.is_ours:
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
	_write_apart(title, message)


## The face, and next to it the name and the time above the text.
func _write_apart(title: String, message: ChatMessage) -> void:
	_log.push_table(2)
	_log.set_table_column_expand(0, false)
	_log.set_table_column_expand(1, true)
	_log.push_cell()
	_log.set_cell_padding(Rect2(0, 4, 12, 10))
	var sender: Person = Office.people.get(message.from)
	_log.add_image(Portrait.rounded(sender.look if sender != null else null), _FACE_SIDE, _FACE_SIDE)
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
	_log.push_color(_TEXT_COLOR)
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
