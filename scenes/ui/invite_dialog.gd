class_name InviteDialog
extends CenterDialog
## A code and a link for somebody who should come in, with the role that they get.

## Days, and how often. 0 is for no limit.
const _DAYS: Array[int] = [7, 1, 0]
const _USES: Array[int] = [25, 1, 0]
const _COPIED_SECONDS := 2.0

var _office: int
var _roles: Array[OfficeInfo.Role] = []
## The one that is shown, as the server sent it.
var _invitation := {}
## Made here, and given to nobody yet. Another choice replaces it.
var _is_fresh := false
var _is_busy := false
var _code := UiParts.label("…", "BrandLabel")
var _link := LineEdit.new()
var _copy: Button
var _role := OptionButton.new()
var _ends := OptionButton.new()
var _uses := OptionButton.new()
var _status := UiParts.paragraph("", "MutedLabel")


func _init(office := 0) -> void:
	super(TranslationServer.translate("INVITE_TITLE"), 520.0)
	_office = office
	var plate := PanelContainer.new()
	plate.theme_type_variation = "InsetPanel"
	var texts := UiParts.column(0)
	texts.add_child(UiParts.label(tr("INVITE_CODE"), "MutedLabel"))
	texts.add_child(_code)
	plate.add_child(texts)
	body.add_child(plate)
	var row := UiParts.row(8)
	_link.editable = false
	_link.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_link.add_theme_color_override("font_uneditable_color", Color("b9c2d6"))
	row.add_child(_link)
	_copy = UiParts.button("INVITE_COPY", preload("res://assets/ui/link.png"), _on_copy, "AccentButton")
	_copy.disabled = true
	row.add_child(_copy)
	body.add_child(row)
	var choices := HFlowContainer.new()
	choices.add_theme_constant_override("h_separation", 10)
	choices.add_theme_constant_override("v_separation", 10)
	for days in _DAYS:
		_ends.add_item(tr("INVITE_DAYS_%d" % days))
	for uses in _USES:
		_uses.add_item(tr("INVITE_USES_%d" % uses))
	for choice: Array in [["INVITE_ROLE", _role], ["INVITE_ENDS", _ends], ["INVITE_USES", _uses]]:
		var column := UiParts.column(4)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.custom_minimum_size.x = 145.0
		column.add_child(UiParts.label(tr(choice[0]), "MutedLabel"))
		var button: OptionButton = choice[1]
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.focus_mode = Control.FOCUS_NONE
		button.fit_to_longest_item = false
		button.clip_text = true
		button.item_selected.connect(_renew.unbind(1))
		column.add_child(button)
		choices.add_child(column)
	body.add_child(choices)
	_status.text = tr("INVITE_ABOUT")
	body.add_child(_status)


func _ready() -> void:
	super()
	var answer := await Offices.manage(_office)
	if not is_inside_tree():
		return
	if answer.has("code"):
		_status.text = tr(Session.error_key(answer["code"]))
		return
	var mine := OfficeInfo.from_message(answer["office"]).role
	for data: Dictionary in answer["roles"]:
		var role := OfficeInfo.Role.from_message(data)
		if mine.is_above(role):
			_roles.append(role)
			_role.add_item(role.title())
			if role.kind == "member":
				_role.select(_roles.size() - 1)
	for data: Dictionary in answer["invitations"]:
		if _invitation.is_empty() and _is_as_chosen(data):
			_invitation = data
	if _invitation.is_empty():
		_renew()
	else:
		_show()


## Whether an invitation that we already have is what we would make now.
func _is_as_chosen(data: Dictionary) -> bool:
	return (
		_role.selected >= 0 and int(data["roleId"]) == _roles[_role.selected].id
		and data.get("expiresAt") is String
		and Time.get_unix_time_from_datetime_string(data["expiresAt"]) - Time.get_unix_time_from_system() > 86400.0 * 3.0
		and int(data.get("maxUses", 0)) == _USES[0] and int(data["uses"]) < _USES[0] / 2)


func _renew() -> void:
	if _is_busy or _role.selected < 0:
		return
	_is_busy = true
	_copy.disabled = true
	if _is_fresh:
		await Offices.change(_office, HTTPClient.METHOD_DELETE, "/invitations/%d" % int(_invitation["id"]))
	var chosen := [_role.selected, _ends.selected, _uses.selected]
	var wish := {"roleId": _roles[_role.selected].id}
	if _DAYS[_ends.selected] > 0:
		wish["days"] = _DAYS[_ends.selected]
	if _USES[_uses.selected] > 0:
		wish["maxUses"] = _USES[_uses.selected]
	var answer := await Offices.change(_office, HTTPClient.METHOD_POST, "/invitations", wish)
	_is_busy = false
	if not is_inside_tree():
		return
	_is_fresh = not answer.has("code")
	if not _is_fresh:
		_code.text = "…"
		_link.text = ""
		_status.text = tr(Session.error_key(answer["code"]))
		return
	_invitation = answer
	_show()
	if chosen != [_role.selected, _ends.selected, _uses.selected]:
		_renew()


func _show() -> void:
	_code.text = _invitation["code"]
	_link.text = Offices.link_to(_invitation["code"])
	_copy.disabled = false
	_copy.text = "INVITE_COPY"
	_status.text = tr("INVITE_ABOUT")


func _on_copy() -> void:
	DisplayServer.clipboard_set(_link.text)
	# Somebody may have it now.
	_is_fresh = false
	_copy.text = "INVITE_COPIED"
	await get_tree().create_timer(_COPIED_SECONDS).timeout
	if is_instance_valid(_copy):
		_copy.text = "INVITE_COPY"
