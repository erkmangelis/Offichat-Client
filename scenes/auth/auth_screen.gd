extends Control
## Signing in and creating an account. Opens the office once the server lets us in.

const _OFFICE_SCENE := "res://scenes/office/office.tscn"
const _ERROR_COLOR := Color("ff9a94")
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


func _ready() -> void:
	_submit.pressed.connect(_on_submit)
	_password.text_submitted.connect(_on_submit.unbind(1))
	# Deferred, because a field closes the phone keyboard right after this signal.
	_username.text_submitted.connect(_password.grab_focus.unbind(1), CONNECT_DEFERRED)
	_switch.pressed.connect(_on_switch)
	(%Language as Button).pressed.connect(Settings.toggle_language)
	Office.entered.connect(_on_entered)
	Net.ended.connect(_on_ended)
	Net.connection_lost.connect(_on_connection_lost)

	_username.grab_focus()
	if farewell != "":
		_show_error(farewell)
		farewell = ""
	elif Session.is_signed_in():
		_enter()


func _on_switch() -> void:
	_is_registering = not _is_registering
	_display_name.visible = _is_registering
	_submit.text = "REGISTER" if _is_registering else "SIGN_IN"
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
