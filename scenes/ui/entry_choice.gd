class_name EntryChoice
extends VBoxContainer
## Who may come into an office: invited people, whoever asks, or everyone.

signal changed(entry: String)

var entry: String:
	set(value):
		entry = value
		for id in _cards:
			_cards[id].is_on = id == value

var _cards: Dictionary[String, PickCard] = {}


func _init(chosen := "invited") -> void:
	add_theme_constant_override("separation", 8)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(UiParts.label(tr("ENTRY_TITLE"), "MutedLabel"))
	for id in OfficeInfo.ENTRIES:
		var key := "ENTRY_" + id.to_upper()
		var card := PickCard.with_texts(tr(key), tr(key + "_ABOUT"))
		card.picked.connect(func() -> void:
			entry = id
			changed.emit(id))
		_cards[id] = card
		add_child(card)
	entry = chosen
