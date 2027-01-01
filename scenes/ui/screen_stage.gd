class_name ScreenStage
extends VBoxContainer
## The shared screen in the middle of the quick interface, with its controls: what we watch, a preview of what we
## share, and who else shares. Inside the game it is the large view of a screen that hangs on a wall there. The
## pictures themselves are in the page, so this only keeps their place.

signal size_toggled

const _MOST_HEIGHT := 0.46
const _CARD_HEIGHT := 190.0
const _FACES := 4
## Below this width the buttons have no text.
const _WIDE := 600.0
## And below this one, where there are more of them.
const _WIDER := 760.0
const _ICON_SCREEN := preload("res://assets/voice/screen.png")
const _ICON_EYE := preload("res://assets/ui/eye.png")
const _ICON_CLOSE := preload("res://assets/ui/close.png")
const _ICON_VOLUME := preload("res://assets/ui/volume.png")
const _ICON_VOLUME_OFF := preload("res://assets/ui/volume_off.png")
const _QUALITIES: Array[String] = ["text", "balanced", "smooth"]
const _STOP_COLOR := Color("ff9a94")

## Inside the game. It has only the screen then, and the size button puts it back on the wall.
var is_theatre := false
## What that button says.
var back_text := "SCREEN_TO_BOARD"
## Whether it takes the place of everything else in the middle.
var is_big := false
## Whether we look at our own screen although we watch somebody else's.
var _shows_own := false
var _hides_preview := false
var _shown := ""

var _tabs := UiParts.row()
var _frame := PanelContainer.new()
var _strip := UiParts.row(10)
var _picture := ColorRect.new()
var _note := UiParts.column(10)
var _bar := UiParts.row()
var _rows := UiParts.column()
var _watchers := PopupPanel.new()
var _quality := PopupMenu.new()
var _volume_text: Label


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	add_child(_tabs)
	_frame.theme_type_variation = "StagePanel"
	add_child(_frame)
	var parts := UiParts.column(0)
	_frame.add_child(parts)
	parts.add_child(_with_margin(_strip))
	_picture.color = Color("0b0d13")
	_picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parts.add_child(_picture)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.add_child(_note)
	_picture.add_child(middle)
	parts.add_child(_with_margin(_bar))
	add_child(_rows)
	add_child(_watchers)
	add_child(_quality)
	_quality.id_pressed.connect(func(index: int) -> void: Voice.set_screen_quality(_QUALITIES[index]))
	Voice.changed.connect(refresh)
	Voice.screens_changed.connect(refresh)
	resized.connect(refresh)


## The person whose screen has our attention, or null. We ourselves, when it is our preview.
func shown_person() -> Person:
	if Office.me == null or not Voice.connected:
		return null
	var watched: Person = Office.people.get(Voice.watching)
	var can_show_own := Voice.sharing and not _hides_preview
	if watched != null and not (_shows_own and can_show_own):
		return watched
	return Office.me if can_show_own else null


## Which one it is when there are both.
func look_at_own(on: bool) -> void:
	_shows_own = on
	_hides_preview = _hides_preview and not on
	refresh()


## Whether the picture can be seen right now, and not only words in its place.
func has_picture() -> bool:
	var person := shown_person()
	return person != null and (person == Office.me or (not Voice.popped and Voice.screens.has(person.id)))


## Where the picture goes, in the window.
func picture_rect() -> Rect2:
	return _picture.get_global_rect()


## height is how much there is in the window.
func fit(height: float) -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL if is_big else Control.SIZE_FILL
	_frame.size_flags_vertical = size_flags_vertical
	_picture.custom_minimum_size.y = 120.0 if is_big else roundf(minf(size.x * 9.0 / 16.0, height * _MOST_HEIGHT))


## The same for the large view inside the game, which is as large as the window allows.
func fit_theatre(extent: Vector2) -> void:
	_picture.custom_minimum_size = extent.floor()
	size = Vector2.ZERO


