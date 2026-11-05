extends "res://benchmarks/framework.gd"

const Data = preload("res://benchmarks/data.gd")

func benchmark_priority() -> int:
	return 14


func bench_godot_store_var() -> void:
	var data = Data.new()
	for size_mib in sizes:
		var n := 1 if size_mib >= 256 else 2
		if size_mib <= 256:
			var state = Data.get_state(size_mib)
			var result := best_of_n(func():
				return file_store_var("godot_store_var", size_mib, state), n)
			record_plain("Godot store_var", size_mib, result, Data.get_save(size_mib).entity_count)
			state.clear()
		else:
			var save = Data.get_save(size_mib)
			var result := best_of_n(func():
				return file_godot("godot_store_var_chunked", size_mib, func(file):
					data.write_store_var_chunked(file, save)
				), 
			n)
			record_plain("Godot store_var (chunked)", size_mib, result, save.entity_count)
