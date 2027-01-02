class_name ManagePage
extends VBoxContainer
## The people of an office, who wants to join it, the roles, the invitations, and the office itself. Everyone only
## finds here what they may do; the server checks it again.

signal enter_requested(id: int)
signal edit_requested(id: int)
## We don't belong to it any more, or it is closed.
signal gone

const _TABS: Array[String] = ["people", "requests", "roles", "desks", "pet", "invitations", "office"]
const _ERROR_COLOR := Color("ff9a94")
const _RED_TEXT := Color("ffb3b1")

var office: int
## The tab to begin with.
var tab := "people"
## Not inside the office that it is about.
var offers_way_in := true

var _info: OfficeInfo
var _roles: Array[OfficeInfo.Role] = []
var _data := {}
var _title := UiParts.label("", "BrandLabel")
var _edit: Button
var _tabs := HFlowContainer.new()
var _status := UiParts.paragraph("")
var _rows := UiParts.column(8)
var _desks: DesksTab


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)
	var head := UiParts.row(10)
	# Inside an office the dialog has its name already.
	_title.self_modulate.a = 1.0 if offers_way_in else 0.0
	head.add_child(_title)
	_edit = UiParts.button("OFFICE_EDIT", preload("res://assets/ui/edit.png"), func() -> void: edit_requested.emit(office))
	_edit.hide()
	head.add_child(_edit)
	if offers_way_in:
		head.add_child(UiParts.button("OFFICE_GO_IN", preload("res://assets/ui/door.png"),
			func() -> void: enter_requested.emit(office), "AccentButton"))
	add_child(head)
	_tabs.add_theme_constant_override("h_separation", 6)
	_tabs.add_theme_constant_override("v_separation", 6)
	add_child(_tabs)
	_status.hide()
	add_child(_status)
	add_child(_rows)
	Office.requests_changed.connect(_on_requests_changed)
	reload()


func reload() -> void:
	var answer := await Offices.manage(office)
	if not is_inside_tree():
		return
	if answer.has("code"):
		_say(tr(Session.error_key(answer["code"])), true)
		if answer["code"] in ["office_not_found", "not_allowed"]:
			gone.emit()
		return
	read(answer)


func read(answer: Dictionary) -> void:
	_data = answer
	_info = OfficeInfo.from_message(answer["office"])
	_roles.clear()
	for data: Dictionary in answer["roles"]:
		_roles.append(OfficeInfo.Role.from_message(data))
	# New roles come last, but guests have the least to say.
	_roles.sort_custom(func(a: OfficeInfo.Role, b: OfficeInfo.Role) -> bool: return _rank(a) < _rank(b))
	_refresh()


func _rank(role: OfficeInfo.Role) -> int:
	return ["owner", "admin", "member", "custom", "guest"].find(role.kind) * 100000 + role.id


func _may_see(name_: String) -> bool:
	match name_:
		"requests":
			return _info.role.may("answerRequests")
		"roles":
			return _info.role.may("changeRoles")
		"desks":
			return _info.role.may("editOffice") and _data.has("desks")
		"pet":
			return _info.role.may("editOffice")
		"invitations":
			return _info.role.may("invite")
	return true


func _refresh() -> void:
	_title.text = _info.name
	_edit.visible = _info.role.may("editOffice")
	if not _may_see(tab):
		tab = "people"
	UiParts.clear(_tabs)
	for id in _TABS:
		if not _may_see(id):
			continue
		var button := UiParts.button(
			tr("MANAGE_" + id.to_upper()), null, _open.bind(id), "PrimaryButton" if id == tab else "")
		if id == "requests" and not (_data["requests"] as Array).is_empty():
			button.text += "  (%d)" % _data["requests"].size()
		_tabs.add_child(button)
	UiParts.clear(_rows)
	match tab:
		"people":
			_show_people()
		"requests":
			_show_requests()
		"roles":
			_show_roles()
		"desks":
			_show_desks()
		"pet":
			_show_pet()
		"invitations":
			_show_invitations()
		"office":
			_show_office()


func _open(id: String) -> void:
	tab = id
	_status.hide()
	_refresh()


func _say(text: String, is_error := false) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", _ERROR_COLOR if is_error else Color("9fe0b4"))
	_status.visible = text != ""


## Does something at the server and shows how it is afterwards. Returns the answer.
func _do(method: HTTPClient.Method, path: String, body: Variant = null, done := "") -> Dictionary:
	_say("")
	var answer := await Offices.change(office, method, path, body)
	if not is_inside_tree():
		return answer
	if answer.has("code"):
		_say(tr(Session.error_key(answer["code"])), true)
	elif done != "":
		_say(done)
	await reload()
	return answer


