class_name PetTab
extends BoxContainer
## The pet of an office, for those who may edit it: which animal, its coat and its name.

signal chosen(pet: Pet)
signal goodbye

const _NARROW := 620.0
const _PICTURE := Vector2(250, 230)
const _KIND_PICTURE := Vector2(84, 84)
const _CARD_WIDTH := 110.0
const _RED_TEXT := Color("ffb3b1")

var _before: Pet
var _wanted := Pet.new()
var _picture: PetPicture
var _habit := UiParts.paragraph("", "MutedLabel")
var _kinds := HFlowContainer.new()
var _coats := HFlowContainer.new()
var _save: Button


## Without a pet there is one to choose.
func _init(pet: Pet) -> void:
	_before = pet
	if pet != null:
		_wanted.kind = pet.kind
		_wanted.coat = pet.coat
		_wanted.name = pet.name
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 20)


func _ready() -> void:
	var left := UiParts.column(10)
	left.custom_minimum_size.x = _PICTURE.x
	_picture = PetPicture.new(_wanted.kind, _wanted.coat)
	_picture.custom_minimum_size = _PICTURE
	left.add_child(_picture)
	left.add_child(_habit)
	add_child(left)

	var right := UiParts.column(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(UiParts.paragraph(tr("PET_ABOUT")))
	for part: Array in [["PET_KIND", _kinds], ["PET_COAT", _coats]]:
		right.add_child(UiParts.paragraph(tr(part[0]), "MutedLabel"))
		var cards: HFlowContainer = part[1]
		cards.add_theme_constant_override("h_separation", 8)
		cards.add_theme_constant_override("v_separation", 8)
		right.add_child(cards)
	var holder := UiParts.field("PET_NAME", "Mochi", Pet.NAME_MAX_LENGTH, _choose)
	var field: LineEdit = holder.get_child(-1)
	field.text = _wanted.name
	field.text_changed.connect(func(text: String) -> void:
		_wanted.name = text.strip_edges()
		_refresh_save())
	right.add_child(holder)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 10)
	_save = UiParts.button("SAVE", null, _choose, "AccentButton")
	row.add_child(_save)
	if _before != null:
		var leave := UiParts.button("PET_GOODBYE", null, func() -> void: goodbye.emit(), "PlainButton")
		leave.add_theme_color_override("font_color", _RED_TEXT)
		row.add_child(leave)
	right.add_child(row)
	add_child(right)
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		vertical = size.x < _NARROW


func _refresh() -> void:
	UiParts.clear(_kinds)
	UiParts.clear(_coats)
	for kind in Pet.COATS:
		_add_card(_kinds, kind, 0 if kind != _wanted.kind else _wanted.coat, "sit", Pet.kind_title(kind), kind == _wanted.kind)
	for coat in Pet.COATS[_wanted.kind].size():
		_add_card(_coats, _wanted.kind, coat, "sleep", Pet.coat_title(_wanted.kind, coat), coat == _wanted.coat)
	_picture.show_pet(_wanted.kind, _wanted.coat)
	_habit.text = tr("PET_HABIT_" + _wanted.kind.to_upper())
	_refresh_save()


func _add_card(cards: HFlowContainer, kind: String, coat: int, pose: String, title: String, is_on: bool) -> void:
	var column := UiParts.column(4)
	column.custom_minimum_size.x = _CARD_WIDTH
	var picture := PetPicture.new(kind, coat, pose)
	picture.custom_minimum_size = _KIND_PICTURE
	column.add_child(picture)
	var label := UiParts.label(title)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	var card := PickCard.new(column, GameTheme.BUTTON, Vector2(6, 6))
	card.is_on = is_on
	card.picked.connect(func() -> void:
		_wanted.coat = coat if kind == _wanted.kind else 0
		_wanted.kind = kind
		_refresh())
	cards.add_child(card)


func _is_new() -> bool:
	return _before == null or _before.kind != _wanted.kind


func _refresh_save() -> void:
	_save.text = "PET_BRING_HOME" if _is_new() else "SAVE"
	_save.disabled = _wanted.name == "" or (
		not _is_new() and _before.coat == _wanted.coat and _before.name == _wanted.name)


func _choose() -> void:
	if not _save.disabled:
		chosen.emit(_wanted)
