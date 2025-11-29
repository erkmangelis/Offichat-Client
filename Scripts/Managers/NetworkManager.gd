extends Node

# --- SİNYALLER ---
signal on_connected
signal on_disconnected
signal on_packet_received(packet_id, payload) # TCP paketleri
signal on_udp_packet_received(packet_id, payload) # UDP (Move) paketleri

# --- AYARLAR ---
const SERVER_IP = "127.0.0.1"
const TCP_PORT = 9000
const UDP_PORT = 9001

# --- NETWORK DEĞİŞKENLERİ ---
var _tcp: StreamPeerTCP = StreamPeerTCP.new()
var _udp: PacketPeerUDP = PacketPeerUDP.new()
var _is_connected: bool = false
var _session_id: int = 0 

func _ready():
	set_process(false)

func _process(_delta):
	_handle_tcp()
	_handle_udp()

# --- BAĞLANTI YÖNETİMİ ---
func connect_to_server():
	print("[Network] Sunucuya bağlanılıyor (TCP)...")
	var err = _tcp.connect_to_host(SERVER_IP, TCP_PORT)
	
	if err != OK:
		print("[Network] Bağlantı başarısız! Hata kodu: ", err)
		return
	
	_udp.bind(0) 
	_is_connected = false
	set_process(true)

func disconnect_from_server():
	_tcp.disconnect_from_host()
	_udp.close()
	_is_connected = false
	_session_id = 0
	set_process(false)
	emit_signal("on_disconnected")
	print("[Network] Bağlantı kesildi.")

# --- TCP LOOP ---
func _handle_tcp():
	_tcp.poll()
	var status = _tcp.get_status()
	
	if status == StreamPeerTCP.STATUS_CONNECTED:
		if not _is_connected:
			_is_connected = true
			print("[Network] TCP Bağlantısı Başarılı!")
			emit_signal("on_connected")
		
		var bytes_available = _tcp.get_available_bytes()
		if bytes_available > 0:
			var response = _tcp.get_data(bytes_available)
			if response[0] == OK:
				_process_incoming_tcp_data(response[1])
				
	elif status == StreamPeerTCP.STATUS_ERROR or status == StreamPeerTCP.STATUS_NONE:
		if _is_connected:
			print("[Network] TCP Bağlantısı koptu!")
			disconnect_from_server()

# --- UDP LOOP ---
func _handle_udp():
	if _udp.get_available_packet_count() > 0:
		var packet = _udp.get_packet()
		_parse_udp_packet(packet)

# --- PAKET GÖNDERME (TCP - Manuel Big Endian) ---
func send_tcp(packet_id: int, payload_dict: Dictionary):
	if not _is_connected: return
	
	var json_str = JSON.stringify(payload_dict)
	var payload_bytes = json_str.to_utf8_buffer()
	
	# Header: Length(2) + ID(1) + Flags(1) + Session(4) = 8 Byte
	var total_len = 1 + 1 + 4 + payload_bytes.size()
	
	var buffer = StreamPeerBuffer.new()
	
	# 1. Length (u16) -> Manuel Big Endian
	buffer.put_u8((total_len >> 8) & 0xFF)
	buffer.put_u8(total_len & 0xFF)
	
	# 2. Packet ID & Flags
	buffer.put_u8(packet_id)
	buffer.put_u8(0)
	
	# 3. Session ID (u32) -> Manuel Big Endian
	buffer.put_u8((_session_id >> 24) & 0xFF)
	buffer.put_u8((_session_id >> 16) & 0xFF)
	buffer.put_u8((_session_id >> 8) & 0xFF)
	buffer.put_u8(_session_id & 0xFF)
	
	# 4. Payload (DÜZELTİLEN KISIM)
	# buffer.data_array.append_array(...) YANLIŞTI
	buffer.put_data(payload_bytes) # DOĞRUSU BU
	
	# Gönder
	_tcp.put_data(buffer.data_array)

