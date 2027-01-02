class_name UiParts
extends RefCounted
## Small pieces that the panels of both interfaces are made of.

const _FACES := 3


## A text that is already translated. It is cut off where there is no room.
static func label(text: String, variation := "") -> Label:
	var made := Label.new()
	made.text = text
	made.theme_type_variation = variation
	made.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	made.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	made.clip_text = true
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return made


## The same, but always shown as a whole.
static func whole_label(text: String, variation := "") -> Label:
	var made := label(text, variation)
	made.clip_text = false
	made.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	made.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return made


## on_press runs a moment later, because it often replaces the button itself.
static func button(text: String, icon: Texture2D, on_press: Callable, variation := "") -> Button:
	var made := Button.new()
	made.text = text
	made.icon = icon
	made.theme_type_variation = variation
	made.focus_mode = Control.FOCUS_NONE
	made.custom_minimum_size = Vector2(40, 40)
	made.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if text == "" else HORIZONTAL_ALIGNMENT_LEFT
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.pressed.connect(on_press, CONNECT_DEFERRED)
	return made


## A text in several lines, as wide as there is room.
static func paragraph(text: String, variation := "") -> Label:
	var made := label(text, variation)
	made.clip_text = false
	made.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return made


## A field with its name above it. The field itself is the last child.
static func field(title: String, hint: String, most: int, on_enter := Callable()) -> VBoxContainer:
	var made := column(4)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if title != "":
		made.add_child(paragraph(_tr(title), "MutedLabel"))
	var line := LineEdit.new()
	line.placeholder_text = hint
	line.max_length = most
	line.custom_minimum_size.y = 42.0
	if on_enter.is_valid():
		line.text_submitted.connect(on_enter.unbind(1), CONNECT_DEFERRED)
	made.add_child(line)
	return made


static func live_badge() -> Label:
	var badge := whole_label(_tr("LIVE_BADGE"), "LiveLabel")
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return badge


static func picture(texture: Texture2D) -> TextureRect:
	var made := TextureRect.new()
	made.texture = texture
	made.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


static func row(separation := 8) -> HBoxContainer:
	var made := HBoxContainer.new()
	made.add_theme_constant_override("separation", separation)
	return made


static func column(separation := 8) -> VBoxContainer:
	var made := VBoxContainer.new()
	made.add_theme_constant_override("separation", separation)
	return made


static func clear(rows: Node) -> void:
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()


## "Ayşe, Can and Mehmet". After a few names it only counts.
static func join_names(people: Array[Person]) -> String:
	var names := PackedStringArray()
	for person in people.slice(0, _FACES if people.size() > _FACES + 1 else people.size()):
		names.append(person.display_name)
	if people.size() > names.size():
		names.append(_tr("OTHERS") % (people.size() - names.size()))
	if names.size() < 2:
		return ", ".join(names)
	return _tr("LIST_AND") % [", ".join(names.slice(0, -1)), names[-1]]


static func describe_watchers(people: Array[Person]) -> String:
	if people.is_empty():
		return _tr("WATCHERS_NONE")
	return _tr("WATCHERS_ONE" if people.size() == 1 else "WATCHERS_MANY") % join_names(people)


## The voice, or what the person does with a screen.
static func describe_activity(person: Person) -> String:
	if person.sharing:
		return _tr("DOES_SHARE")
	if person.watching != 0 and Office.people.has(person.watching):
		return _tr("DOES_WATCH") % Office.people[person.watching].display_name
	return ""


## x, y, width and height in parts of the window, as the page wants them.
static func in_parts(area: Rect2, whole: Vector2) -> Array:
	var at := (area.position / whole).snappedf(0.0005)
	var extent := (area.size / whole).snappedf(0.0005)
	return [at.x, at.y, extent.x, extent.y]


## The parts of a picture in the page that have to stay open, because something of ours is in front of it.
static func holes_in(area: Rect2, in_front: Array[Control], viewport: Viewport) -> Array:
	var holes := []
	var whole := viewport.get_visible_rect().size
	for window in viewport.get_embedded_subwindows():
		if area.intersects(Rect2(window.position, window.size)):
			holes.append(in_parts(Rect2(window.position, window.size), whole))
	for control in in_front:
		if control.is_visible_in_tree() and area.intersects(control.get_global_rect()):
			holes.append(in_parts(control.get_global_rect(), whole))
	return holes


static func _tr(key: String) -> String:
	return TranslationServer.translate(key)


## How wide a page that fills the window may be. Its own size can't tell, because what is on it may still keep it as wide
## as the window was before.
static func room_for(page: Control) -> float:
	var margins := page.get_parent() as MarginContainer
	var scroll := margins.get_parent() as ScrollContainer if margins != null else null
	if scroll == null:
		return page.size.x
	var bar := scroll.get_v_scroll_bar()
	var taken := margins.get_theme_constant("margin_left") + margins.get_theme_constant("margin_right")
	return page.get_viewport_rect().size.x - taken - (bar.size.x if bar.visible else 0.0)
