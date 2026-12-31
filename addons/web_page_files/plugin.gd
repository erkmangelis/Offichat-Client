@tool
extends EditorPlugin
## Copies the scripts that web/shell.html loads next to every web export, because Godot itself only
## exports the page.

var _exporter := _Exporter.new()


func _enter_tree() -> void:
	add_export_plugin(_exporter)


func _exit_tree() -> void:
	remove_export_plugin(_exporter)


class _Exporter:
	extends EditorExportPlugin

	const _FILES: Array[String] = [
		"voice.js", "screen_view.js", "camera_view.js", "recorder.js", "captions.js", "web_game.js",
		"vendor/livekit-client-2.26.3.js", "vendor/livekit-client-2.26.3.e2ee.worker.js",
		"vendor/livekit-client-LICENSE.txt",
		"vendor/background-blur-0.9.1/background-blur.js", "vendor/background-blur-0.9.1/vision_wasm_internal.js",
		"vendor/background-blur-0.9.1/vision_wasm_internal.wasm",
		"vendor/background-blur-0.9.1/selfie_segmenter.bin", "vendor/background-blur-0.9.1/README.txt",
		"vendor/background-blur-0.9.1/LICENSE.txt",
	]
	## Everything in these goes along.
	const _FOLDERS: Array[String] = ["games/2048", "games/2048/js", "games/2048/style", "games/2048/style/fonts"]


	func _get_name() -> String:
		return "WebPageFiles"


	func _export_begin(features: PackedStringArray, _is_debug: bool, path: String, _flags: int) -> void:
		if not features.has("web"):
			return
		var folder := path.get_base_dir()
		if folder.is_relative_path():
			folder = ProjectSettings.globalize_path("res://").path_join(folder)
		var files := _FILES.duplicate()
		for source in _FOLDERS:
			for file in DirAccess.get_files_at("res://web/" + source):
				files.append(source.path_join(file))
		for file: String in files:
			var target := folder.path_join(file)
			DirAccess.make_dir_recursive_absolute(target.get_base_dir())
			var error := DirAccess.copy_absolute(ProjectSettings.globalize_path("res://web/" + file), target)
			if error != OK:
				push_error("Could not copy %s: %s" % [file, error_string(error)])
