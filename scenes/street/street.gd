extends Control
## Where people are after signing in: in front of their offices. From here they walk into one, open their own, or find
## another. Comes back after they leave an office.

const _OFFICE_SCENE := "res://scenes/office/office.tscn"
const _AUTH_SCENE := "res://scenes/auth/auth_screen.tscn"
const _AUTH_SCREEN := preload("res://scenes/auth/auth_screen.gd")
const _REFRESH_SECONDS := 10.0
const _MARGIN := 18
const _NOTE_SECONDS := 7.0
const _ERROR_COLOR := Color("ff9a94")
## What people do here with an account that is not open any more has no use.
const _SIGNED_OUT: Array[String] = ["ENDED_SIGNED_OUT", "ENDED_VERSION"]

## Shown once when an office sends somebody back here.
static var farewell := ""
## The office to manage at once, or 0. For those who were inside.
static var to_manage := 0

var _header := HFlowContainer.new()
var _scroll := ScrollContainer.new()
var _holder := MarginContainer.new()
var _page: Control
var _back: Button
var _note_panel := PanelContainer.new()
var _note := UiParts.paragraph("")
var _note_left := 0.0
var _cover := ColorRect.new()
var _cover_text := UiParts.whole_label("")
var _code: LineEdit
var _connect: Button
var _face := Face.new(40.0)
var _refresh_in := _REFRESH_SECONDS
## The office that we are on the way into, or 0.
var _entering := 0
var _is_at_door := false
var _has_entered := false


func _ready() -> void:
	theme = GameTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	get_window().size_changed.connect(_arrange)
	_arrange()
	Office.entered.connect(func() -> void:
		_has_entered = true
		_go_in())
	Net.ended.connect(_on_ended)
	Net.connection_lost.connect(func() -> void:
		Net.close()
		_on_ended("ERROR_NO_SERVER"))
	Offices.street_changed.connect(func() -> void: _face.show_look(Offices.me_look))
	if Offices.me_look != null:
		_face.show_look(Offices.me_look)

	if farewell != "":
		say(farewell, farewell != "GOOGLE_CONNECTED")
	elif Settings.office != 0 and Offices.invitation == "":
		# The page was loaded again while we were inside.
		_is_at_door = true
		_enter(Settings.office)
		return
	farewell = ""
	if not await _refresh():
		return
	_offer_google()
	if Offices.invitation != "":
		_look_at_invitation(Offices.invitation)


func _exit_tree() -> void:
	ScreenFit.apply(get_window(), false)


func _process(delta: float) -> void:
	_note_left -= delta
	_note_panel.visible = _note_left > 0.0
	if _entering != 0:
		return
	_refresh_in -= delta
	if _refresh_in <= 0.0:
		_refresh()


func _build() -> void:
	var column := UiParts.column(0)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", GameTheme.frame(GameTheme.PANEL, 0, Vector2(_MARGIN, 10)))
	_header.add_theme_constant_override("h_separation", 10)
	_header.add_theme_constant_override("v_separation", 8)
	bar.add_child(_header)
	column.add_child(bar)
	var brand := UiParts.button("Offichat", null, show_street, "PlainButton")
	brand.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	brand.add_theme_font_override("font", preload("res://assets/fonts/jersey15.ttf"))
	brand.add_theme_font_size_override("font_size", 30)
	brand.add_theme_color_override("font_color", GameTheme.ACCENT)
	_header.add_child(brand)
	_back = UiParts.button("STREET_TITLE", preload("res://assets/ui/bring_back.png"), show_street)
	_back.hide()
	_header.add_child(_back)
	_header.add_child(UiParts.button("FIND_TITLE", preload("res://assets/ui/search.png"), _show_find))
	var join := UiParts.row(6)
	var field := UiParts.field("", tr("INVITE_CODE_HINT"), 200, _use_code)
	_code = field.get_child(-1)
	_code.custom_minimum_size = Vector2(190, 40)
	join.add_child(field)
	join.add_child(UiParts.button("INVITE_JOIN", null, _use_code))
	_header.add_child(join)
	var room := Control.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.add_child(room)
	var me := UiParts.row(8)
	_connect = UiParts.button("GOOGLE_CONNECT", preload("res://assets/ui/google.svg"), _connect_google, "PlainButton")
	_connect.add_theme_constant_override("icon_max_width", 18)
	_connect.hide()
	me.add_child(_connect)
	me.add_child(UiParts.button("SWITCH_LANGUAGE", null, _switch_language, "PlainButton"))
	me.add_child(UiParts.button("SIGN_OUT", null, _sign_out, "PlainButton"))
	me.add_child(_face)
	_header.add_child(me)

	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right", "top", "bottom"]:
		_holder.add_theme_constant_override("margin_" + side, _MARGIN)
	_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_holder)
	column.add_child(_scroll)

	_note_panel.add_child(_note)
	_note_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_note_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_note_panel.z_index = 20
	_note_panel.hide()
	var around := MarginContainer.new()
	around.mouse_filter = Control.MOUSE_FILTER_IGNORE
	around.add_theme_constant_override("margin_bottom", 24)
	around.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	around.add_child(_note_panel)
	add_child(around)
	_cover.color = get_theme_color("font_color", "Label")
	_cover.color = Color("1b202e")
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.z_index = 21
	_cover_text.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_cover_text.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cover_text.text = tr("WAIT_ENTERING")
	_cover.add_child(_cover_text)
	_cover.hide()
	add_child(_cover)


