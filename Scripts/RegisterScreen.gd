extends Control

@onready var username_input = $Panel/VBoxContainer/UsernameInput
@onready var displayname_input = $Panel/VBoxContainer/DisplayNameInput
@onready var password_input = $Panel/VBoxContainer/PasswordInput
@onready var register_btn = $Panel/VBoxContainer/RegisterButton
@onready var back_btn = $Panel/VBoxContainer/BackButton
@onready var status_label = $Panel/VBoxContainer/StatusLabel

func _ready():
	register_btn.pressed.connect(_on_register_pressed)
	back_btn.pressed.connect(_on_back_pressed)
	
	# Network Sinyalleri
	Network.on_packet_received.connect(_on_packet_received)

func _on_back_pressed():
	# Login sahnesine geri dön
	get_tree().change_scene_to_file("res://Scenes/LoginScreen.tscn")

func _on_register_pressed():
	var user = username_input.text.strip_edges()
	var dname = displayname_input.text.strip_edges()
	var passw = password_input.text.strip_edges()
	
	if user == "" or passw == "":
		status_label.text = "Kullanıcı adı ve şifre zorunludur."
		status_label.modulate = Color.RED
		return
	
	if dname == "":
		dname = user # DisplayName boşsa kullanıcı adı olsun
	
	status_label.text = "Kayıt olunuyor..."
	register_btn.disabled = true
	
	# Varsayılan Görünüm (Dummy Data)
	# Server hata vermesin diye boş/varsayılan bir obje yolluyoruz.
	var default_appearance = {
		"anim": GameEnums.AnimationState.IDLE,
		"dir": GameEnums.Direction.DOWN,
		"color": 0 # İlerde kullanırız
	}
	
	# Register Paketi
	var payload = {
		"username": user,
		"password": passw,
		"displayname": dname,
		"appearance": default_appearance
	}
	
	Network.send_tcp(GameEnums.PacketId.REGISTER, payload)

func _on_packet_received(packet_id, payload):
	if packet_id == GameEnums.PacketId.REGISTER:
		# Artık payload bir Dictionary olarak gelecek { "Message": "Register OK" }
		
		if typeof(payload) == TYPE_DICTIONARY and payload.has("Message"):
			var msg = payload["Message"]
			print("Register Cevabı: ", msg)
			
			if "Register OK" in msg:
				status_label.text = "Kayıt Başarılı! Yönlendiriliyorsunuz..."
				status_label.modulate = Color.GREEN
				register_btn.disabled = true
				
				await get_tree().create_timer(2.0).timeout
				_on_back_pressed()
			else:
				status_label.text = msg
				status_label.modulate = Color.RED
				register_btn.disabled = false
		else:
			print("Beklenmeyen Register Cevabı: ", payload)
