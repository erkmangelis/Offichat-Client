extends TestCase
## Measures a made-up connection.

var _stats := ConnectionStats.new()


func _pong(id: int, now: int, messages_in := 0) -> void:
	_stats.handle_pong({"t": "pong", "id": float(id), "queued": 3.0, "server": {
		"uptime": 90.0, "messagesIn": float(messages_in), "messagesOut": 0.0, "bytesIn": 0.0, "bytesOut": 0.0,
	}}, now)


## Sends a ping and answers it after the given time. Returns when the answer came.
func _measure(now: int, msec: int, messages_in := 0) -> int:
	_pong(_stats.next_ping(now), now + msec, messages_in)
	return now + msec


func test_pings_only_while_connected_and_one_at_a_time() -> void:
	check_equal(_stats.next_ping(0), 0, "not connected")
	_stats.handle_connected(1000)
	var id := _stats.next_ping(1000)
	check(id > 0, "pings at once")
	check_equal(_stats.next_ping(60000), 0, "still waiting")
	_pong(id, 60000)
	check_equal(_stats.next_ping(60001), 0, "too soon")
	check(_stats.next_ping(60000 + ConnectionStats.PING_EVERY_MSEC) > id, "next one")


func test_summarises_pings() -> void:
	_stats.handle_connected(0)
	check_equal(_stats.ping(0), -1, "nothing measured")
	var now := 0
	for msec: int in [40, 60, 50]:
		now = _measure(now, msec) + ConnectionStats.PING_EVERY_MSEC
	check_equal(_stats.ping(now), 50)
	check_equal([_stats.lowest_ping(), _stats.average_ping(), _stats.highest_ping()], [40, 50, 60])
	check_equal(_stats.jitter(), 15)
	check_equal(_stats.quality(now), ConnectionStats.Quality.GOOD)
	check_equal([_stats.server_queued, _stats.server_uptime], [3, 90])


func test_a_late_answer_shows_before_it_arrives() -> void:
	_stats.handle_connected(0)
	var now := _measure(0, 40) + ConnectionStats.PING_EVERY_MSEC
	_stats.next_ping(now)
	check_equal(_stats.ping(now + 900), 900)
	check_equal(_stats.quality(now + 900), ConnectionStats.Quality.POOR)


func test_sleeping_does_not_count_as_a_slow_network() -> void:
	_stats.handle_connected(0)
	var id := _stats.next_ping(0)
	_stats.forget_ping(50000)
	_pong(id, 50000)
	check(not _stats.has_pings(), "the old answer is ignored")
	check(_stats.next_ping(50000) > id, "asks again")


func test_rates_look_at_the_last_seconds() -> void:
	for second in 20:
		_stats.sample(second * 1000)
		for i in (10 if second >= 10 else 0):
			_stats.count_in(100)
	var rates := _stats.own_rates()
	check_equal(rates[0], 10.0, "messages in")
	check_equal(rates[2], 1000.0, "bytes in")
	check_equal(rates[1], 0.0, "messages out")


func test_a_reconnect_is_counted_and_a_restarted_server_gives_no_negative_rate() -> void:
	_stats.handle_connected(0)
	_measure(0, 40, 5000)
	_stats.handle_disconnected()
	check_equal(_stats.quality(100), ConnectionStats.Quality.NONE)
	_stats.handle_connected(10000)
	check_equal(_stats.reconnects, 1)
	var now := _measure(10000, 40, 10) + ConnectionStats.PING_EVERY_MSEC
	_measure(now, 40, 14)
	check(_stats.server_rates()[0] > 0.0, "rate after a restart")


func test_texts() -> void:
	check_equal(ConnectionPanel.duration(42), "42s")
	check_equal(ConnectionPanel.duration(310), "5m 10s")
	check_equal(ConnectionPanel.duration(11100), "3h 5m")
	check_equal(ConnectionPanel.duration(187200), "2d 4h")
	check_equal(ConnectionPanel.size_text(512), "512 B")
	check_equal(ConnectionPanel.size_text(1536), "1.5 KB")
	check_equal(ConnectionPanel.size_text(3 * 1024 * 1024), "3.0 MB")