## Cheap when nothing changed, so that it can be called often.
func refresh() -> void:
	if not is_node_ready() or Office.me == null:
		return
	if not Voice.sharing:
		_hides_preview = false
		_shows_own = false
	var person := shown_person()
	if person == null:
		is_big = false
	var others := _others()
	var now := str([
		TranslationServer.get_locale(), person.id if person != null else 0, has_picture(), is_big, _hides_preview,
		Voice.watching, Voice.sharing, Voice.popped, Voice.surface, Voice.screen_sound, Voice.screen_quality,
		Voice.screen_muted, back_text, size.x > _WIDE, size.x > _WIDER, Voice.joined])
	for other: Person in others + ([person] as Array[Person]):
		if other != null:
			now += "|%d %s" % [other.id, other.display_name]
			for watcher in Voice.watchers_of(other):
				now += ",%d %s" % [watcher.id, watcher.display_name]
	if now == _shown:
		return
	_shown = now
	_watchers.hide()

	_frame.visible = person != null
	UiParts.clear(_tabs)
	_tabs.visible = Voice.watching != 0 and Voice.sharing and not _hides_preview
	if _tabs.visible:
		_add_tab(title_of(Office.people.get(Voice.watching)), false)
		_add_tab(tr("SCREEN_YOURS"), true)
	if person != null:
		_fill_strip(person)
		_fill_note(person)
		_fill_bar(person == Office.me)
	UiParts.clear(_rows)
	if Voice.sharing and _hides_preview:
		_add_hidden_preview()
	for other in others:
		_add_offer(other, person == null and other == others[0] and not Voice.sharing)
	_rows.visible = _rows.get_child_count() > 0
	visible = _frame.visible or _rows.visible


static func title_of(person: Person) -> String:
	return String(TranslationServer.translate("SCREEN_TITLE")) % person.display_name if person != null else ""


## Those around us whose screen we don't watch yet.
func _others() -> Array[Person]:
	var result: Array[Person] = []
	if Voice.is_available() and not is_theatre:
		for person in Office.listeners():
			if person.sharing and person.id != Voice.watching:
				result.append(person)
	return result


func _with_margin(content: Control) -> MarginContainer:
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8 if side in ["top", "bottom"] else 10)
	margin.add_child(content)
	return margin


func _add_tab(text: String, is_own: bool) -> void:
	var tab := UiParts.button(text, null, func() -> void:
		_shows_own = is_own
		refresh())
	tab.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tab.toggle_mode = true
	tab.set_pressed_no_signal(_shows_own == is_own)
	_tabs.add_child(tab)


func _fill_strip(person: Person) -> void:
	UiParts.clear(_strip)
	_strip.add_child(UiParts.live_badge())
	_strip.add_child(UiParts.label(_describe_own() if person == Office.me else title_of(person)))
	var watchers := Voice.watchers_of(person)
	var eye := UiParts.button(str(watchers.size()), _ICON_EYE, func() -> void: pass)
	eye.pressed.connect(_open_watchers.bind(eye, person))
	eye.custom_minimum_size.y = 32.0
	eye.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	eye.disabled = watchers.is_empty()
	_strip.add_child(eye)
	for watcher in watchers.slice(0, _FACES):
		var face := Face.new(26.0)
		face.person = watcher
		_strip.add_child(face)


func _describe_own() -> String:
	return tr("SHARING_" + (Voice.surface if Voice.surface != "" else "monitor").to_upper())


## What is said in the place of the picture.
func _fill_note(person: Person) -> void:
	UiParts.clear(_note)
	if has_picture():
		return
	var key := "SCREEN_POPPED" if Voice.popped else "SCREEN_PAUSED"
	var text := UiParts.whole_label(tr(key) if Voice.popped else tr(key) % person.display_name)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.custom_minimum_size.x = minf(420.0, size.x - 40.0)
	_note.add_child(text)
	var button := (
		UiParts.button("SCREEN_BRING_BACK", preload("res://assets/ui/bring_back.png"), Voice.pop_out, "AccentButton")
		if Voice.popped else
		UiParts.button("SCREEN_GO_BACK", null, Voice.approach_requested.emit.bind(person), "AccentButton"))
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_note.add_child(button)


