# each test suite extends this file and the
# runner (run_benchmarks.gd) runs the benchmark functions
extends RefCounted

const MIB := 1024 * 1024
const BASE_DIR := "user://benchmarks"

var sizes: PackedInt32Array = [4, 16, 64, 256, 1024]
var reps := 3
var max_seconds := 5.0
var results: Array[Dictionary] = []
var suite_name = ""

func benchmark_priority() -> int:
	return 100

func temp_path(label: String, size_mib: int) -> String:
	var safe := label.to_lower().replace(" ", "_").replace("/", "_")
	return "%s%s_%d.bench" % [BASE_DIR, safe, size_mib]

func remove(path: String) -> void:
	if FileAccess.file_exists(path) == true:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func best_of_n(callable: Callable, count: int) -> Dictionary:
	var best: Dictionary = { }
	for i in count:
		var result: Dictionary = callable.call()
		if result.is_empty() == true:
			continue
		if result.seconds > max_seconds:
			return result
		if best.is_empty() == true or result.seconds < best.seconds:
			best = result
	return best

func best_of(callable: Callable) -> Dictionary:
	return best_of_n(callable, reps)

func _format_size(bytes: int) -> String:
	if bytes >= 1024 * MIB:
		return "%.2f GiB" % (bytes / float(1024 * MIB))
	if bytes >= MIB:
		return "%.2f MiB" % (bytes / float(MIB))
	if bytes >= 1024:
		return "%.2f KiB" % (bytes / 1024.0)
	return "%d B" % bytes

func record(
	label: String,
	size_mib: int,
	primary: Dictionary,
	entity_count: int = 0
) -> void:
	var seconds: float = primary.seconds
	var bytes: int = primary.bytes
	
	results.append({
		"suite": suite_name,
		"label": label,
		"size_mib": size_mib,
		"bytes": bytes,
		"file_size": bytes,
		"file_size_label": _format_size(bytes),
		"seconds": seconds,
		"mib_per_second": 0.0 if seconds <= 0.0 else (bytes / float(MIB)) / seconds,
		"entity_count": entity_count,
		"entities_per_second": 0.0 if seconds <= 0.0 else entity_count / seconds,
	})

func record_plain(
	label: String,
	size_mib: int,
	primary: Dictionary,
	entity_count: int = 0
) -> void:
	record(label, size_mib, primary, entity_count)

func record_skipped(label: String, size_mib: int, reason: String) -> void:
	results.append({
		"suite": suite_name,
		"label": label,
		"size_mib": size_mib,
		"skipped": true,
		"reason": reason,
		"bytes": 0,
		"file_size": 0,
		"file_size_label": "-",
		"seconds": 0.0,
		"mib_per_second": 0.0,
	})

func _result(bytes: int, seconds: float, path: String = "") -> Dictionary:
	return {"bytes": bytes, "seconds": seconds, "path": path}

# writer memory
func memory_bw(write: Callable, buffer_size: int = 0) -> Dictionary:
	var start := Time.get_ticks_usec()
	var writer = BinaryWriter.create_to_memory(buffer_size)
	
	write.call(writer)
	writer.close()
	
	var seconds := (Time.get_ticks_usec() - start) / 1000000.0
	return _result(writer.get_total_bytes(), seconds)

func memory_spb(write: Callable) -> Dictionary:
	var buffer := StreamPeerBuffer.new()
	var start := Time.get_ticks_usec()
	
	write.call(buffer)
	
	var seconds := (Time.get_ticks_usec() - start) / 1000000.0
	return _result(buffer.get_size(), seconds)

# write file
func file_bw(label: String, size_mib: int, write: Callable, buffer_size: int = 8 * MIB) -> Dictionary:
	var path := temp_path(label, size_mib)
	remove(path)
	
	var start := Time.get_ticks_usec()
	var writer = BinaryWriter.create_to_file(path, buffer_size)
	if writer == null:
		return { }
	
	write.call(writer)
	writer.close()
	
	var seconds := (Time.get_ticks_usec() - start) / 1000000.0
	var bytes: int = writer.get_total_bytes()
	
	remove(path)
	
	return _result(bytes, seconds)


func file_bw_timed(
	label: String,
	size_mib: int,
	run: Callable,
	buffer_size: int = 8 * MIB
) -> Dictionary:
	var path := temp_path(label, size_mib)
	remove(path)
	
	var writer = BinaryWriter.create_to_file(path, buffer_size)
	if writer == null:
		return { }
	
	var seconds: float = run.call(writer)
	writer.close()
	
	var bytes: int = writer.get_total_bytes()
	remove(path)
	
	return _result(bytes, seconds)


func prepare_bw_file(
	label: String,
	size_mib: int,
	write: Callable,
	buffer_size: int = 8 * MIB
) -> String:
	var path := temp_path(label, size_mib)
	remove(path)
	
	var writer = BinaryWriter.create_to_file(path, buffer_size)
	if writer == null:
		return ""
	
	write.call(writer)
	writer.close()
	return path


func file_br_timed(
	path: String,
	run: Callable,
	buffer_size: int = 8 * MIB
) -> Dictionary:
	if path == "":
		return { }
	
	var reader = BinaryReader.create_to_file(path, buffer_size)
	if reader == null:
		return { }
	
	var start := Time.get_ticks_usec()
	run.call(reader)
	var seconds := (Time.get_ticks_usec() - start) / 1000000.0
	var bytes: int = reader.get_position()
	reader.close()
	
	return _result(bytes, seconds)


func file_godot(label: String, size_mib: int, write: Callable) -> Dictionary:
	var path := temp_path(label, size_mib)
	remove(path)
	
	var start := Time.get_ticks_usec()
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return { }
	
	write.call(file)
	file.flush()
	file.close()
	
	var seconds := (Time.get_ticks_usec() - start) / 1000000.0
	var read_file := FileAccess.open(path, FileAccess.READ)
	var bytes: int = read_file.get_length() if read_file != null else 0
	if read_file != null:
		read_file.close()
	
	remove(path)
	
	return _result(bytes, seconds)

func file_store_var(label: String, size_mib: int, state: Variant) -> Dictionary:
	return file_godot(label, size_mib, func(file): file.store_var(state))

func file_json(label: String, size_mib: int, state: Variant) -> Dictionary:
	return file_godot(label, size_mib, func(file):
		file.store_string(JSON.stringify(state))
	)
