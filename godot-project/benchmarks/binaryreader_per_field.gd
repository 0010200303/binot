extends "res://benchmarks/framework.gd"

const Data = preload("res://benchmarks/data.gd")

func benchmark_priority() -> int:
	return 30

func benchmark_order() -> Array[String]:
	return ["bench_binaryreader_per_field"]

func bench_binaryreader_per_field() -> void:
	var data = Data.new()
	for size_mib in sizes:
		var save = Data.get_save(size_mib)
		var path := prepare_bw_file("br_fields", size_mib, func(writer):
			data._write_save(writer, save)
		)
		var n := 1 if size_mib >= 256 else 2
		var result := best_of_n(func(): return file_br_timed(path, func(reader):
			data._read_fixed_fields(reader)
			var records: Array = []
			records.resize(save.entity_count)
			for i in save.entity_count:
				records[i] = data._read_entity_fields(reader)
		), n)
		remove(path)
		record_plain("BinaryReader per field", size_mib, result, save.entity_count)
