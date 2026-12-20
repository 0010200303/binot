extends "res://benchmarks/framework.gd"

const Data = preload("res://benchmarks/data.gd")

func benchmark_priority() -> int:
	return 31

func benchmark_order() -> Array[String]:
	return [
		"bench_binaryreader_schema_read_objects",
		"bench_binaryreader_schema_read_objects_into",
	]

func _prepare_schema_file(data, save, schema, pool, count, label: String, size_mib: int) -> String:
	return prepare_bw_file(label, size_mib, func(writer):
		data._write_fixed(writer, save)
		for batch_start in range(0, count, Data.WRITE_MANY_BATCH):
			data.refill_entity_pool(pool, batch_start)
			writer.write_objects(pool, schema)
	)

func bench_binaryreader_schema_read_objects() -> void:
	var data = Data.new()
	for size_mib in sizes:
		var save = Data.get_save(size_mib)
		var schema = data._entity_schema(Data.Entity)
		var pool = Data.get_entity_pool()
		var count := maxi(save.entity_count / Data.WRITE_MANY_BATCH, 1) * Data.WRITE_MANY_BATCH
		var path := _prepare_schema_file(data, save, schema, pool, count, "br_schema", size_mib)
		var n := 1 if size_mib >= 256 else 2
		var result := best_of_n(func(): return file_br_timed(path, func(reader):
			data._read_fixed_fields(reader)
			for batch_start in range(0, count, Data.WRITE_MANY_BATCH):
				reader.read_objects(schema, Data.WRITE_MANY_BATCH)
		), n)
		remove(path)
		record_plain("BinaryReader ObjectSchema read_objects()", size_mib, result, count)

func bench_binaryreader_schema_read_objects_into() -> void:
	var data = Data.new()
	for size_mib in sizes:
		var save = Data.get_save(size_mib)
		var schema = data._entity_schema(Data.Entity)
		var pool = Data.get_entity_pool()
		var count := maxi(save.entity_count / Data.WRITE_MANY_BATCH, 1) * Data.WRITE_MANY_BATCH
		var path := _prepare_schema_file(data, save, schema, pool, count, "br_schema_into", size_mib)
		var n := 1 if size_mib >= 256 else 2
		var result := best_of_n(func(): return file_br_timed(path, func(reader):
			data._read_fixed_fields(reader)
			for batch_start in range(0, count, Data.WRITE_MANY_BATCH):
				var target_pool: Array = []
				target_pool.resize(Data.WRITE_MANY_BATCH)
				for i in Data.WRITE_MANY_BATCH:
					target_pool[i] = Data.Entity.new()
				reader.read_objects_into(target_pool, schema)
		), n)
		remove(path)
		record_plain("BinaryReader ObjectSchema read_objects_into()", size_mib, result, count)