func _fill_bar(is_own: bool) -> void:
	UiParts.clear(_bar)
	if is_own:
		_fill_own_bar()
		return
	var mute := UiParts.button(
		"", _ICON_VOLUME_OFF if Voice.screen_muted else _ICON_VOLUME, func() -> void:
			Voice.toggle_screen_muted()
			refresh())
	mute.tooltip_text = "SCREEN_UNMUTE" if Voice.screen_muted else "SCREEN_MUTE"
	_bar.add_child(mute)
	var volume := HSlider.new()
	volume.max_value = 1.0
	volume.step = 0.05
	volume.value = 0.0 if Voice.screen_muted else Voice.screen_volume
	volume.focus_mode = Control.FOCUS_NONE
	volume.scrollable = false
	volume.custom_minimum_size = Vector2(70, 24)
	volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	volume.value_changed.connect(_on_volume_changed.bind(mute))
	_bar.add_child(volume)
	_volume_text = UiParts.whole_label("", "MutedLabel")
	_volume_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volume_text.custom_minimum_size.x = 38.0
	_bar.add_child(_volume_text)
	_show_volume(volume.value)
	_add_size_button()
	if has_picture() or Voice.popped:
		if Voice.can_pop_out() and not Voice.popped:
			_add_to_bar("SCREEN_POP_OUT", preload("res://assets/ui/pop_out.png"), Voice.pop_out, "", _WIDER)
		if not Voice.popped:
			_add_to_bar(
				"SCREEN_ENLARGE", preload("res://assets/ui/full_screen.png"), Voice.enlarge_screen, "", _WIDER)
	var stop := _add_to_bar("SCREEN_STOP_WATCHING", _ICON_CLOSE, Voice.watch.bind(0))
	for color: String in ["font_color", "icon_normal_color"]:
		stop.add_theme_color_override(color, _STOP_COLOR)


func _fill_own_bar() -> void:
	_add_to_bar("SHARE_CHANGE", preload("res://assets/ui/change.png"), Voice.change_screen)
	var sound := _add_to_bar(
		"SHARE_SOUND_" + Voice.screen_sound.to_upper(),
		_ICON_VOLUME if Voice.screen_sound == "on" else _ICON_VOLUME_OFF, Voice.toggle_screen_sound)
	sound.tooltip_text = "SHARE_SOUND_%s_HINT" % Voice.screen_sound.to_upper()
	var quality := _add_to_bar(
		"QUALITY_" + Voice.screen_quality.to_upper(), preload("res://assets/ui/picture.png"), func() -> void: pass)
	quality.pressed.connect(_open_quality.bind(quality))
	quality.tooltip_text = "QUALITY_TITLE"
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.add_child(gap)
	if is_theatre:
		_add_size_button()
	else:
		_add_to_bar("SHARE_HIDE", _ICON_EYE, _hide_preview.bind(true), "", _WIDER)
	_add_to_bar("DO_SHARE_STOP", _ICON_CLOSE, Voice.toggle_sharing, "DangerButton")


func _add_size_button() -> void:
	var is_large := is_big or is_theatre
	_add_to_bar(
		back_text if is_theatre else "SCREEN_SMALLER" if is_big else "SCREEN_BIGGER",
		preload("res://assets/ui/smaller.png") if is_large else preload("res://assets/ui/bigger.png"),
		size_toggled.emit)


## The text is only there above the given width.
func _add_to_bar(
		text: String, icon: Texture2D, on_press: Callable, variation := "", from_width := _WIDE) -> Button:
	var button := UiParts.button(text if size.x > from_width else "", icon, on_press, variation)
	button.tooltip_text = text
	_bar.add_child(button)
	return button


func _on_volume_changed(volume: float, mute: Button) -> void:
	Voice.set_screen_volume(volume)
	mute.icon = _ICON_VOLUME if volume > 0.0 else _ICON_VOLUME_OFF
	_show_volume(volume)