func _ask(text: String, about: String, action: String, on_yes: Callable) -> void:
	var dialog := CenterDialog.confirm(text, about, action, on_yes)
	dialog.top_level = true
	dialog.z_index = 30
	add_child(dialog)


func _add_row(parts: Array[Control]) -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "InsetPanel"
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 6)
	for part in parts:
		row.add_child(part)
	panel.add_child(row)
	_rows.add_child(panel)


func _person(face_of: Look, title: String, about: String) -> Control:
	var row := UiParts.row(12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size.x = 220.0
	var face := Face.new(44.0)
	face.show_look(face_of)
	row.add_child(face)
	row.add_child(_texts(title, about))
	return row


func _texts(title: String, about: String) -> Control:
	var texts := UiParts.column(-2)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(UiParts.label(title))
	if about != "":
		texts.add_child(UiParts.paragraph(about, "MutedLabel"))
	return texts


func _red(text: String, on_press: Callable) -> Button:
	var button := UiParts.button(text, null, on_press, "PlainButton")
	button.add_theme_color_override("font_color", _RED_TEXT)
	return button


func _role_of(id: int) -> OfficeInfo.Role:
	for role in _roles:
		if role.id == id:
			return role
	return _roles[-1]


func _show_people() -> void:
	for member: Dictionary in _data["members"]:
		var person: Dictionary = member["person"]
		var who := int(person["id"])
		var role := _role_of(int(member["roleId"]))
		var is_me := who == _my_id()
		var title: String = tr("ROSTER_YOU") % person["displayName"] if is_me else person["displayName"]
		var parts: Array[Control] = [_person(Look.from_message(person["appearance"]), title, person["jobTitle"])]
		var choices := _roles.filter(_info.role.is_above)
		if not is_me and _info.role.may("changeRoles") and _info.role.is_above(role):
			var button := OptionButton.new()
			button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			button.focus_mode = Control.FOCUS_NONE
			for choice: OfficeInfo.Role in choices:
				button.add_item(choice.title())
				if choice.id == role.id:
					button.select(button.item_count - 1)
			button.item_selected.connect(func(index: int) -> void:
				_do(HTTPClient.METHOD_PUT, "/members/%d" % who, {"roleId": choices[index].id}))
			parts.append(button)
		else:
			var text := UiParts.whole_label(role.title(), "MutedLabel")
			text.custom_minimum_size.y = 40.0
			text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			parts.append(text)
		if not is_me and _info.role.may("moderate") and _info.role.is_above(role) and (
				_info.is_owner() or not role.may("moderate")):
			parts.append(_red("MANAGE_REMOVE", _ask.bind(
				tr("REMOVE_TITLE") % person["displayName"], tr("REMOVE_ABOUT"), "MANAGE_REMOVE",
				func() -> void: _do(HTTPClient.METHOD_DELETE, "/members/%d" % who))))
		_add_row(parts)


func _my_id() -> int:
	return Offices.my_id()


func _show_requests() -> void:
	for request in JoinRequest.list_from(_data["requests"]):
		_add_row([
			_person(request.look, request.name, request.note),
			UiParts.button("KNOCK_ALLOW", preload("res://assets/ui/door.png"), func() -> void:
				_do(HTTPClient.METHOD_POST, "/requests/%d" % request.id, {"accept": true}), "AccentButton"),
			UiParts.button("MANAGE_DECLINE", null, func() -> void:
				_do(HTTPClient.METHOD_POST, "/requests/%d" % request.id, {"accept": false}))])
	if (_data["requests"] as Array).is_empty():
		_rows.add_child(UiParts.paragraph(tr("MANAGE_NO_REQUESTS"), "MutedLabel"))


func _show_roles() -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "InsetPanel"
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid := GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	grid.columns = _roles.size() + 1
	grid.add_child(UiParts.label(tr("ROLES_MAY"), "MutedLabel"))
	for role in _roles:
		if role.kind == "custom" and _info.role.is_above(role):
			var button := UiParts.button(role.title(), null, _edit_role.bind(role), "PlainButton")
			button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			button.tooltip_text = "ROLE_CHANGE"
			grid.add_child(button)
		else:
			var head := UiParts.whole_label(role.title())
			head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			grid.add_child(head)
	for right in OfficeInfo.Role.RIGHTS:
		var text := UiParts.label(tr("RIGHT_" + right.to_snake_case().to_upper()))
		text.custom_minimum_size.x = 210.0
		grid.add_child(text)
		for role in _roles:
			var box := CheckBox.new()
			box.focus_mode = Control.FOCUS_NONE
			box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			box.button_pressed = role.may(right)
			box.disabled = not _info.role.is_above(role) or role.id == _info.role.id or not _info.role.may(right)
			box.tooltip_text = "%s: %s" % [role.title(), text.text]
			box.toggled.connect(func(on: bool) -> void:
				var rights := role.rights.duplicate()
				if on:
					rights.append(right)
				else:
					rights.erase(right)
				_do(HTTPClient.METHOD_PUT, "/roles/%d" % role.id, {"rights": rights}))
			grid.add_child(box)
	scroll.add_child(grid)
	panel.add_child(scroll)
	_rows.add_child(panel)
	var row := UiParts.row(8)
	var add := func(field: LineEdit) -> void:
		if field.text.strip_edges() == "":
			return
		var member := _roles.filter(func(role: OfficeInfo.Role) -> bool: return role.kind == "member")
		var rights: Array = member[0].rights.filter(_info.role.may) if not member.is_empty() else []
		_do(HTTPClient.METHOD_POST, "/roles", {"name": field.text, "rights": rights})
	var holder := UiParts.field("", tr("ROLE_NEW_HINT"), OfficeInfo.Role.NAME_MAX_LENGTH)
	var name_field: LineEdit = holder.get_child(-1)
	name_field.text_submitted.connect(add.bind(name_field).unbind(1), CONNECT_DEFERRED)
	row.add_child(holder)
	row.add_child(UiParts.button("ROLE_ADD", preload("res://assets/ui/plus.png"), add.bind(name_field)))
	_rows.add_child(row)


func _edit_role(role: OfficeInfo.Role) -> void:
	var dialog := CenterDialog.new(role.title())
	dialog.top_level = true
	dialog.z_index = 30
	var holder := UiParts.field("ROLE_NAME", "", OfficeInfo.Role.NAME_MAX_LENGTH)
	var field: LineEdit = holder.get_child(-1)
	field.text = role.name
	dialog.body.add_child(holder)
	var row := UiParts.row(10)
	row.add_child(UiParts.button("SAVE", null, func() -> void:
		dialog.close()
		_do(HTTPClient.METHOD_PUT, "/roles/%d" % role.id, {"name": field.text, "rights": role.rights}), "AccentButton"))
	row.add_child(_red("ROLE_REMOVE", func() -> void:
		dialog.close()
		_do(HTTPClient.METHOD_DELETE, "/roles/%d" % role.id)))
	dialog.body.add_child(row)
	dialog.body.add_child(UiParts.paragraph(tr("ROLE_REMOVE_ABOUT"), "MutedLabel"))
	add_child(dialog)


func _show_desks() -> void:
	var chosen := _desks.chosen if is_instance_valid(_desks) else Vector2i(-1, -1)
	_desks = DesksTab.new(_data["members"])
	_desks.chosen = chosen
	_desks.change_requested.connect(_do)
	var shown := _desks
	_rows.add_child(shown)
	var map := await Offices.map_of(office, _info.layout_version)
	if is_instance_valid(shown) and shown.is_inside_tree() and not map.is_empty():
		shown.show_desks(map, _data["desks"], _data.get("handsOutDesks", false))


func _show_pet() -> void:
	var pet := Pet.from_message(_data["pet"]) if _data.get("pet") is Dictionary else null
	var shown := PetTab.new(pet)
	shown.chosen.connect(func(wanted: Pet) -> void:
		var is_new := pet == null or pet.kind != wanted.kind
		_do(HTTPClient.METHOD_PUT, "/pet", {"kind": wanted.kind, "coat": wanted.coat, "name": wanted.name},
			tr("PET_CAME_HOME") % wanted.name if is_new else tr("PET_SAVED")))
	shown.goodbye.connect(func() -> void:
		_ask(tr("PET_GOODBYE_TITLE") % pet.name, tr("PET_GOODBYE_ABOUT"), "PET_GOODBYE", func() -> void:
			_do(HTTPClient.METHOD_DELETE, "/pet")))
	_rows.add_child(shown)


func _show_invitations() -> void:
	for data: Dictionary in _data["invitations"]:
		var uses := int(data["uses"])
		var used := tr("INVITATION_USED_OF") % [uses, int(data["maxUses"])] if data.get("maxUses") != null else tr(
			"INVITATION_USED") % uses
		var ends := tr("INVITATION_NO_END")
		if data.get("expiresAt") is String:
			var left := Time.get_unix_time_from_datetime_string(data["expiresAt"]) - Time.get_unix_time_from_system()
			var days := ceili(left / 86400.0)
			ends = tr("INVITATION_ENDS_SOON") if left < 86400.0 else tr("INVITATION_ENDS") % days
		var copy := UiParts.button("INVITE_COPY", preload("res://assets/ui/link.png"), func() -> void:
			DisplayServer.clipboard_set(Offices.link_to(data["code"]))
			_say(tr("INVITE_COPIED")))
		var texts := _texts(data["code"], tr("INVITATION_ROLE") % [_role_of(int(data["roleId"])).title(), used] + "\n" + (
			tr("INVITATION_BY") % [data["createdBy"], ends]))
		texts.custom_minimum_size.x = 260.0
		_add_row([texts, copy, _red("INVITATION_CANCEL", func() -> void:
			_do(HTTPClient.METHOD_DELETE, "/invitations/%d" % int(data["id"])))])
	if (_data["invitations"] as Array).is_empty():
		_rows.add_child(UiParts.paragraph(tr("MANAGE_NO_INVITATIONS"), "MutedLabel"))
	var add := UiParts.button("INVITATION_NEW", preload("res://assets/ui/plus.png"), func() -> void:
		var dialog := InviteDialog.new(office)
		dialog.top_level = true
		dialog.z_index = 30
		dialog.closed.connect(reload)
		add_child(dialog), "AccentButton")
	add.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_rows.add_child(add)


func _show_office() -> void:
	if not _info.is_owner():
		var leave := _red("OFFICE_QUIT", _ask.bind(
			tr("OFFICE_QUIT_TITLE") % _info.name, tr("OFFICE_QUIT_ABOUT"), "OFFICE_QUIT", func() -> void:
				var answer := await _change_and_go("/membership")
				if not answer.has("code"):
					gone.emit()))
		leave.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_rows.add_child(leave)
		return
	var title_field := UiParts.field("CREATE_NAME", "", OfficeInfo.NAME_MAX_LENGTH)
	var title: LineEdit = title_field.get_child(-1)
	title.text = _info.name
	var topic_field := UiParts.field("OFFICE_TOPIC", tr("OFFICE_TOPIC_HINT"), OfficeInfo.TOPIC_MAX_LENGTH)
	var topic: LineEdit = topic_field.get_child(-1)
	topic.text = _info.topic
	var entry := EntryChoice.new(_info.entry)
	for part: Control in [title_field, topic_field, entry]:
		_rows.add_child(part)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 10)
	row.add_child(UiParts.button("SAVE", null, func() -> void:
		_do(HTTPClient.METHOD_PATCH, "", {"name": title.text, "topic": topic.text, "entry": entry.entry}, tr("OFFICE_SAVED")),
		"AccentButton"))
	row.add_child(UiParts.button("OFFICE_HAND_OVER", null, _hand_over))
	row.add_child(UiParts.button("OFFICE_CLOSE", null, _ask.bind(
		tr("OFFICE_CLOSE_TITLE") % _info.name, tr("OFFICE_CLOSE_ABOUT"), "OFFICE_CLOSE", func() -> void:
			var answer := await _change_and_go("")
			if not answer.has("code"):
				gone.emit()), "DangerButton"))
	_rows.add_child(row)


