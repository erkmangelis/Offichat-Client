extends CharacterBody2D

class_name Player

# --- REFERANSLAR ---
@onready var label = $NameLabel
@onready var sprite = $Sprite2D

# --- STATE ---
var id: int = 0
var is_local: bool = false # Bu karakter ben miyim?
var display_name: String = ""

# --- HAREKET AYARLARI ---
const SPEED = 200.0
var last_move_time = 0
var move_interval = 50 # Ms (Saniyede 20 kez sunucuya gönderir)

# --- REMOTE (Diğer Oyuncu) DEĞİŞKENLERİ ---
var target_pos: Vector2 = Vector2.ZERO # Sunucudan gelen hedef nokta
var last_pos: Vector2 = Vector2.ZERO   # Interpolasyon için önceki nokta
var interpolation_factor: float = 0.0

func _ready():
	label.text = display_name
	target_pos = position # Başlangıçta hedef olduğumuz yerdir
	last_pos = position

func setup(p_id: int, p_name: String, p_is_local: bool, p_pos: Vector2):
	id = p_id
	display_name = p_name
	is_local = p_is_local
	position = p_pos
	target_pos = p_pos
	
	if label: label.text = display_name
	
	# Eğer local oyuncuysak kamera bize odaklansın
	if is_local:
		var cam = Camera2D.new()
		add_child(cam)
		cam.make_current()

func _physics_process(delta):
	if is_local:
		_handle_local_movement()
	else:
		_handle_remote_movement(delta)

# --- LOCAL OYUNCU (SEN) ---
func _handle_local_movement():
	# 1. Tuşları Oku
	var input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	velocity = input_dir * SPEED
	
	# 2. Hareketi Uygula (Client-Side Prediction: Anında hareket et)
	move_and_slide()
	
	# 3. Sunucuya Gönder (Belirli aralıklarla)
	var now = Time.get_ticks_msec()
	if now - last_move_time > move_interval:
		# Sadece hareket varsa veya durduysa gönder
		if velocity.length() > 0 or last_move_time == 0: 
			_send_move_packet()
			last_move_time = now

func _send_move_packet():
	# Animasyon Durumu (Enum Kullanımı)
	var anim = GameEnums.AnimationState.IDLE
	if velocity.length() > 0: 
		anim = GameEnums.AnimationState.WALK
	
	# Yön Belirleme (Enum Kullanımı)
	# Basit 4 yön mantığı (Velocity'e göre)
	var dir = GameEnums.Direction.DOWN
	
	if abs(velocity.x) > abs(velocity.y):
		# Yatay hareket baskın
		if velocity.x > 0: dir = GameEnums.Direction.RIGHT
		else: dir = GameEnums.Direction.LEFT
	else:
		# Dikey hareket baskın
		if velocity.y > 0: dir = GameEnums.Direction.DOWN
		else: dir = GameEnums.Direction.UP
	
	# Payload
	var payload = {
		"X": position.x,
		"Y": position.y,
		"Anim": anim,
		"Direction": dir
	}
	
	Network.send_udp(GameEnums.PacketId.MOVE, payload)

# --- REMOTE OYUNCU (DİĞERLERİ) ---
func _handle_remote_movement(delta):
	# Interpolasyon: Hedefe doğru yumuşakça kay
	# Basit bir Lerp kullanıyoruz. Daha gelişmişi için buffer gerekir.
	position = position.lerp(target_pos, delta * 10)

# Sunucudan gelen hareket verisi
func update_remote_position(new_pos: Vector2, _anim: int, _dir: int):
	target_pos = new_pos
	# Animasyon ve yönü burada güncelleyeceğiz (Sprite flip vb.)
