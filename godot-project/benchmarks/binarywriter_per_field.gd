extends "res://benchmarks/framework.gd"

const Data = preload("res://benchmarks/data.gd")

func benchmark_priority() -> int:
	return 20

func bench_binarywriter_per_field() -> void:
	var data = Data.new()
	for size_mib in sizes:
		var save = Data.get_save(size_mib)
		var n := 1 if size_mib >= 256 else 2
		var result := best_of_n(func(): return file_bw("bw_fields", size_mib, func(writer):
			data._write_save(writer, save)
		), n)
		
		record_plain("BinaryWriter per field", size_mib, result, save.entity_count)
