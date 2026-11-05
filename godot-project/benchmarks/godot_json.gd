extends "res://benchmarks/framework.gd"

const Data = preload("res://benchmarks/data.gd")

func benchmark_priority() -> int:
	return 11

func bench_godot_json() -> void:
	var data = Data.new()
	for size_mib in sizes:
		var save = Data.get_save(size_mib)
		var n := 1 if size_mib >= 64 else 2
		var result := best_of_n(func(): return file_godot("godot_json", size_mib, func(file):
			data.write_json_stream(file, save)
		), n)
		record_plain("Godot JSON (streamed)", size_mib, result, save.entity_count)
