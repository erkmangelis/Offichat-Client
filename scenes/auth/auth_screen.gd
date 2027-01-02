extends Control
## Signing in and creating an account, with a name and a password or with Google. Then we are on the street. Whoever
## comes with an invitation sees what it is for.

const _STREET_SCENE := "res://scenes/street/street.tscn"
const _STREET := preload("res://scenes/street/street.gd")
const _ERROR_COLOR := Color("ff9a94")
## The form's part of the window.
const _SIDE_WIDTH := 480.0
const _NARROW_ENTRANCE := 0.3
const _INFO_COLOR := Color("b3bcd1")

## Shown once when something sends someone back here.
static var farewell := ""

var _is_registering := false
var _google := Button.new()
var _or := UiParts.row(12)
## For the code from the browser, in the apps.
var _google_code := UiParts.row(8)

@onready var _username: LineEdit = %Username
@onready var _display_name: LineEdit = %DisplayName
@onready var _password: LineEdit = %Password
@onready var _submit: Button = %Submit
@onready var _status: Label = %Status
@onready var _switch: Button = %Switch
@onready var _view_game: Button = %ViewGame
@onready var _view_quick: Button = %ViewQuick


func _ready() -> void:
	_submit.pressed.connect(_on_submit)
	_password.text_submitted.connect(_on_submit.unbind(1))
	# Deferred, because a field closes the phone keyboard right after this signal.
	_username.text_submitted.connect(_password.grab_focus.unbind(1), CONNECT_DEFERRED)
	_switch.pressed.connect(_on_switch)
	(%Language as Button).pressed.connect(Settings.toggle_language)
	_view_game.pressed.connect(_choose_view.bind("game"))
	_view_quick.pressed.connect(_choose_view.bind("quick"))
	_choose_view(Settings.view)
	get_window().size_changed.connect(_arrange)
	_arrange()
	_build_google()
	Offices.services_changed.connect(_refresh_google)
	_refresh_google()

	_username.grab_focus()
	if farewell != "":
		_show_error(farewell)
		farewell = ""
	elif Offices.google_code != "":
		_come_back_from_google()
		return
	elif Session.is_signed_in():
		# Not while this scene is still being added.
		_enter.call_deferred()
		return
	Offices.look_for_services()
	if Offices.invitation != "":
		_show_invitation()


func _exit_tree() -> void:
	ScreenFit.apply(get_window(), false)


## The entrance is next to the form, or above it on a phone.
func _arrange() -> void:
	ScreenFit.apply(get_window())
	var whole := get_viewport_rect().size
	var narrow := whole.x < whole.y
	var entrance: Control = %Entrance
	var side: Control = %Side
	side.position = Vector2(0, whole.y * _NARROW_ENTRANCE) if narrow else Vector2.ZERO
	side.size = whole - side.position if narrow else Vector2(_SIDE_WIDTH, whole.y)
	entrance.position = Vector2.ZERO if narrow else Vector2(_SIDE_WIDTH, 0)
	entrance.size = Vector2(whole.x, side.position.y) if narrow else whole - entrance.position


func _choose_view(view: String) -> void:
	Settings.view = view
	_view_game.set_pressed_no_signal(view == "game")
	_view_quick.set_pressed_no_signal(view == "quick")
	(%ViewHint as Label).text = "VIEW_%s_HINT" % view.to_upper()


func _on_switch() -> void:
	_is_registering = not _is_registering
	_display_name.visible = _is_registering
	_submit.text = "REGISTER" if _is_registering else "ENTER_OFFICE"
	_switch.text = "GO_TO_SIGN_IN" if _is_registering else "GO_TO_REGISTER"
	_status.text = ""


