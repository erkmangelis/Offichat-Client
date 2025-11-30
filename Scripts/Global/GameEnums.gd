class_name GameEnums

# Sunucudaki PacketId'ler ile BİREBİR aynı olmalı
enum PacketId {
	LOGIN = 1,
	MOVE = 2,
	REGISTER = 3,
	SPAWN = 4,
	CHAT = 5,
	DESPAWN = 6,
	HANDSHAKE = 100
}

# Sunucudaki AnimationState (byte)
enum AnimationState {
	IDLE = 0,
	WALK = 1,
	SIT = 2,
	RUN = 3
}

# Sunucudaki Direction (byte)
enum Direction {
	DOWN = 0,
	UP = 1,
	LEFT = 2,
	RIGHT = 3
}
