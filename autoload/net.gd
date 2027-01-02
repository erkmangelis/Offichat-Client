extends Node
## The live connection to the office. Reconnects by itself until close() or a final close code.

## One message from the server. "t" names its type; see docs/protocol.md in the server repository.
signal message_received(message: Dictionary)
## The connection dropped and will be tried again.
signal connection_lost
## The connection is over. The reason is a translation key.
signal ended(reason: String)

const PROTOCOL_VERSION := 1

const _RETRY_SECONDS: Array[float] = [1.0, 2.0, 4.0, 8.0, 15.0]
const _INBOUND_BUFFER_BYTES := 1 << 20
const _FINAL_CLOSE_CODES: Dictionary[int, String] = {
	4001: "ENDED_SIGNED_OUT",
	4002: "ENDED_VERSION",
	4003: "ENDED_ELSEWHERE",
	4005: "ENDED_REMOVED",
	4006: "ENDED_NO_ACCESS",
	4007: "ENDED_OFFICE_CLOSED",
	4008: "ENDED_OFFICE_FULL",
}

## A frame this long means that the app was asleep.
const _ASLEEP_SECONDS := 1.0

var stats := ConnectionStats.new()

var _socket: WebSocketPeer
## The last connection, until the server knows that we left. Otherwise it would think that the connection broke.
var _closing: WebSocketPeer
var _office := 0
var _said_hello := false
var _attempt := 0
var _retry_in := 0.0
var _is_open := false


func _ready() -> void:
	set_process(false)


## Goes into an office. 0 is for the first office of the server.
func open(office := 0) -> void:
	_office = office
	_is_open = true
	_attempt = 0
	stats = ConnectionStats.new()
	_connect()


func close() -> void:
	if _socket != null:
		_socket.close()
		_closing = _socket
		_socket = null
	_is_open = false
	stats.handle_disconnected()


func send(type: String, fields: Dictionary = {}) -> void:
	if _socket == null or not _said_hello or _socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	fields["t"] = type
	var text := JSON.stringify(fields)
	if _socket.send_text(text) == OK:
		stats.count_out(text.to_utf8_buffer().size())


func _connect() -> void:
	_said_hello = false
	_socket = WebSocketPeer.new()
	# The welcome message carries the whole map, which is more than the default buffer holds.
	_socket.inbound_buffer_size = _INBOUND_BUFFER_BYTES
	set_process(true)
	if _socket.connect_to_url(Settings.socket_url()) != OK:
		_schedule_retry()


func _process(delta: float) -> void:
	if _closing != null:
		_closing.poll()
		if _closing.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			_closing = null
	if not _is_open:
		set_process(_closing != null)
		return
	if _socket == null:
		_retry_in -= delta
		if _retry_in <= 0.0:
			_connect()
		return

	if delta >= _ASLEEP_SECONDS:
		stats.forget_ping(Time.get_ticks_msec())
	_socket.poll()
	match _socket.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _said_hello:
				_said_hello = true
				var hello := {"version": PROTOCOL_VERSION, "token": Settings.token}
				if _office != 0:
					hello["office"] = _office
				send("hello", hello)
			_read_messages()
			_ping()
		WebSocketPeer.STATE_CLOSED:
			# What arrived just before the close still counts.
			_read_messages()
			if _socket != null:
				_handle_closed(_socket.get_close_code())


func _read_messages() -> void:
	# A handler may call close(), so look at the socket again each time.
	while _socket != null and _socket.get_available_packet_count() > 0:
		var packet := _socket.get_packet()
		stats.count_in(packet.size())
		var parsed: Variant = JSON.parse_string(packet.get_string_from_utf8())
		if parsed is not Dictionary:
			push_warning("Ignored a message that is not a JSON object.")
			continue
		if parsed.get("t") == "welcome":
			_attempt = 0
			stats.handle_connected(Time.get_ticks_msec())
		elif parsed.get("t") == "pong":
			stats.handle_pong(parsed, Time.get_ticks_msec())
			continue
		message_received.emit(parsed)


func _ping() -> void:
	var id := stats.next_ping(Time.get_ticks_msec())
	if id > 0:
		send("ping", {"id": id})


func _handle_closed(code: int) -> void:
	stats.handle_disconnected()
	if _FINAL_CLOSE_CODES.has(code):
		_socket = null
		_is_open = false
		ended.emit(_FINAL_CLOSE_CODES[code])
	else:
		_schedule_retry()


func _schedule_retry() -> void:
	_socket = null
	_retry_in = _RETRY_SECONDS[mini(_attempt, _RETRY_SECONDS.size() - 1)]
	_attempt += 1
	connection_lost.emit()
