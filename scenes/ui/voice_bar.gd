class_name VoiceBar
extends VBoxContainer
## The panels around voice: captions, calls, knocks, the settings and who hears us. The buttons for it are in Hotbar
## inside the game, and in VoiceDock in the quick interface. Hidden where there is no voice.

@onready var _talk: TalkPanel = %Talk
@onready var _settings: Control = %Settings


func _ready() -> void:
	Voice.changed.connect(_refresh)
	Office.entered.connect(_refresh)
	_refresh()


func _refresh() -> void:
	visible = Voice.is_available()
	if not Voice.connected:
		close()


## Whether there was something to close.
func close() -> bool:
	var was_open := _settings.visible or _talk.visible
	_settings.hide()
	_talk.hide()
	return was_open


func toggle_settings() -> void:
	_talk.hide()
	_settings.visible = not _settings.visible


func toggle_talk() -> void:
	_settings.hide()
	_talk.visible = not _talk.visible
