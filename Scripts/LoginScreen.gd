extends Control

@onready var username_input = $Panel/VBoxContainer/UsernameInput
@onready var password_input = $Panel/VBoxContainer/PasswordInput
@onready var login_btn = $Panel/VBoxContainer/LoginButton
@onready var status_label = $Panel/VBoxContainer/StatusLabel
@onready var goto_register_btn = $Panel/VBoxContainer/GoToRegisterButton

func _ready():
	login_btn.pressed.connect(_on_login_pressed)
	goto_register_btn.pressed.connect(_on_goto_register_pressed)
	
	# Network Sinyallerini Bağla
	Network.on_connected.connect(_on_connected)
	Network.on_disconnected.connect(_on_disconnected)
	Network.on_packet_received.connect(_on_packet_received)
	
	# Eğer bağlı değilsek bağlan
	if not Network._is_connected:
		status_label.text = "Sunucuya bağlanılıyor..."
		login_btn.disabled = true
		Network.connect_to_server()
	else:
		_on_connected()

func _on_connected():
	status_label.text = "Sunucuya bağlı."
	status_label.modulate = Color.GREEN
	login_btn.disabled = false

func _on_disconnected():
	status_label.text = "Bağlantı yok!"
	status_label.modulate = Color.RED
	login_btn.disabled = true

func _on_login_pressed():
	var user = username_input.text.strip_edges()
	var passw = password_input.text.strip_edges()
	
	if user == "" or passw == "":
		status_label.text = "Lütfen bilgileri doldurun."
		status_label.modulate = Color.YELLOW
		return
	
	status_label.text = "Giriş yapılıyor..."
	login_btn.disabled = true
	
	# Server'a Login Paketi Gönder
	Network.send_tcp(GameEnums.PacketId.LOGIN, {
		"username": user,
		"password": passw
	})

func _on_goto_register_pressed():
	# Register sahnesine geçiş
	get_tree().change_scene_to_file("res://Scenes/RegisterScreen.tscn")

func _on_packet_received(packet_id, payload):
	if packet_id == GameEnums.PacketId.LOGIN:
		if typeof(payload) == TYPE_DICTIONARY:
			if payload.has("Message") and payload["Message"] == "Login OK":
				status_label.text = "Giriş Başarılı!"
				status_label.modulate = Color.GREEN
				
				# 1. Kendi ID'mizi Game Manager'a kaydedelim
				var my_id = int(payload["PlayerId"])
				Game.my_player_id = my_id
				
				# 2. KENDİ KARAKTERİMİZİ OLUŞTURMA EMRİ (Eksik olan kısım buydu!)
				# Login paketindeki verilerle sahte bir Spawn verisi hazırlıyoruz.
				var my_spawn_data = {
					"PlayerId": my_id,
					"DisplayName": payload["DisplayName"],
					"X": 0, "Y": 0, # Başlangıç noktası (0,0)
					"Anim": GameEnums.AnimationState.IDLE,
					"Direction": GameEnums.Direction.DOWN
				}
				
				# Game Manager'a "Beni kuyruğa ekle, sahne açılınca yarat" diyoruz
				Game._handle_spawn(my_spawn_data)
				
				# 3. Sahne Değiştir
				print("Giriş Başarılı! Dünya yükleniyor...")
				get_tree().change_scene_to_file("res://Scenes/World.tscn")
				
			elif payload.has("Error") and payload["Error"] == true:
				# Hata mesajı (String veya Error objesi)
				login_btn.disabled = false
				status_label.text = "Giriş Başarısız!"
				status_label.modulate = Color.RED
				print("Login Hatası: ", payload)
