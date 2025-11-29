extends Button

func _pressed():
	# Network manager'a bağlan emri veriyoruz
	Network.connect_to_server()

func _ready():
	# Bağlantı başarılı olursa konsola yazsın
	Network.on_connected.connect(_on_connected)

func _on_connected():
	text = "Bağlandı!"
