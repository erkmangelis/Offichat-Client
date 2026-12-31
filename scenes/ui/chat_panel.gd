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
const _WHISPER_COMMANDS: Array[String] = ["/w ", "/pm ", "/f "]

var _scope := ChatMessage.NEARBY
var _whisper_to: Person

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
	Office.error_received.connect(func(key: String) -> void: _add_note(tr(key), _ERROR_COLOR))
	Office.person_joined.connect(
		func(person: Person) -> void: _add_note(tr("CHAT_JOINED") % person.display_name))
	Office.call_missed.connect(
		func(person: Person) -> void: _add_note(tr("CHAT_CALL_MISSED") % person.display_name))
	Office.person_left.connect(_on_person_left)
	_show_history()


func _process(_delta: float) -> void:
	if Office.me != null:
		_listeners.text = _describe_listeners()


func _shortcut_input(event: InputEvent) -> void:
	if _input.has_focus() and event.is_action_pressed("leave_chat"):
		_input.release_focus()
		_set_scope(ChatMessage.NEARBY)
		get_viewport().set_input_as_handled()


func focus_input() -> void:
	_input.grab_focus()


func whisper_to(person: Person) -> void:
	_set_scope(ChatMessage.WHISPER, person)
	focus_input()


func _on_scope_pressed() -> void:
	_set_scope(ChatMessage.OFFICE if _scope == ChatMessage.NEARBY else ChatMessage.NEARBY)


func _set_scope(scope: String, person: Person = null) -> void:
	_scope = scope
	_whisper_to = person
	_refresh_scope()


func _refresh_scope() -> void:
	match _scope:
		ChatMessage.NEARBY:
			_scope_button.text = tr("SCOPE_NEARBY")
		ChatMessage.OFFICE:
			_scope_button.text = tr("SCOPE_OFFICE")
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
		_add_note(tr("CHAT_WHISPER_USAGE"), _ERROR_COLOR)
		return
	for count in range(words.size() - 1, 0, -1):
		var person := Office.find_person(" ".join(words.slice(0, count)))
		if person != null:
			_send(ChatMessage.WHISPER, " ".join(words.slice(count)), person)
			return
	_add_note(tr("CHAT_NOT_FOUND") % words[0], _ERROR_COLOR)


func _send(scope: String, text: String, person: Person) -> void:
	var fields := {"scope": scope, "text": text}
	if scope == ChatMessage.WHISPER:
		fields["to"] = person.id
	Net.send("chat", fields)


func _on_person_left(person: Person) -> void:
	_add_note(tr("CHAT_LEFT") % person.display_name)
	if _whisper_to == person:
		_set_scope(ChatMessage.NEARBY)


func _on_hands_shown(hands: Array) -> void:
	var winners: PackedStringArray = []
	for hand: Dictionary in hands:
		if hand["outcome"] == "win" and Office.people.has(int(hand["id"])):
			winners.append(Office.people[int(hand["id"])].display_name)
	_add_note(tr("CHAT_HANDS_DRAW") if winners.is_empty() else tr("CHAT_HANDS_WON") % ", ".join(winners))


func _show_history() -> void:
	_log.clear()
	_add_note(tr("CHAT_WELCOME"))
	for message in Office.history:
		_add_message(message)
	# After a reconnect everyone is a new object, so an old whisper target no longer counts.
	_set_scope(ChatMessage.NEARBY)


func _add_message(message: ChatMessage) -> void:
	var is_mine := Office.me != null and message.from == Office.me.id
	var title := tr("CHAT_ME") if is_mine else message.sender_name
	if message.scope == ChatMessage.WHISPER:
		if is_mine:
			var receiver: Person = Office.people.get(message.to)
			title = tr("CHAT_WHISPER_TO") % (receiver.display_name if receiver != null else "?")
		else:
			title = tr("CHAT_WHISPER_FROM") % message.sender_name
	elif message.scope == ChatMessage.OFFICE:
		title += " · " + tr("SCOPE_OFFICE")
	_add_line(title + ":  ", message.text, _SCOPE_COLORS[message.scope])


func _add_note(text: String, color := _NOTE_COLOR) -> void:
	_add_line("", text, color)


## add_text never reads BBCode, so nobody can format or fake a line by typing tags.
func _add_line(title: String, text: String, color: Color) -> void:
	if _log.get_paragraph_count() > _MAX_LINES:
		_log.remove_paragraph(0)
	_log.push_color(color)
	_log.push_bold()
	_log.add_text(title)
	_log.pop()
	_log.add_text(text)
	_log.pop()
	_log.newline()
