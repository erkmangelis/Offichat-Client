extends Control

@onready var chat_display = $Panel/VBoxContainer/RichTextLabel
@onready var input_box = $Panel/VBoxContainer/LineEdit

func _ready():
	# Enter tuşuna basılınca mesajı gönder
	input_box.text_submitted.connect(_on_text_submitted)
	
	# Network'ten gelen paketleri dinle
	Network.on_packet_received.connect(_on_packet_received)
	
	_add_message("System", "Sohbete hoşgeldiniz! Global mesaj için yazıp Enter'a basın.", "System")

func _on_text_submitted(text: String):
	if text.strip_edges() == "": return
	
	# Input'u temizle
	input_box.clear()
	
	# --- KOMUT AYRIŞTIRMA (/w isim mesaj) ---
	var target_id = 0 # 0 = Global
	var message = text
	
	if text.begins_with("/w ") or text.begins_with("/pm "):
		# Örnek: "/w Erkam Selam naber?"
		var parts = text.split(" ", true, 2) # ["/w", "Erkam", "Selam naber?"]
		
		if parts.size() >= 3:
			var target_name = parts[1]
			message = parts[2]
			
			# İsmi ID'ye çevirmemiz lazım (GameManager listesinden)
			var found_id = _find_player_id_by_name(target_name)
			
			if found_id != -1:
				target_id = found_id
			else:
				_add_message("System", "Oyuncu bulunamadı: " + target_name, "Error")
				return
		else:
			_add_message("System", "Kullanım: /w [OyuncuAdı] [Mesaj]", "Error")
			return

	# --- SUNUCUYA GÖNDER ---
	# Payload: { "Message": "...", "TargetPlayerId": 0 veya ID }
	# İstemci "Kimden" bilgisini göndermez, sunucu zaten bilir.
	var payload = {
		"Message": message,
		"TargetPlayerId": target_id
	}
	
	Network.send_tcp(GameEnums.PacketId.CHAT, payload)

func _on_packet_received(packet_id, payload):
	if packet_id == GameEnums.PacketId.CHAT:
		# Gelen Paket: { "SenderPlayerId": 5, "Message": "...", "Type": "Global" }
		
		var sender_id = int(payload["SenderPlayerId"])
		var msg = payload["Message"]
		var type = payload["Type"] # "Global", "Private", "PrivateSent", "System"
		
		var sender_name = "Unknown"
		
		# ID'den İsmi Bul
		if sender_id == 0:
			sender_name = "System"
		elif sender_id == Game.my_player_id:
			sender_name = "Ben"
		elif Game.players.has(sender_id):
			# GameManager'daki listeden oyuncu node'una erişip ismini alıyoruz
			sender_name = Game.players[sender_id].display_name
		else:
			sender_name = "Ghost" # Listede olmayan biri (Senkron hatası)
			
		_add_message(sender_name, msg, type)

func _add_message(sender, msg, type):
	var color = "white"
	var prefix = ""
	
	match type:
		"Global":
			color = "#ffffff" # Beyaz
		"Private": # Bana gelen PM
			color = "#ff79c6" # Pembe
			prefix = "[PM] "
		"PrivateSent": # Benim attığım PM
			color = "#bd93f9" # Mor
			prefix = "(To " + sender + ") " # Sender burada alıcı ismidir aslında
			sender = "Ben" 
		"System":
			color = "#ff5555" # Kırmızı
		"Error":
			color = "#ff0000" # Koyu Kırmızı
	
	# BBCode ile formatla: [color=red]Isim:[/color] Mesaj
	var formatted = "[color=%s]%s%s:[/color] %s" % [color, prefix, sender, msg]
	
	if type == "System" or type == "Error":
		formatted = "[color=%s][System]: %s[/color]" % [color, msg]
		
	chat_display.append_text(formatted + "\n")

# --- YARDIMCI: İSİMDEN ID BULMA ---
func _find_player_id_by_name(p_name: String) -> int:
	# GameManager'daki oyuncu listesini tara
	for pid in Game.players:
		var p_node = Game.players[pid]
		if p_node.display_name.to_lower() == p_name.to_lower():
			return pid
	return -1
