class_name TestCase
extends RefCounted

var tree: SceneTree
var failures := PackedStringArray()


func set_up() -> void:
	pass


func tear_down() -> void:
	pass


func check(condition: bool, what: String) -> void:
	if not condition:
		failures.append(what)


func check_equal(actual: Variant, expected: Variant, what := "value") -> void:
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("%s: expected %s, got %s" % [what, expected, actual])


func frames(count: int) -> void:
	for i in count:
		await tree.process_frame


func load_json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))