func _on_submit() -> void:
	if _submit.disabled:
		return
	var username := _username.text.strip_edges()
	if username == "" or _password.text == "":
		_show_error("ERROR_FILL_IN")
		return

	_set_busy("WAIT_SIGNING_IN")
	var error: String
	if _is_registering:
		error = await Session.register(username, _password.text, _display_name.text)
	else:
		error = await Session.sign_in(username, _password.text)

	if error == "":
		_enter()
	else:
		_show_error(error)


func _enter() -> void:
	get_tree().change_scene_to_file(_STREET_SCENE)


func _show_invitation() -> void:
	var answer := await Offices.look_at_invitation(Offices.invitation)
	if not is_inside_tree():
		return
	if not answer.has("officeId"):
		_show_error(Session.error_key(str(answer.get("code", "unknown"))))
		if answer.get("code") != "no_server":
			Offices.forget_invitation()
		return
	var title: Label = %Title
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.text = answer["name"]
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var about: Label = %Tagline
	about.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.text = "%s. %s" % [
		tr("INVITED_BY") % answer["invitedBy"],
		tr("INVITED_AS") % OfficeInfo.Role.from_message(answer["role"]).title()]
	(%Entrance as EntranceView).show_sign(answer["name"])


func _build_google() -> void:
	_google.text = "GOOGLE_CONTINUE"
	_google.icon = preload("res://assets/ui/google.svg")
	_google.add_theme_constant_override("icon_max_width", 20)
	_google.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_google.custom_minimum_size.y = 46.0
	# As Google wants it to look.
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("f2f2f2") if state != "normal" else Color.WHITE
		box.set_corner_radius_all(8)
		box.set_content_margin_all(10)
		box.draw_center = state != "focus"
		_google.add_theme_stylebox_override(state, box)
	for color: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		_google.add_theme_color_override(color, Color("1f1f1f"))
	_google.pressed.connect(func() -> void:
		if Offices.open_google(false):
			_google_code.show()
		else:
			_set_busy("WAIT_SIGNING_IN"))
	for i in 2:
		var line := HSeparator.new()
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_or.add_child(line)
	var text := Label.new()
	text.text = "GOOGLE_OR"
	text.theme_type_variation = "MutedLabel"
	_or.add_child(text)
	_or.move_child(text, 1)
	var field := UiParts.field("", tr("GOOGLE_CODE"), 64)
	var code: LineEdit = field.get_child(-1)
	code.text_submitted.connect(func(_text: String) -> void: _finish_google(code.text))
	_google_code.add_child(field)
	_google_code.add_child(UiParts.button("SIGN_IN", null, func() -> void: _finish_google(code.text)))
	_google_code.hide()
	var form := _username.get_parent()
	for part: Control in [_google, _google_code, _or]:
		form.add_child(part)
		form.move_child(part, _username.get_index())


func _refresh_google() -> void:
	_google.visible = Offices.has_google
	_or.visible = Offices.has_google


func _come_back_from_google() -> void:
	var code := Offices.google_code
	Offices.google_code = ""
	var connects := Settings.connects_google and Session.is_signed_in()
	Settings.connects_google = false
	if connects:
		var error := await Offices.connect_google(code) if code != "failed" else "ERROR_GOOGLE_FAILED"
		_STREET.farewell = error if error != "" else "GOOGLE_CONNECTED"
		_enter.call_deferred()
		return
	Offices.look_for_services()
	if Offices.invitation != "":
		_show_invitation()
	if code == "failed":
		_show_error("ERROR_GOOGLE_FAILED")
	else:
		_finish_google(code)


func _finish_google(code: String) -> void:
	_set_busy("WAIT_SIGNING_IN")
	var error := await Session.finish_google(code.strip_edges())
	if not is_inside_tree():
		return
	if error == "":
		_enter()
	else:
		_show_error(error)


func _set_busy(message: String) -> void:
	_submit.disabled = true
	_status.text = message
	_status.modulate = _INFO_COLOR


func _show_error(message: String) -> void:
	_submit.disabled = false
	_status.text = message
	_status.modulate = _ERROR_COLOR