func _show_volume(volume: float) -> void:
	_volume_text.text = tr("SCREEN_SOUND" if size.x > _WIDER else "PERCENT") % roundi(volume * 100.0)


func _hide_preview(on: bool) -> void:
	_hides_preview = on
	refresh()


func _add_hidden_preview() -> void:
	var row := _add_row()
	row.add_child(UiParts.live_badge())
	var watchers := Voice.watchers_of(Office.me)
	row.add_child(UiParts.label(_describe_own()))
	row.add_child(UiParts.picture(_ICON_EYE))
	var count := UiParts.whole_label(str(watchers.size()))
	count.tooltip_text = UiParts.describe_watchers(watchers)
	count.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(count)
	row.add_child(UiParts.button("SHARE_SHOW", null, _hide_preview.bind(false)))
	row.add_child(UiParts.button("DO_SHARE_STOP", null, Voice.toggle_sharing, "DangerButton"))


func _add_row() -> HBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "InsetPanel"
	var row := UiParts.row(10)
	panel.add_child(row)
	_rows.add_child(panel)
	return row


## Somebody shares, and we can start to watch. Large while there is nothing else to look at.
func _add_offer(person: Person, is_large: bool) -> void:
	var watch := UiParts.button("SCREEN_WATCH", null, Voice.toggle_watch.bind(person), "AccentButton")
	watch.disabled = Voice.joined and not Voice.connected
	var title := tr("SCREEN_OF") % person.display_name
	var watchers := UiParts.describe_watchers(Voice.watchers_of(person))
	if not is_large:
		var row := _add_row()
		row.add_child(UiParts.live_badge())
		row.add_child(UiParts.label(title))
		if size.x > _WIDE:
			row.add_child(UiParts.picture(_ICON_EYE))
			row.add_child(UiParts.whole_label(watchers, "MutedLabel"))
		row.add_child(watch)
		return
	var panel := PanelContainer.new()
	panel.theme_type_variation = "StagePanel"
	panel.custom_minimum_size.y = _CARD_HEIGHT
	var back := UiParts.picture(_ICON_SCREEN)
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.modulate = Color(1, 1, 1, 0.05)
	panel.add_child(back)
	var column := UiParts.column(10)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(column)
	for parts: Array in [
			[UiParts.live_badge(), UiParts.whole_label(title, "HeadLabel")],
			[UiParts.picture(_ICON_EYE), UiParts.whole_label(watchers, "MutedLabel")]]:
		var row := UiParts.row()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		for part: Control in parts:
			row.add_child(part)
		column.add_child(row)
	watch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	watch.custom_minimum_size.x = 150.0
	column.add_child(watch)
	_rows.add_child(panel)


func _open_watchers(at: Button, person: Person) -> void:
	UiParts.clear(_watchers)
	var column := UiParts.column()
	column.add_child(UiParts.whole_label(tr("WATCHERS_TITLE"), "MutedLabel"))
	for watcher in Voice.watchers_of(person):
		var row := UiParts.row(10)
		var face := Face.new(28.0)
		face.person = watcher
		row.add_child(face)
		row.add_child(UiParts.whole_label(watcher.display_name))
		column.add_child(row)
	_watchers.add_child(column)
	var extent := Vector2(maxf(column.get_combined_minimum_size().x + 24.0, 190.0), 0)
	_watchers.popup(Rect2i(Vector2i(_frame.get_global_rect().end.x - extent.x, at.get_global_rect().end.y + 4.0), extent))


func _open_quality(at: Button) -> void:
	_quality.clear()
	for i in _QUALITIES.size():
		_quality.add_radio_check_item("QUALITY_%s_LONG" % _QUALITIES[i].to_upper(), i)
		_quality.set_item_checked(i, _QUALITIES[i] == Voice.screen_quality)
	_quality.reset_size()
	var place := at.get_global_rect()
	var below := place.end.y + 4.0
	if below + _quality.size.y > get_viewport_rect().size.y:
		below = place.position.y - _quality.size.y - 4.0
	_quality.popup(Rect2i(Vector2i(int(place.position.x), int(below)), Vector2i.ZERO))
