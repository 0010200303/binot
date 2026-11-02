extends "res://benchmarks/framework.gd"

const Data = preload("res://benchmarks/data.gd")

func benchmark_priority() -> int:
	return 22

func benchmark_order() -> Array[String]:
	return [
		"bench_binarywriter_binary_base_write",
		"bench_binarywriter_binary_base_write_many",
	]

func bench_binarywriter_binary_base_write() -> void:
	var data = Data.new()
	for size_mib in sizes:
		var save = Data.get_save(size_mib)
		var schema = ObjectSchema.new()
		var entity = data.new_base_entity()
		data._fill_base_entity(entity, 0)
		var count := maxi(save.entity_count / Data.WRITE_MANY_BATCH, 1) * Data.WRITE_MANY_BATCH
		var n := 1 if size_mib >= 256 else 2
		var result := best_of_n(func(): return file_bw("bw_base", size_mib, func(writer):
			data._write_fixed(writer, save)
			for i in count:
				writer.write(entity, schema)
		), n)
		record_plain("BinaryWriter BinaryBase write()", size_mib, result)

func bench_binarywriter_binary_base_write_many() -> void:
	var data = Data.new()
	for size_mib in sizes:
		var save = Data.get_save(size_mib)
		var schema = ObjectSchema.new()
		var entity = data.new_base_entity()
		data._fill_base_entity(entity, 0)
		var batch := data._entity_batch(entity, Data.WRITE_MANY_BATCH)
		var count := maxi(save.entity_count / Data.WRITE_MANY_BATCH, 1) * Data.WRITE_MANY_BATCH
		var n := 1 if size_mib >= 256 else 2
		var result := best_of_n(func(): return file_bw("bw_base_many", size_mib, func(writer):
			data._write_fixed(writer, save)
			for i in count / Data.WRITE_MANY_BATCH:
				writer.write_many(batch, schema)
		), n)
		record_plain("BinaryWriter BinaryBase write_many()", size_mib, result)
