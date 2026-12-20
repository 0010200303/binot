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
		var pool := Data.get_entity_pool()
		var count := maxi(save.entity_count / Data.WRITE_MANY_BATCH, 1) * Data.WRITE_MANY_BATCH
		var n := 1 if size_mib >= 256 else 2
		var result := best_of_n(func(): return file_bw_timed("bw_schema", size_mib, func(writer):
			var start := Time.get_ticks_usec()
			data._write_fixed(writer, save)
			var elapsed := Time.get_ticks_usec() - start
			for batch_start in range(0, count, Data.WRITE_MANY_BATCH):
				data.refill_entity_pool(pool, batch_start)
				start = Time.get_ticks_usec()
				for record in pool:
					writer.write_object(record, schema)
				elapsed += Time.get_ticks_usec() - start
			return elapsed / 1000000.0
		), n)
		record_plain("BinaryWriter ObjectSchema write()", size_mib, result, count)


func bench_binarywriter_schema_write_many() -> void:
	var data = Data.new()
	for size_mib in sizes:
		var save = Data.get_save(size_mib)
		var schema = data._entity_schema()
		var pool := Data.get_entity_pool()
		var count := maxi(save.entity_count / Data.WRITE_MANY_BATCH, 1) * Data.WRITE_MANY_BATCH
		var n := 1 if size_mib >= 256 else 2
		var result := best_of_n(func(): return file_bw_timed("bw_schema_many", size_mib, func(writer):
			var start := Time.get_ticks_usec()
			data._write_fixed(writer, save)
			var elapsed := Time.get_ticks_usec() - start
			for batch_start in range(0, count, Data.WRITE_MANY_BATCH):
				data.refill_entity_pool(pool, batch_start)
				start = Time.get_ticks_usec()
				writer.write_objects(pool, schema)
				elapsed += Time.get_ticks_usec() - start
			return elapsed / 1000000.0
		), n)
		record_plain("BinaryWriter ObjectSchema write_many()", size_mib, result, count)
