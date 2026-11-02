extends "res://benchmarks/framework.gd"

const Data = preload("res://benchmarks/data.gd")

func benchmark_priority() -> int:
	return 21

func benchmark_order() -> Array[String]:
	return [
		"bench_binarywriter_schema_write",
		"bench_binarywriter_schema_write_many",
	]

func bench_binarywriter_schema_write() -> void:
	var data = Data.new()
	for size_mib in sizes:
		var save = Data.get_save(size_mib)
		var schema = data._entity_schema()
		var record = data.new_entity_record()
		data._fill_entity_record(record, 0)
		var count := maxi(save.entity_count / Data.WRITE_MANY_BATCH, 1) * Data.WRITE_MANY_BATCH
		var n := 1 if size_mib >= 256 else 2
		var result := best_of_n(func(): return file_bw("bw_schema", size_mib, func(writer):
			data._write_fixed(writer, save)
			for i in count:
				writer.write(record, schema)
		), n)
		record_plain("BinaryWriter ObjectSchema write()", size_mib, result)

func bench_binarywriter_schema_write_many() -> void:
	var data = Data.new()
	for size_mib in sizes:
		var save = Data.get_save(size_mib)
		var schema = data._entity_schema()
		var record = data.new_entity_record()
		data._fill_entity_record(record, 0)
		var batch := data._entity_batch(record, Data.WRITE_MANY_BATCH)
		var count := maxi(save.entity_count / Data.WRITE_MANY_BATCH, 1) * Data.WRITE_MANY_BATCH
		var n := 1 if size_mib >= 256 else 2
		var result := best_of_n(func(): return file_bw("bw_schema_many", size_mib, func(writer):
			data._write_fixed(writer, save)
			for i in count / Data.WRITE_MANY_BATCH:
				writer.write_many(batch, schema)
		), n)
		record_plain("BinaryWriter ObjectSchema write_many()", size_mib, result)
