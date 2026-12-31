class_name ConnectionPanel
extends VBoxContainer
## How well we are connected: the ping is always visible, and a click or F3 opens the details.

const _UPDATE_SECONDS := 0.5
## Voice is measured once in this many updates.
const _MEASURE_EVERY := 4
const _COLORS: Dictionary[ConnectionStats.Quality, Color] = {
	ConnectionStats.Quality.NONE: Color(0.6, 0.63, 0.7),
	ConnectionStats.Quality.GOOD: Color(0.4, 0.85, 0.5),
	ConnectionStats.Quality.FAIR: Color(0.98, 0.78, 0.35),
	ConnectionStats.Quality.POOR: Color(0.95, 0.45, 0.42),
}

var _values: Dictionary[String, Label] = {}
var _update_in := 0.0
var _measure_in := 0

@onready var _toggle: Button = %Toggle
@onready var _dot: Panel = %Dot
@onready var _details: Control = %Details
@onready var _rows: GridContainer = %Rows


func _ready() -> void:
	_toggle.pressed.connect(toggle)
	_add_title("STATS_CONNECTION")
	_add_row("STATS_STATE")
	_add_row("STATS_PING")
	_add_row("STATS_PING_RANGE")
	_add_row("STATS_JITTER")
	_add_row("STATS_RECONNECTS")
	_add_title("STATS_VOICE")
	_add_row("STATS_VOICE_LOSS")
	_add_row("STATS_VOICE_DELAY")
	_add_title("STATS_THIS_CLIENT")
	_add_row("STATS_IN")
	_add_row("STATS_OUT")
	_add_row("STATS_TOTAL")
	_add_row("STATS_FPS")
	_add_title("STATS_SERVER")
	_add_row("STATS_SERVER_IN")
	_add_row("STATS_SERVER_OUT")
	_add_row("STATS_QUEUED")
	_add_row("STATS_UPTIME")
	_update()


func _process(delta: float) -> void:
	_update_in -= delta
	if _update_in <= 0.0:
		_update_in = _UPDATE_SECONDS
		_update()


func toggle() -> void:
	_details.visible = not _details.visible
	_update()


func _update() -> void:
	var stats := Net.stats
	var now := Time.get_ticks_msec()
	stats.sample(now)
	var ping := stats.ping(now) if stats.connected_at >= 0 else -1
	_toggle.text = _msec(ping)
	_dot.self_modulate = _COLORS[stats.quality(now)]
	if not _details.visible:
		return

	if stats.connected_at < 0:
		_values["STATS_STATE"].text = tr("STATS_DISCONNECTED")
	else:
		_values["STATS_STATE"].text = tr("STATS_CONNECTED") % duration((now - stats.connected_at) / 1000)
	_values["STATS_PING"].text = _msec(ping)
	if stats.has_pings():
		_values["STATS_PING_RANGE"].text = "%d / %d / %d ms" % [
			stats.lowest_ping(), stats.average_ping(), stats.highest_ping()]
		_values["STATS_JITTER"].text = _msec(stats.jitter())
	else:
		_values["STATS_PING_RANGE"].text = "–"
		_values["STATS_JITTER"].text = "–"
	_values["STATS_RECONNECTS"].text = str(stats.reconnects)

	_values["STATS_VOICE_LOSS"].text = "%.1f%%" % Voice.loss if Voice.loss >= 0.0 else "–"
	_values["STATS_VOICE_DELAY"].text = _msec(Voice.delay)
	_measure_in -= 1
	if _measure_in <= 0:
		_measure_in = _MEASURE_EVERY
		Voice.measure()

	var own := stats.own_rates()
	_values["STATS_IN"].text = _rate(own[0], own[2])
	_values["STATS_OUT"].text = _rate(own[1], own[3])
	_values["STATS_TOTAL"].text = "%s / %s" % [size_text(stats.bytes_in), size_text(stats.bytes_out)]
	_values["STATS_FPS"].text = str(roundi(Engine.get_frames_per_second()))

	var server := stats.server_rates()
	_values["STATS_SERVER_IN"].text = _rate(server[0], server[2]) if stats.server_known else "–"
	_values["STATS_SERVER_OUT"].text = _rate(server[1], server[3]) if stats.server_known else "–"
	_values["STATS_QUEUED"].text = str(stats.server_queued) if stats.server_known else "–"
	_values["STATS_UPTIME"].text = duration(stats.server_uptime) if stats.server_known else "–"


## Two units are enough: "42s", "5m 10s", "3h 5m", "2d 4h".
static func duration(seconds: int) -> String:
	@warning_ignore_start("integer_division")
	if seconds < 60:
		return "%ds" % seconds
	if seconds < 3600:
		return "%dm %ds" % [seconds / 60, seconds % 60]
	if seconds < 86400:
		return "%dh %dm" % [seconds / 3600, seconds / 60 % 60]
	return "%dd %dh" % [seconds / 86400, seconds / 3600 % 24]


static func size_text(bytes: float) -> String:
	if bytes < 1024.0:
		return "%d B" % roundi(bytes)
	if bytes < 1024.0 * 1024.0:
		return "%.1f KB" % (bytes / 1024.0)
	return "%.1f MB" % (bytes / (1024.0 * 1024.0))


static func _msec(value: int) -> String:
	return "%d ms" % value if value >= 0 else "– ms"


func _rate(messages: float, bytes: float) -> String:
	return tr("STATS_RATE") % [messages, size_text(bytes)]


func _add_title(key: String) -> void:
	var title := Label.new()
	title.text = key
	_rows.add_child(title)
	# The grid has two columns.
	_rows.add_child(Control.new())


func _add_row(key: String) -> void:
	var caption := Label.new()
	caption.text = key
	caption.theme_type_variation = &"MutedLabel"
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_child(caption)
	var value := Label.new()
	value.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	value.theme_type_variation = &"MutedLabel"
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rows.add_child(value)
	_values[key] = value