func _arrange() -> void:
	ScreenFit.apply(get_window())
	_note.custom_minimum_size.x = minf(480.0, get_viewport_rect().size.x - 80.0)
	_code.custom_minimum_size.x = 130.0 if ScreenFit.is_narrow(get_window()) else 190.0


func say(key: String, is_error := false) -> void:
	say_text(tr(key), is_error)


func say_text(text: String, is_error := false) -> void:
	_note.text = text
	_note.add_theme_color_override("font_color", _ERROR_COLOR if is_error else Color.WHITE)
	_note_left = _NOTE_SECONDS


## Returns whether the account is still open.
func _refresh() -> bool:
	_refresh_in = _REFRESH_SECONDS
	var asked := Offices.asked.filter(func(request: Offices.Asked) -> bool: return not request.is_declined)
	var error := await Offices.refresh()
	if not is_inside_tree():
		return false
	if error in _SIGNED_OUT:
		_back_to_sign_in(error)
		return false
	if error != "":
		say(error, true)
	for request: Offices.Asked in asked:
		if Offices.find(request.office) != null:
			say_text(tr("ASKED_LET_IN") % request.name)
			if _page is FindPage:
				(_page as FindPage).search_again()
	if _page == null and _entering == 0:
		if to_manage != 0:
			_show_manage(to_manage)
			to_manage = 0
		else:
			show_street()
	return true


func _show(page: Control) -> void:
	UiParts.clear(_holder)
	_page = page
	_back.visible = not page is StreetPage
	_holder.add_child(page)
	_scroll.scroll_vertical = 0


func show_street() -> void:
	if _entering != 0:
		return
	var page := StreetPage.new()
	page.enter_requested.connect(_walk_in)
	page.manage_requested.connect(_show_manage)
	page.create_requested.connect(func() -> void:
		if Offices.may_open > 0:
			_show_create()
		else:
			say("PLOT_NONE", true))
	_show(page)


func _show_create() -> void:
	var page := CreatePage.new()
	page.created.connect(func(id: int) -> void:
		Offices.invites_on_arrival = true
		_enter(id))
	_show(page)


func _show_find() -> void:
	if _entering != 0:
		return
	var page := FindPage.new()
	page.enter_requested.connect(_enter)
	_show(page)


func _show_manage(id: int) -> void:
	var page := ManagePage.new()
	page.office = id
	page.enter_requested.connect(_enter)
	page.edit_requested.connect(_show_editor)
	page.gone.connect(func() -> void:
		await _refresh()
		show_street())
	_show(page)


func _show_editor(id: int) -> void:
	var editor := OfficeEditor.new()
	editor.office = id
	editor.z_index = 19
	editor.closed.connect(editor.queue_free)
	editor.saved.connect(_enter.bind(id))
	add_child(editor)


## Our character walks to the door while the connection opens.
func _walk_in(id: int) -> void:
	if _entering != 0:
		return
	var front := (_page as StreetPage).front_of(id) if _page is StreetPage else null
	if front == null or Offices.me_look == null:
		_enter(id)
		return
	_is_at_door = false
	for info in Offices.street:
		var other := (_page as StreetPage).front_of(info.id)
		if other != null and other != front:
			other.show_me(null, "")
	front.arrived.connect(func() -> void:
		_is_at_door = true
		_go_in(), CONNECT_ONE_SHOT)
	_open(id)
	front.walk_in(Offices.me_look, Offices.me_name)


