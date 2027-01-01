extends SceneTree
## Runs every test_*.gd next to this file:
##   godot --headless --import
##   godot --headless --script res://tests/run_tests.gd
## A test is a method that starts with "test_" on a script that extends TestCase.

const _DIRECTORY := "res://tests/"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var failures := 0
	var count := 0
	for file in DirAccess.get_files_at(_DIRECTORY):
		if not (file.begins_with("test_") and file.ends_with(".gd")) or file == "test_case.gd":
			continue
		var script: GDScript = load(_DIRECTORY + file)
		if script == null or not script.can_instantiate():
			printerr("FAILED to load ", file)
			failures += 1
			continue
		for method in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			var test: TestCase = script.new()
			test.tree = self
			test.set_up()
			await test.call(method_name)
			test.tear_down()
			count += 1
			for failure in test.failures:
				printerr("FAILED %s %s: %s" % [file, method_name, failure])
			failures += test.failures.size()
	print("%d tests, %d failures" % [count, failures])
	for player: AudioStreamPlayer in root.get_node("Sounds").get_children():
		player.stop()
	# The audio thread lets go of them a little later.
	await create_timer(0.2).timeout
	# Finding no tests is a failure too.
	quit(0 if failures == 0 and count > 0 else 1)
