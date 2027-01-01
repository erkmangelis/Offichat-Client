extends Control
## Signing in and creating an account. Opens the office once the server lets us in.

const _OFFICE_SCENE := "res://scenes/office/office.tscn"
const _ERROR_COLOR := Color("ff9a94")
## The form's part of the window.
const _SIDE_WIDTH := 480.0
const _NARROW_ENTRANCE := 0.3
const _INFO_COLOR := Color("b3bcd1")

## Shown once when the office sends someone back here.
static var farewell := ""

var _is_registering := false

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
	Office.entered.connect(_on_entered)
	Net.ended.connect(_on_ended)
	Net.connection_lost.connect(_on_connection_lost)

	_username.grab_focus()
	if farewell != "":
		_show_error(farewell)
		farewell = ""
	elif Session.is_signed_in():
		_enter()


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
	_set_busy("WAIT_ENTERING")
	Net.open()


func _on_entered() -> void:
	get_tree().change_scene_to_file(_OFFICE_SCENE)


func _on_ended(reason: String) -> void:
	if reason == "ENDED_SIGNED_OUT":
		Settings.token = ""
	_show_error(reason)


func _on_connection_lost() -> void:
	# In here the person can retry, so don't keep trying behind their back.
	Net.close()
	_show_error("ERROR_NO_SERVER")


func _set_busy(message: String) -> void:
	_submit.disabled = true
	_status.text = message
	_status.modulate = _INFO_COLOR


func _show_error(message: String) -> void:
	_submit.disabled = false
	_status.text = message
	_status.modulate = _ERROR_COLOR