func _enter(id: int) -> void:
	_is_at_door = true
	_cover.show()
	_open(id)


func _open(id: int) -> void:
	_entering = id
	_has_entered = false
	Net.open(id)


func _go_in() -> void:
	if not _has_entered or not _is_at_door:
		return
	Settings.office = _entering
	get_tree().change_scene_to_file(_OFFICE_SCENE)


func _on_ended(reason: String) -> void:
	if reason in _SIGNED_OUT:
		_back_to_sign_in(reason)
		return
	_entering = 0
	_is_at_door = false
	Settings.office = 0
	Office.leave()
	_cover.hide()
	Offices.invites_on_arrival = false
	# The character may be halfway into the door.
	show_street()
	say(reason, true)
	_refresh()


func _use_code() -> void:
	var code := Offices.clean_code(_code.text)
	if code != "":
		_look_at_invitation(code)


func _look_at_invitation(code: String) -> void:
	var answer := await Offices.look_at_invitation(code)
	if not is_inside_tree() or _entering != 0:
		return
	if answer.has("code") and not answer.has("officeId"):
		Offices.forget_invitation()
		say(Session.error_key(answer["code"]), true)
		return
	_code.text = ""
	var id := int(answer["officeId"])
	if Offices.find(id) != null:
		Offices.forget_invitation()
		_enter(id)
		return
	var dialog := CenterDialog.new(answer["name"])
	dialog.z_index = 10
	dialog.body.add_child(UiParts.paragraph(tr("INVITED_BY") % answer["invitedBy"]))
	if answer.get("topic", "") != "":
		dialog.body.add_child(UiParts.paragraph(answer["topic"], "MutedLabel"))
	var picture := MapPicture.new()
	picture.custom_minimum_size.y = 220.0
	dialog.body.add_child(picture)
	dialog.body.add_child(UiParts.paragraph(
		tr("INVITED_AS") % OfficeInfo.Role.from_message(answer["role"]).title(), "MutedLabel"))
	var row := UiParts.row(10)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(UiParts.button("NOT_NOW", null, dialog.close))
	row.add_child(UiParts.button("OFFICE_GO_IN", preload("res://assets/ui/door.png"), func() -> void:
		dialog.close()
		_accept(code), "AccentButton"))
	dialog.body.add_child(row)
	dialog.closed.connect(Offices.forget_invitation)
	add_child(dialog)
	var map := await Offices.map_of(id, int(answer.get("layoutVersion", 1)), code)
	if is_instance_valid(picture):
		picture.show_map(map)


func _accept(code: String) -> void:
	var answer := await Offices.accept_invitation(code)
	if answer.has("code"):
		say(Session.error_key(answer["code"]), true)
	else:
		_enter(int(answer["office"]))


## For those who sign in with a password and would like to use Google as well.
func _offer_google() -> void:
	await Offices.look_for_services()
	if Offices.has_google and is_inside_tree():
		var is_connected := await Offices.is_google_connected()
		if is_inside_tree():
			_connect.visible = not is_connected


func _connect_google() -> void:
	if not Offices.open_google(true):
		return
	var dialog := CenterDialog.new(tr("GOOGLE_CONNECT"))
	dialog.z_index = 10
	var field := UiParts.field("GOOGLE_CODE", "", 64)
	var code: LineEdit = field.get_child(-1)
	dialog.body.add_child(field)
	dialog.body.add_child(UiParts.button("GOOGLE_CONNECT", null, func() -> void:
		var error := await Offices.connect_google(code.text.strip_edges())
		if not is_inside_tree():
			return
		if error == "":
			dialog.close()
			_connect.hide()
			say("GOOGLE_CONNECTED")
		else:
			say(error, true), "AccentButton"))
	add_child(dialog)


func _switch_language() -> void:
	Settings.toggle_language()
	# Most of what is here was translated when it was made.
	_code.placeholder_text = tr("INVITE_CODE_HINT")
	_cover_text.text = tr("WAIT_ENTERING")
	show_street()


func _sign_out() -> void:
	Session.sign_out()
	_back_to_sign_in("")


func _back_to_sign_in(reason: String) -> void:
	if reason == "ENDED_SIGNED_OUT":
		Settings.token = ""
	Settings.office = 0
	_AUTH_SCREEN.farewell = reason
	Office.leave()
	Offices.forget()
	get_tree().change_scene_to_file(_AUTH_SCENE)