# --- PAKET GÖNDERME (UDP - Manuel Big Endian) ---
func send_udp(packet_id: int, payload_dict: Dictionary):
	var json_str = JSON.stringify(payload_dict)
	var payload_bytes = json_str.to_utf8_buffer()
	
	var buffer = StreamPeerBuffer.new()
	
	# 1. Packet ID & Flags
	buffer.put_u8(packet_id)
	buffer.put_u8(0)
	
	# 2. Session ID (u32)
	buffer.put_u8((_session_id >> 24) & 0xFF)
	buffer.put_u8((_session_id >> 16) & 0xFF)
	buffer.put_u8((_session_id >> 8) & 0xFF)
	buffer.put_u8(_session_id & 0xFF)
	
	# 3. Sequence (u16)
	var seq = 0
	buffer.put_u8((seq >> 8) & 0xFF)
	buffer.put_u8(seq & 0xFF)
	
	# 4. Timestamp (u32)
	var time = Time.get_ticks_msec()
	buffer.put_u8((time >> 24) & 0xFF)
	buffer.put_u8((time >> 16) & 0xFF)
	buffer.put_u8((time >> 8) & 0xFF)
	buffer.put_u8(time & 0xFF)
	
	# 5. Payload (DÜZELTİLEN KISIM)
	buffer.put_data(payload_bytes) # Doğrusu
	
	_udp.set_dest_address(SERVER_IP, UDP_PORT)
	_udp.put_packet(buffer.data_array)

# --- GELEN VERİYİ AYRIŞTIRMA (TCP - Manuel Big Endian Okuma) ---
func _process_incoming_tcp_data(data: PackedByteArray):
	var cursor = 0
	var total_size = data.size()
	
	while cursor < total_size:
		# Header en az 8 byte olmalı
		if (total_size - cursor) < 8: break 
		
		# 1. Length (u16)
		var len_high = data[cursor]
		var len_low = data[cursor + 1]
		var length = (len_high << 8) | len_low
		cursor += 2
		
		# 2. Packet ID & Flags
		var packet_id = data[cursor]
		var _flags = data[cursor + 1]
		cursor += 2
		
		# 3. Session ID (u32)
		var s1 = data[cursor]
		var s2 = data[cursor + 1]
		var s3 = data[cursor + 2]
		var s4 = data[cursor + 3]
		var session_id = (s1 << 24) | (s2 << 16) | (s3 << 8) | s4
		cursor += 4
		
		# Session ID Yakalama
		if _session_id == 0 and session_id != 0:
			_session_id = session_id
			print("[Network] Session ID tanımlandı: ", _session_id)
			_start_udp_handshake()
		
		# Payload Boyutu (Total Length - Header(6))
		# Header boyutu Length alanı hariç 6 byte'tır (ID+Flag+Session)
		var payload_size = length - 6
		
		if (total_size - cursor) < payload_size:
			print("[Network] Eksik paket, bekleniyor...")
			break
			
		# Payload Okuma
		var payload_bytes = data.slice(cursor, cursor + payload_size)
		cursor += payload_size
		
		var json_str = payload_bytes.get_string_from_utf8()
		var json = JSON.new()
		
		if json.parse(json_str) == OK:
			emit_signal("on_packet_received", packet_id, json.data)
		else:
			print("[Network] JSON Parse Hatası: ", json.get_error_message())

# --- GELEN VERİYİ AYRIŞTIRMA (UDP - Manuel Big Endian Okuma) ---
func _parse_udp_packet(data: PackedByteArray):
	if data.size() < 12: return
	
	# Header'ı atla (12 byte), sadece Payload'ı al
	var payload_bytes = data.slice(12)
	var json_str = payload_bytes.get_string_from_utf8()
	
	var packet_id = data[0]
	
	var json = JSON.new()
	if json.parse(json_str) == OK:
		emit_signal("on_udp_packet_received", packet_id, json.data)

# --- UDP HANDSHAKE ---
func _start_udp_handshake():
	send_udp(GameEnums.PacketId.HANDSHAKE, {})
