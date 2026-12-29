class_name ConnectionStats
extends RefCounted
## Measures the connection: how long the server takes to answer, and how much goes back and forth.
## Net feeds it. Times are in milliseconds of the engine clock and passed in, so tests can set them.

enum Quality { NONE, GOOD, FAIR, POOR }

## A ping is sent this long after the previous answer.
const PING_EVERY_MSEC := 2000
const FAIR_FROM_MSEC := 120
const POOR_FROM_MSEC := 300

const _PINGS_KEPT := 30
const _RATE_WINDOW_MSEC := 5000

## When the server last let us in, or -1 while there is no connection.
var connected_at := -1
var reconnects := 0

## Totals since we signed in. They continue through reconnects.
var messages_in := 0
var messages_out := 0
var bytes_in := 0
var bytes_out := 0

## What the server said in its last answer.
var server_known := false
var server_uptime := 0
var server_queued := 0

var _pings: Array[int] = []
var _ping_id := 0
var _ping_sent_at := -1
var _next_ping_at := 0
var _was_connected := false
var _own_samples: Array[PackedInt64Array] = []
var _server_samples: Array[PackedInt64Array] = []


func handle_connected(now: int) -> void:
	if _was_connected:
		reconnects += 1
	_was_connected = true
	connected_at = now
	_pings.clear()
	_ping_sent_at = -1
	_next_ping_at = now
	server_known = false
	# The server may have restarted, which starts its totals again.
	_server_samples.clear()


func handle_disconnected() -> void:
	connected_at = -1
	_ping_sent_at = -1


func count_in(bytes: int) -> void:
	messages_in += 1
	bytes_in += bytes


func count_out(bytes: int) -> void:
	messages_out += 1
	bytes_out += bytes


## Returns the id to ping the server with, or 0 when it is not time yet. There is never more than one
## ping on its way.
func next_ping(now: int) -> int:
	if connected_at < 0 or _ping_sent_at >= 0 or now < _next_ping_at:
		return 0
	_ping_id += 1
	_ping_sent_at = now
	return _ping_id


func handle_pong(message: Dictionary, now: int) -> void:
	if int(message["id"]) != _ping_id or _ping_sent_at < 0:
		return
	_pings.append(now - _ping_sent_at)
	if _pings.size() > _PINGS_KEPT:
		_pings.pop_front()
	_ping_sent_at = -1
	_next_ping_at = now + PING_EVERY_MSEC

	var server: Dictionary = message["server"]
	server_known = true
	server_queued = int(message["queued"])
	server_uptime = int(server["uptime"])
	_add_sample(_server_samples, now, [
		int(server["messagesIn"]), int(server["messagesOut"]), int(server["bytesIn"]), int(server["bytesOut"])])


## The app slept, as a browser tab in the background does. The answer to a ping sent before that waited
## for us and not for the network, so ask again.
func forget_ping(now: int) -> void:
	_ping_sent_at = -1
	_next_ping_at = now


## The last ping, or how long we have been waiting when the next answer already takes longer. -1 when
## nothing has been measured.
func ping(now: int) -> int:
	var waiting := now - _ping_sent_at if _ping_sent_at >= 0 else -1
	if _pings.is_empty():
		return waiting if waiting >= POOR_FROM_MSEC else -1
	return maxi(_pings.back(), waiting)


func has_pings() -> bool:
	return not _pings.is_empty()


func lowest_ping() -> int:
	return _pings.min()


func highest_ping() -> int:
	return _pings.max()


func average_ping() -> int:
	var sum := 0
	for value in _pings:
		sum += value
	return roundi(float(sum) / _pings.size())


## How much one ping differs from the next on average. High values feel like stutter.
func jitter() -> int:
	if _pings.size() < 2:
		return 0
	var sum := 0
	for i in range(1, _pings.size()):
		sum += absi(_pings[i] - _pings[i - 1])
	return roundi(float(sum) / (_pings.size() - 1))


func quality(now: int) -> Quality:
	var value := ping(now)
	if connected_at < 0 or value < 0:
		return Quality.NONE
	if value >= POOR_FROM_MSEC:
		return Quality.POOR
	return Quality.FAIR if value >= FAIR_FROM_MSEC else Quality.GOOD


## Call this regularly; rates are measured between the calls.
func sample(now: int) -> void:
	_add_sample(_own_samples, now, [messages_in, messages_out, bytes_in, bytes_out])


## Per second over the last few seconds: messages in and out, then bytes in and out.
func own_rates() -> PackedFloat64Array:
	return _rates(_own_samples)


## The same for all clients of the server together, seen from the server.
func server_rates() -> PackedFloat64Array:
	return _rates(_server_samples)


static func _add_sample(samples: Array[PackedInt64Array], now: int, totals: Array[int]) -> void:
	samples.append(PackedInt64Array([now] + totals))
	while samples.size() > 2 and samples[1][0] <= now - _RATE_WINDOW_MSEC:
		samples.pop_front()


static func _rates(samples: Array[PackedInt64Array]) -> PackedFloat64Array:
	var rates := PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
	if samples.size() < 2:
		return rates
	var first := samples[0]
	var last := samples[-1]
	var seconds := (last[0] - first[0]) / 1000.0
	if seconds > 0.0:
		for i in rates.size():
			rates[i] = (last[i + 1] - first[i + 1]) / seconds
	return rates