func _change_and_go(path: String) -> Dictionary:
	var answer := await Offices.change(office, HTTPClient.METHOD_DELETE, path)
	if answer.has("code"):
		_say(tr(Session.error_key(answer["code"])), true)
	return answer


func _hand_over() -> void:
	var dialog := CenterDialog.new(tr("HAND_OVER_TITLE"))
	dialog.top_level = true
	dialog.z_index = 30
	dialog.body.add_child(UiParts.paragraph(tr("HAND_OVER_ABOUT")))
	var others := (_data["members"] as Array).filter(
		func(member: Dictionary) -> bool: return int(member["person"]["id"]) != _my_id())
	for member: Dictionary in others:
		var person: Dictionary = member["person"]
		var button := UiParts.button(person["displayName"], null, func() -> void:
			dialog.close()
			_ask(tr("HAND_OVER_SURE") % person["displayName"], tr("HAND_OVER_SURE_ABOUT"), "OFFICE_HAND_OVER", func() -> void:
				_do(HTTPClient.METHOD_POST, "/owner", {"to": int(person["id"])})))
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		dialog.body.add_child(button)
	if others.is_empty():
		dialog.body.add_child(UiParts.paragraph(tr("HAND_OVER_NOBODY"), "MutedLabel"))
	add_child(dialog)


func _on_requests_changed() -> void:
	if Office.info != null and Office.info.id == office and not _data.is_empty() and tab in ["requests", "people"]:
		reload()
