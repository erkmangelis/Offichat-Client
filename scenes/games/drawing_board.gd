extends VBoxContainer
## Drawing and guessing: the picture, the tools of whoever draws, and the guesses of the others.

const _COLORS: Array[Color] = [
	Color("262b3d"), Color("e0524d"), Color("f0913b"), Color("f2ce3e"), Color("4fb062"), Color("4a7fe0"),
	Color("9660c8"), Color("8a5a3a"), Color("ffffff"),
]
const _SIZES: Array[int] = [6, 16, 40]
const _MOST_GUESSES := 4

var _drawer := 0
var _seconds := 0.0
var _guesses := PackedStringArray()

var _word := Label.new()
var _picture := _Picture.new()
var _tools := HBoxContainer.new()
var _guess := LineEdit.new()
var _log := Label.new()


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	for label: Label in [_word, _log]:
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_word.add_theme_font_size_override("font_size", 18)
	_log.theme_type_variation = "MutedLabel"
	_guess.placeholder_text = "GAME_GUESS"
	_guess.max_length = 60
	_guess.text_submitted.connect(_on_guess)
	_tools.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in _COLORS.size():
		_tools.add_child(_create_color(i))
	for size_of_pen in _SIZES:
		_tools.add_child(_create_size(size_of_pen))
	var clear := Button.new()
	clear.text = "GAME_CLEAR"
	clear.focus_mode = Control.FOCUS_NONE
	clear.pressed.connect(func() -> void:
		_picture.clear()
		Games.play("clear"))
	_tools.add_child(clear)
	for child: Control in [_word, _picture, _tools, _guess, _log]:
		add_child(child)
	refresh()


func _process(delta: float) -> void:
	_seconds = maxf(_seconds - delta, 0.0)
	_show_word()


func refresh() -> void:
	var state := Games.state
	var drawer := int(state.get("turn", 0))
	if drawer != _drawer:
		_drawer = drawer
		_guesses.clear()
		_picture.clear()
	_seconds = float(state.get("secondsLeft", 0))
	var is_open: bool = Games.is_playing() and not state.get("revealed", false)
	var is_ours: bool = is_open and drawer == Office.me.id
	_picture.is_ours = is_ours
	_tools.visible = is_ours
	_guess.visible = (
		is_open and not is_ours and not Games.my_seat().is_empty()
		and not (state.get("guessed", []) as Array).has(float(Office.me.id)))
	_word.visible = Games.is_playing()
	_picture.visible = Games.is_playing()
	_log.visible = Games.is_playing()
	_show_word()
	_show_log()


func handle(event: Dictionary) -> void:
	match event["kind"]:
		"line":
			# Our own lines are there already.
			if _drawer != Office.me.id:
				_picture.add_line(event["values"], int(event["color"]), int(event["size"]))
		"clear":
			if _drawer != Office.me.id:
				_picture.clear()
		"guess":
			var who: String = Games.player(int(event["player"])).get("name", "?")
			_guesses.append(
				"%s: %s" % [who, event["text"]] if event.has("text") else tr("GAME_GUESSED") % who)
			if _guesses.size() > _MOST_GUESSES:
				_guesses.remove_at(0)
			_show_log()


func _show_word() -> void:
	# Spaces between the letters, or the lines would run together.
	var word: String = Games.state.get("word", "")
	if word.contains("_"):
		word = " ".join(word.split(""))
	_word.text = "%s   %d" % [word, ceili(_seconds)]


func _show_log() -> void:
	_log.text = "\n".join(_guesses)


func _on_guess(text: String) -> void:
	if text.strip_edges() != "":
		Games.play("guess", {"text": text.strip_edges()})
	_guess.clear()
	# Enter ends the typing, but the next guess comes right away.
	_guess.edit.call_deferred()


func _create_color(index: int) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(26, 26)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	var style := StyleBoxFlat.new()
	style.bg_color = _COLORS[index]
	style.set_corner_radius_all(13)
	style.set_border_width_all(2)
	style.border_color = Color("8d97b8")
	for state: String in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, style)
	# White takes away what was drawn.
	if index == _COLORS.size() - 1:
		button.tooltip_text = "GAME_ERASER"
	button.pressed.connect(func() -> void: _picture.color = index)
	return button


func _create_size(size_of_pen: int) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(34, 26)
	button.draw.connect(func() -> void:
		button.draw_circle(button.size / 2.0, 1.0 + size_of_pen * 0.22, Color.WHITE))
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void: _picture.pen = size_of_pen)
	return button


## Positions on the wire are twice as fine as ours: the picture is 1000 wide there.
class _Picture:
	extends Control

	const _SCALE := 0.5
	const _SEND_SECONDS := 0.1
	## The server takes at most 200 numbers at once.
	const _MOST_NUMBERS := 190

	var is_ours := false
	var color := 0
	var pen := _SIZES[0]

	## {points, color, size}
	var _lines: Array[Dictionary] = []
	var _is_drawing := false
	## Numbers that the server doesn't have yet.
	var _unsent: Array[int] = []
	var _send_wait := 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(500, 300)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		clip_contents = true

	func clear() -> void:
		_lines.clear()
		_unsent.clear()
		_is_drawing = false
		queue_redraw()

	func add_line(values: Array, line_color: int, size_of_pen: int) -> void:
		var points := PackedVector2Array()
		for i in range(0, values.size() - 1, 2):
			points.append(Vector2(values[i], values[i + 1]) * _SCALE)
		_lines.append({"points": points, "color": line_color, "size": size_of_pen})
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if not is_ours:
			return
		var click := event as InputEventMouseButton
		if click != null and click.button_index == MOUSE_BUTTON_LEFT:
			if click.pressed:
				_is_drawing = true
				_lines.append({"points": PackedVector2Array(), "color": color, "size": pen})
				_add(click.position)
			elif _is_drawing:
				_is_drawing = false
				_send()
				_unsent.clear()
		var motion := event as InputEventMouseMotion
		if motion != null and _is_drawing:
			_add(motion.position)

	func _process(delta: float) -> void:
		_send_wait -= delta
		if _is_drawing and _send_wait <= 0.0 and _unsent.size() > 2:
			_send()

	func _add(point: Vector2) -> void:
		point = point.clamp(Vector2.ZERO, custom_minimum_size)
		var points: PackedVector2Array = _lines[-1]["points"]
		if not points.is_empty() and points[-1].distance_to(point) < 1.5:
			return
		points.append(point)
		# A packed array is a copy until it is put back.
		_lines[-1]["points"] = points
		_unsent.append_array([roundi(point.x / _SCALE), roundi(point.y / _SCALE)])
		if _unsent.size() >= _MOST_NUMBERS:
			_send()
		queue_redraw()

	func _send() -> void:
		if _unsent.is_empty():
			return
		_send_wait = _SEND_SECONDS
		Games.play("draw", {"points": _unsent.duplicate(), "color": color, "size": pen})
		# The next part goes on from the last point.
		_unsent.assign(_unsent.slice(-2))

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, custom_minimum_size), Color.WHITE)
		for line in _lines:
			var points: PackedVector2Array = line["points"]
			var width: float = line["size"] * _SCALE
			var line_color := _COLORS[clampi(line["color"], 0, _COLORS.size() - 1)]
			if points.size() > 1:
				draw_polyline(points, line_color, width)
			for end: Vector2 in [points[0], points[-1]]:
				draw_circle(end, width / 2.0, line_color)
