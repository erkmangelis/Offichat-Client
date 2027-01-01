extends Node
## Where the server is, and the few things that are remembered between runs.

const _PATH := "user://settings.cfg"
const _SERVER_ARGUMENT := "--server="

var server_url: String = _find_server_url()

var token: String:
	set(value):
		token = value
		_save("session", "token", value)

## Which interface people like: "game" for walking around, or "quick" for lists with the game in a corner.
var view: String:
	set(value):
		view = value
		_save("ui", "view", value)

var _file := ConfigFile.new()


func _ready() -> void:
	# A missing file is normal: nothing has been saved yet.
	_file.load(_PATH)
	token = _file.get_value("session", "token", "")
	# The quick interface fits on a phone that is held upright, and the game's doesn't.
	view = _file.get_value("ui", "view", "quick" if ScreenFit.is_narrow(get_window()) else "game")
	# For letters that our own font doesn't have.
	for path: String in ["res://assets/fonts/figtree.ttf", "res://assets/fonts/figtree_bold.ttf"]:
		(load(path) as FontFile).fallbacks = [ThemeDB.fallback_font]
	var locale: String = _file.get_value("ui", "locale", "")
	if locale != "":
		TranslationServer.set_locale(locale)


func toggle_language() -> void:
	var locale := "en" if TranslationServer.get_locale().begins_with("tr") else "tr"
	TranslationServer.set_locale(locale)
	_save("ui", "locale", locale)


func socket_url() -> String:
	# "http" becomes "ws" and "https" becomes "wss".
	return "ws" + server_url.trim_prefix("http") + "/ws"


func _save(section: String, key: String, value: String) -> void:
	if _file.get_value(section, key, "") == value:
		return
	_file.set_value(section, key, value)
	_file.save(_PATH)


## The browser build always talks to the server that served it. Elsewhere, "-- --server=https://…" on
## the command line wins over the "offichat/server_url" project setting.
static func _find_server_url() -> String:
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("window.location.origin"))
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(_SERVER_ARGUMENT):
			return argument.trim_prefix(_SERVER_ARGUMENT).trim_suffix("/")
	return str(ProjectSettings.get_setting("offichat/server_url")).trim_suffix("/")
