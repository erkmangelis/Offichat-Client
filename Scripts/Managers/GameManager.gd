extends Node

# Sahnedeki oyuncu nesneleri { PlayerId: PlayerNode }
var players = {}
var my_player_id = 0

# Bekleyen spawn istekleri (Sahne yüklenmemişse buraya atacağız)
var spawn_queue = []

# Oyuncuların ekleneceği ana düğüm
var world_container: Node2D = null

func _ready():
	Network.on_packet_received.connect(_on_packet_received)
	Network.on_udp_packet_received.connect(_on_udp_packet_received)

# World sahnesi açıldığında bu fonksiyonu çağıracak
func set_world_container(container):
	world_container = container
	print("[GameManager] World container ayarlandı. Kuyruk işleniyor...")
	
	# Kuyrukta bekleyen oyuncuları yarat
	for data in spawn_queue:
		_spawn_player_instance(data)
	spawn_queue.clear()

func _on_packet_received(packet_id, payload):
	if packet_id == GameEnums.PacketId.SPAWN:
		_handle_spawn(payload)

func _on_udp_packet_received(packet_id, payload):
	if packet_id == GameEnums.PacketId.MOVE:
		_update_player_position(payload)

# Spawn isteği geldiğinde
func _handle_spawn(data):
	# Eğer dünya hazırsa direkt yarat
	if world_container != null:
		_spawn_player_instance(data)
	else:
		# Dünya hazır değilse sıraya al
		print("[GameManager] Dünya hazır değil, oyuncu kuyruğa alındı: ", data["DisplayName"])
		spawn_queue.append(data)

# Gerçek Yaratma Fonksiyonu
func _spawn_player_instance(data):
	var p_id = int(data["PlayerId"])
	
	if players.has(p_id): return
	
	print("[GameManager] Spawn Ediliyor: ", data["DisplayName"])
	
	var player_scene = preload("res://Scenes/Player.tscn")
	var player_node = player_scene.instantiate()
	
	world_container.add_child(player_node)
	
	var is_me = (p_id == my_player_id)
	
	# Sunucudan gelen X ve Y verisi float olabilir, Vector2'ye çevir
	var pos_x = float(data["X"])
	var pos_y = float(data["Y"])
	var pos = Vector2(pos_x, pos_y)
	
	player_node.setup(p_id, data["DisplayName"], is_me, pos)
	
	players[p_id] = player_node

func _update_player_position(data):
	var p_id = int(data["PlayerId"])
	if p_id == my_player_id: return
	
	if players.has(p_id):
		var player_node = players[p_id]
		var new_pos = Vector2(float(data["X"]), float(data["Y"]))
		
		# Animasyon ve Yön verilerini de alalım (Sunucudan int geliyor)
		var anim = int(data["Anim"])
		var dir = int(data["Direction"])
		
		player_node.update_remote_position(new_pos, anim, dir)
