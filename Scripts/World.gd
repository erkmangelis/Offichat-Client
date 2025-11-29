extends Node2D

func _ready():
	# GameManager'a "Oyuncuları buraya (self) ekle" diyoruz
	Game.set_world_container(self)
	
	if not Network._is_connected:
		print("Test modu: Sunucuya bağlı değil.")
