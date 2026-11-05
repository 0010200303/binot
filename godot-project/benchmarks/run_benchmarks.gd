extends SceneTree

const MIB := 1024 * 1024

func _initialize() -> void:
	var sizes: Array[int] = [4, 16, 64, 256, 1024]
	var reps := 3
	var max_seconds := 5.0
	var filter := ""
	
	for arg in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if arg.begins_with("--sizes="):
			sizes.clear()
			for part in arg.trim_prefix("--sizes=").split(","):
				if part.is_valid_int():
					sizes.append(int(part))
		elif arg.begins_with("--reps="):
			reps = maxi(1, int(arg.trim_prefix("--reps=")))
		elif arg.begins_with("--max-seconds="):
			max_seconds = maxf(0.001, float(arg.trim_prefix("--max-seconds=")))
		elif arg.begins_with("--filter="):
			filter = arg.trim_prefix("--filter=")
	
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://benchmarks"))
	
	var suites: Array = []
	for path in _find_suites():
		if filter != "" and filter not in path:
			continue
		var script = load(path)
		if script == null or script.can_instantiate() == false:
			push_error("failed to load benchmark suite %s" % path)
			continue
		
		var suite = script.new()
		suite.suite_name = path.get_file().get_basename()
		suite.sizes = sizes
		suite.reps = reps
		suite.max_seconds = max_seconds
		suite.set_meta("path", path)
		suites.append(suite)
	
	suites.sort_custom(func(a, b):
		if a.benchmark_priority() != b.benchmark_priority():
			return a.benchmark_priority() < b.benchmark_priority()
		return String(a.get_meta("path")) < String(b.get_meta("path"))
	)
	
	# run one size at a time so a complete table per size (all benchmarks)
	# can be printed as soon as that size is done
	var total_rows := 0
	for size_mib in sizes:
		var size_results: Array[Dictionary] = []
		for suite in suites:
			suite.sizes = PackedInt32Array([size_mib])
			for method_name in _ordered_methods(suite):
				suite.call(method_name)
				size_results.append_array(suite.results)
				suite.results.clear()
		
		total_rows += size_results.size()
		print()
		_print_table(size_results)
	
	print()
	print("benchmarks: %d result rows" % total_rows)
	quit(0)

func _ordered_methods(suite) -> Array[String]:
	var available: Array[String] = []
	for method in suite.get_method_list():
		var method_name: String = method.name
		if method_name.begins_with("bench_"):
			available.append(method_name)
	
	var ordered: Array[String] = []
	if suite.has_method("benchmark_order"):
		for method_name in suite.benchmark_order():
			if method_name in available and method_name not in ordered:
				ordered.append(method_name)
	
	for method_name in available:
		if method_name not in ordered:
			ordered.append(method_name)
	return ordered

func _file_label(result: Dictionary) -> String:
	return "%s (%d B)" % [result.file_size_label, result.file_size]

func _format_entity_rate(value: float) -> String:
	if value >= 1000000000.0:
		return "%.2fG" % (value / 1000000000.0)
	if value >= 1000000.0:
		return "%.2fM" % (value / 1000000.0)
	if value >= 1000.0:
		return "%.2fK" % (value / 1000.0)
	return "%.0f" % value


func _print_table(results: Array[Dictionary]) -> void:
	if results.is_empty():
		print("_no benchmark results_")
		return
	
	var by_size: Dictionary = { }
	var label_width := "benchmark".length()
	var file_width := "file size".length()
	var seconds_width := "seconds".length()
	var throughput_width := "MiB/s".length()
	var entity_width := "entities/s".length()
	
	for result in results:
		label_width = maxi(label_width, result.label.length())
		file_width = maxi(file_width, _file_label(result).length())
		seconds_width = maxi(seconds_width, ("%.3f" % result.seconds).length())
		throughput_width = maxi(
			throughput_width, ("%.1f" % result.mib_per_second).length()
		)
		if result.get("entity_count", 0) > 0:
			entity_width = maxi(
				entity_width, _format_entity_rate(result.entities_per_second).length()
			)
		if by_size.has(result.size_mib) == false:
			by_size[result.size_mib] = []
		by_size[result.size_mib].append(result)
	
	var sizes: Array = by_size.keys()
	sizes.sort()
	
	for index in sizes.size():
		var size_mib: int = sizes[index]
		if index > 0:
			print()
		print("### %d MiB" % size_mib)
		print("| %s | %s | %s | %s | %s |" % [
			"benchmark".rpad(label_width),
			"file size".rpad(file_width),
			"MiB/s".rpad(throughput_width),
			"seconds".rpad(seconds_width),
			"entities/s".rpad(entity_width),
		])
		print("| %s | %s | %s | %s | %s |" % [
			"-".repeat(label_width),
			"-".repeat(file_width),
			"-".repeat(throughput_width),
			"-".repeat(seconds_width),
			"-".repeat(entity_width),
		])
		for result in by_size[size_mib]:
			print("| %s | %s | %s | %s | %s |" % [
				result.label.rpad(label_width),
				_file_label(result).rpad(file_width),
				("%.1f" % result.mib_per_second).lpad(throughput_width),
				("%.3f" % result.seconds).lpad(seconds_width),
				(
					"-" if result.get("entity_count", 0) <= 0
					else _format_entity_rate(result.entities_per_second)
				).lpad(entity_width),
			])


func _find_suites() -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open("res://benchmarks")
	if dir == null:
		push_error("cannot open res://benchmarks")
		return found
	
	dir.list_dir_begin()
	var file := dir.get_next()
	while file != "":
		if file.ends_with(".gd") and file not in ["framework.gd", "data.gd", "run_benchmarks.gd"]:
			found.append("res://benchmarks/" + file)
		file = dir.get_next()
	
	dir.list_dir_end()
	found.sort()
	
	return found
