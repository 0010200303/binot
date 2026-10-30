# headless test runner
# usage from console:
#	godot --headless --path godot-project --script res://tests/run_tests.gd
#
# optional filter:
#	godot --headless --path godot-project --script res://tests/run_tests.gd -- --filter=strings
#
# exits with error code 0 if every test has passed, 1 otherwise
extends SceneTree

const TEST_DIR := "res://tests"
const FRAMEWORK_PATH := "res://tests/framework.gd"

var _suite_count: int = 0
var _test_count: int = 0
var _passed: int = 0
var _failed: int = 0
var _all_failures: Array[Dictionary] = []

func _initialize() -> void:
	var filter := _parse_filter()
	var paths := _collect_suites()

	print("Binot test runner - Godot %s" % Engine.get_version_info()["string"])
	print("Found %d test suite(s)%s" % [paths.size(), "" if filter.is_empty() else " (filter: %s)" % filter])
	print("")

	for path in paths:
		var script = load(path)
		if script == null:
			_failed += 1
			_all_failures.append({
				"test": path,
				"message": "could not load suite",
			})
			print("FAIL  could not load suite %s" % path)
			continue

		var test_names := _collect_test_names(script)
		if test_names.is_empty():
			print("SKIP  %s (no test_* methods)" % path)
			continue

		# apply filter before suite
		var selected: Array[String] = []
		for test_name in test_names:
			if filter.is_empty() or path.to_lower().contains(filter) or test_name.to_lower().contains(filter):
				selected.append(test_name)
		if selected.is_empty():
			continue

		_suite_count += 1
		print("SUITE %s" % path)
		for test_name in selected:
			_run_test(script, path, test_name)
		print("")

	print("=================================================")
	print("Suites: %d   Tests: %d   Passed: %d   Failed: %d" % [
		_suite_count, _test_count, _passed, _failed,
	])
	if _all_failures.is_empty():
		print("BINOT TESTS PASSED")
		quit(0)
		return

	print("FAILURES:")
	for failure in _all_failures:
		print("  - %s" % failure["test"])
		print("      %s" % failure["message"])
	print("BINOT TESTS FAILED")
	quit(1)

func _run_test(script, path: String, test_name: String) -> void:
	_test_count += 1
	var full_name := "%s::%s" % [path, test_name]
	var instance = script.new()
	if instance == null:
		_failed += 1
		_all_failures.append({"test": full_name, "message": "could not instantiate suite"})
		print("  FAIL  %s (could not instantiate suite)" % test_name)
		return

	instance.current_test = test_name
	instance.before_each()
	Callable(instance, test_name).call()
	instance.after_each()

	var failures: Array = instance.get_failures()
	# test without assertions means body aborted so it can not be treated as a pass
	if failures.is_empty() and instance.get_assertion_count() == 0:
		failures.append({"test": test_name, "message": "test recorded no assertions"})

	if failures.is_empty():
		_passed += 1
		print("  PASS  %s" % test_name)
	else:
		_failed += 1
		print("  FAIL  %s" % test_name)
		for failure in failures:
			_all_failures.append({"test": full_name, "message": failure["message"]})
			print("          %s" % failure["message"])

func _collect_suites() -> Array[String]:
	var paths: Array[String] = []
	var files := DirAccess.get_files_at(TEST_DIR)
	for file in files:
		if file.begins_with("test_") and file.ends_with(".gd"):
			paths.append("%s/%s" % [TEST_DIR, file])
	paths.sort()
	return paths

func _collect_test_names(script) -> Array[String]:
	var names: Array[String] = []
	for method in script.get_script_method_list():
		var name: String = method["name"]
		if name.begins_with("test_"):
			names.append(name)
	names.sort()
	return names

func _parse_filter() -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--filter="):
			return argument.trim_prefix("--filter=").to_lower()
	return ""
