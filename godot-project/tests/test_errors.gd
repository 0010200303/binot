extends "res://tests/framework.gd"

# helpers

const ERROR_DIR := "user://binot_tests"

func _error_path(name: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ERROR_DIR))
	var path := "%s/%s" % [ERROR_DIR, name]
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return path



# enums

func test_error_constant_values() -> void:
	assert_eq(BinaryWriter.NONE, 0)
	assert_eq(BinaryWriter.OUT_OF_RANGE_I8, 1)
	assert_eq(BinaryWriter.OUT_OF_RANGE_U8, 2)
	assert_eq(BinaryWriter.OUT_OF_RANGE_I16, 3)
	assert_eq(BinaryWriter.OUT_OF_RANGE_U16, 4)
	assert_eq(BinaryWriter.OUT_OF_RANGE_I32, 5)
	assert_eq(BinaryWriter.OUT_OF_RANGE_U32, 6)
	assert_eq(BinaryWriter.OUT_OF_RANGE, 7)
	assert_eq(BinaryWriter.F32_NAN, 8)
	assert_eq(BinaryWriter.F32_INF, 9)
	assert_eq(BinaryWriter.F64_NAN, 10)
	assert_eq(BinaryWriter.F64_INF, 11)
	assert_eq(BinaryWriter.UNKNOWN_LENGTH_KIND, 12)
	assert_eq(BinaryWriter.UNKNOWN_INT_FORMAT, 13)
	assert_eq(BinaryWriter.UNKNOWN_FLOAT_FORMAT, 14)
	assert_eq(BinaryWriter.SINK_INVALID, 15)
	assert_eq(BinaryWriter.SINK_WRITE_FAILED, 16)
	assert_eq(BinaryWriter.INVALID_ENDIAN, 17)
	assert_eq(BinaryWriter.INVALID_BUFFER_SIZE, 18)
	assert_eq(BinaryWriter.UNSUPPORTED_VARIANT_TYPE, 19)
	assert_eq(BinaryWriter.SCHEMA_IS_NULL, 20)
	assert_eq(BinaryWriter.SCHEMA_UNKNOWN_FIELD_KIND, 21)
	assert_eq(BinaryWriter.OBJECT_IS_NULL, 22)
	assert_eq(BinaryWriter.INVALID_OBJECT, 23)
	assert_eq(BinaryWriter.UNKNOWN, 255)

func test_error_constant_values_are_unique() -> void:
	var values := [
		BinaryWriter.NONE,
		BinaryWriter.OUT_OF_RANGE_I8,
		BinaryWriter.OUT_OF_RANGE_U8,
		BinaryWriter.OUT_OF_RANGE_I16,
		BinaryWriter.OUT_OF_RANGE_U16,
		BinaryWriter.OUT_OF_RANGE_I32,
		BinaryWriter.OUT_OF_RANGE_U32,
		BinaryWriter.OUT_OF_RANGE,
		BinaryWriter.F32_NAN,
		BinaryWriter.F32_INF,
		BinaryWriter.F64_NAN,
		BinaryWriter.F64_INF,
		BinaryWriter.UNKNOWN_LENGTH_KIND,
		BinaryWriter.UNKNOWN_INT_FORMAT,
		BinaryWriter.UNKNOWN_FLOAT_FORMAT,
		BinaryWriter.SINK_INVALID,
		BinaryWriter.SINK_WRITE_FAILED,
		BinaryWriter.INVALID_ENDIAN,
		BinaryWriter.INVALID_BUFFER_SIZE,
		BinaryWriter.UNSUPPORTED_VARIANT_TYPE,
		BinaryWriter.SCHEMA_IS_NULL,
		BinaryWriter.SCHEMA_UNKNOWN_FIELD_KIND,
		BinaryWriter.OBJECT_IS_NULL,
		BinaryWriter.INVALID_OBJECT,
	]
	var seen := {}
	for value in values:
		assert_false(seen.has(value), "duplicate error value %d" % value)
		seen[value] = true
	assert_eq(seen.size(), values.size())

func test_endian_constant_values() -> void:
	assert_eq(BinaryWriter.LITTLE, 0)
	assert_eq(BinaryWriter.BIG, 1)
	assert_eq(BinaryWriter.NATIVE, 2)

func test_length_kind_constant_values() -> void:
	assert_eq(BinaryWriter.U8, 1)
	assert_eq(BinaryWriter.U16, 3)
	assert_eq(BinaryWriter.U32, 5)
	assert_eq(BinaryWriter.U64, 7)

func test_int_format_constant_values() -> void:
	assert_eq(BinaryWriter.I8, 0)
	assert_eq(BinaryWriter.U8, 1)
	assert_eq(BinaryWriter.I16, 2)
	assert_eq(BinaryWriter.U16, 3)
	assert_eq(BinaryWriter.I32, 4)
	assert_eq(BinaryWriter.U32, 5)
	assert_eq(BinaryWriter.I64, 6)
	assert_eq(BinaryWriter.U64, 7)

func test_float_format_constant_values() -> void:
	assert_eq(BinaryWriter.F32, 0)
	assert_eq(BinaryWriter.F64, 1)
	assert_eq(BinaryWriter.FLOAT_ERR_NAN, 2)
	assert_eq(BinaryWriter.FLOAT_ERR_INF, 4)
	assert_eq((BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN), 2)
	assert_eq((BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), 6)
	assert_eq((BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN), 3)
	assert_eq((BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), 7)

func test_default_format_constant_values() -> void:
	# defaults follow the engine build (real_t is float here, so f32)
	assert_eq(BinaryWriter.DEFAULT_INT_FORMAT, BinaryWriter.I64)
	assert_eq(
		BinaryWriter.DEFAULT_FLOAT_FORMAT,
		BinaryWriter.F32 if default_float_is_f32() else BinaryWriter.F64
	)



# fresh writer

func test_fresh_writer_has_no_error() -> void:
	var writer = memory_writer()
	assert_no_error(writer)
	assert_eq(writer.get_error(), BinaryWriter.NONE)
	assert_false(writer.has_error())



# integer range errors

func test_out_of_range_i8() -> void:
	var writer = memory_writer()
	writer.write_i8(128, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	assert_eq(writer.get_total_bytes(), 0)

	writer = memory_writer()
	writer.write_i8(-129, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	assert_eq(writer.get_total_bytes(), 0)

func test_out_of_range_u8() -> void:
	var writer = memory_writer()
	writer.write_u8(-1, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_total_bytes(), 0)

	writer = memory_writer()
	writer.write_u8(256, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_total_bytes(), 0)

func test_out_of_range_i16() -> void:
	var writer = memory_writer()
	writer.write_i16(32768, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I16)
	assert_eq(writer.get_total_bytes(), 0)

	writer = memory_writer()
	writer.write_i16(-32769, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I16)
	assert_eq(writer.get_total_bytes(), 0)

func test_out_of_range_u16() -> void:
	var writer = memory_writer()
	writer.write_u16(-1, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U16)
	assert_eq(writer.get_total_bytes(), 0)

	writer = memory_writer()
	writer.write_u16(65536, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U16)
	assert_eq(writer.get_total_bytes(), 0)

func test_out_of_range_i32() -> void:
	var writer = memory_writer()
	writer.write_i32(2147483648, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I32)
	assert_eq(writer.get_total_bytes(), 0)

	writer = memory_writer()
	writer.write_i32(-2147483649, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I32)
	assert_eq(writer.get_total_bytes(), 0)

func test_out_of_range_u32() -> void:
	var writer = memory_writer()
	writer.write_u32(-1, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U32)
	assert_eq(writer.get_total_bytes(), 0)

	writer = memory_writer()
	writer.write_u32(4294967296, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U32)
	assert_eq(writer.get_total_bytes(), 0)



# float special errors

func test_f32_nan_error() -> void:
	var writer = memory_writer()
	writer.write_f32(NAN)
	assert_error(writer, BinaryWriter.F32_NAN)
	assert_eq(writer.get_total_bytes(), 0)

func test_f32_inf_error() -> void:
	var writer = memory_writer()
	writer.write_f32(INF)
	assert_error(writer, BinaryWriter.F32_INF)
	assert_eq(writer.get_total_bytes(), 0)

	writer = memory_writer()
	writer.write_f32(-INF)
	assert_error(writer, BinaryWriter.F32_INF)
	assert_eq(writer.get_total_bytes(), 0)

func test_f64_nan_error() -> void:
	var writer = memory_writer()
	writer.write_f64(NAN)
	assert_error(writer, BinaryWriter.F64_NAN)
	assert_eq(writer.get_total_bytes(), 0)

func test_f64_inf_error() -> void:
	var writer = memory_writer()
	writer.write_f64(INF)
	assert_error(writer, BinaryWriter.F64_INF)
	assert_eq(writer.get_total_bytes(), 0)

	writer = memory_writer()
	writer.write_f64(-INF)
	assert_error(writer, BinaryWriter.F64_INF)
	assert_eq(writer.get_total_bytes(), 0)



# string errors

func test_unknown_length_kind_error() -> void:
	for invalid_kind in [4, 6, 255, -1]:
		var writer = memory_writer()
		writer.write_string_utf8("x", invalid_kind)
		assert_error(
			writer,
			BinaryWriter.UNKNOWN_LENGTH_KIND,
			"length kind %d should be rejected" % invalid_kind
		)
		assert_eq(writer.get_total_bytes(), 0)

func test_string_length_overflow_errors() -> void:
	var writer = memory_writer()
	writer.write_string_utf8("a".repeat(256), BinaryWriter.LENGTH_U8)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_total_bytes(), 0)

	writer = memory_writer()
	writer.write_string_utf8("a".repeat(65536), BinaryWriter.LENGTH_U16)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U16)
	assert_eq(writer.get_total_bytes(), 0)



# sink errors

func test_sink_invalid_error() -> void:
	var sink := FileAccessSink.new() # no FileAccess -> invalid sink
	var writer := BinaryWriter.create_with_sink(16, BinaryWriter.LITTLE, sink)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_true(writer.has_error())

	writer.write_u8(1)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_eq(writer.get_total_bytes(), 0)

func test_sink_write_failed_error() -> void:
	var path := _error_path("sink_write_failed.bin")
	var sink := FileAccessSink.open(path, FileAccess.WRITE)
	assert_not_null(sink)
	var writer := BinaryWriter.create_with_sink(16, BinaryWriter.LITTLE, sink)
	assert_no_error(writer)

	# close the FileAccess while the writer is still alive
	sink.get_file().close()
	writer.write_u8(0x11)
	writer.flush()
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_total_bytes(), 1)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))



# error state

func test_error_survives_valid_writes() -> void:
	var writer = memory_writer()
	writer.write_u8(999, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_total_bytes(), 0)

	# valid writes after an error are ignored
	writer.write_u8(1)
	writer.write_i16(-2)
	writer.write_f64(3.5)
	writer.write_string_utf8("abc")
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_total_bytes(), 0)
	assert_true(writer.has_error())

func test_first_error_wins() -> void:
	# first error wins and is never masked
	var writer = memory_writer()
	writer.write_u8(256, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)

	writer.write_f64(NAN) # later failure -> ignored
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)

	writer.write_i8(200, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)

	writer.write_u8(7) # valid write -> also ignored
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_total_bytes(), 0)

func test_first_error_wins_across_channels() -> void:
	# same rule outside write checks
	var writer = memory_writer()
	writer.write_f32(NAN)
	assert_error(writer, BinaryWriter.F32_NAN)

	writer.write_string_utf8("x", 9) # unknown length kind
	assert_error(writer, BinaryWriter.F32_NAN)

	writer.write_i16(40000) # range error
	assert_error(writer, BinaryWriter.F32_NAN)

func test_invalid_buffer_size_factory_error() -> void:
	# negative buffer sizes are validated before allocation or file side effects
	var int64_min := -9223372036854775807 - 1
	for bad_size in [-1, int64_min]:
		assert_error(
			BinaryWriter.create_to_memory(bad_size, BinaryWriter.LITTLE),
			BinaryWriter.INVALID_BUFFER_SIZE,
			"create_to_memory(%d)" % bad_size
		)
		var sink_writer = BinaryWriter.create_with_sink(
			bad_size, BinaryWriter.LITTLE, MemorySink.new()
		)
		assert_error(sink_writer, BinaryWriter.INVALID_BUFFER_SIZE)
		assert_eq(sink_writer.get_total_bytes(), 0)

	var path := _error_path("invalid_buffer_size.bin")
	var file_writer = BinaryWriter.create_to_file(
		path, int64_min, BinaryWriter.LITTLE, false
	)
	assert_error(file_writer, BinaryWriter.INVALID_BUFFER_SIZE)
	assert_false(
		FileAccess.file_exists(path),
		"invalid buffer size must not create the file"
	)
	assert_eq(file_writer.get_endian(), BinaryWriter.LITTLE)

	# buffer size is validated before endian
	var both_invalid = BinaryWriter.create_to_memory(-5, 99)
	assert_error(both_invalid, BinaryWriter.INVALID_BUFFER_SIZE)

func test_invalid_endian_factory_error() -> void:
	# invalid endian is validated before enum conversion or file side effects
	var memory_writer_instance = BinaryWriter.create_to_memory(8, 99)
	assert_error(memory_writer_instance, BinaryWriter.INVALID_ENDIAN)
	assert_eq(memory_writer_instance.get_total_bytes(), 0)

	var sink_writer = BinaryWriter.create_with_sink(8, -1, MemorySink.new())
	assert_error(sink_writer, BinaryWriter.INVALID_ENDIAN)

	var path := _error_path("invalid_endian.bin")
	var file_writer = BinaryWriter.create_to_file(path, 8, 42, false)
	assert_error(file_writer, BinaryWriter.INVALID_ENDIAN)
	assert_false(FileAccess.file_exists(path), "invalid endian must not create the file")

	# failed writers still expose a usable state (endian falls back to little)
	assert_eq(memory_writer_instance.get_endian(), BinaryWriter.LITTLE)
	assert_eq(file_writer.get_bytes_written(), 0)

func _cause_error(writer, case_name: String) -> void:
	match case_name:
		"i8": writer.write_i8(128, false)
		"u8": writer.write_u8(-1, false)
		"i16": writer.write_i16(40000, false)
		"u16": writer.write_u16(-1, false)
		"i32": writer.write_i32(2147483648, false)
		"u32": writer.write_u32(-1, false)
		"f32_nan": writer.write_f32(NAN)
		"f32_inf": writer.write_f32(INF)
		"f64_nan": writer.write_f64(NAN)
		"f64_inf": writer.write_f64(INF)
		"length": writer.write_string_utf8("x", 9)
		"int_format": writer.write_int(1, (16) | BinaryWriter.INT_NO_TRUNCATE)
		"float_format": writer.write_float(1.5, 14)
		"variant_type": writer.write_variant(StringName("x"))
		_:
			fail("unknown error case %s" % case_name)

func test_error_codes_match_reported_error() -> void:
	# every reachable error code round-trips through get_error()
	var cases := {
		"i8": BinaryWriter.OUT_OF_RANGE_I8,
		"u8": BinaryWriter.OUT_OF_RANGE_U8,
		"i16": BinaryWriter.OUT_OF_RANGE_I16,
		"u16": BinaryWriter.OUT_OF_RANGE_U16,
		"i32": BinaryWriter.OUT_OF_RANGE_I32,
		"u32": BinaryWriter.OUT_OF_RANGE_U32,
		"f32_nan": BinaryWriter.F32_NAN,
		"f32_inf": BinaryWriter.F32_INF,
		"f64_nan": BinaryWriter.F64_NAN,
		"f64_inf": BinaryWriter.F64_INF,
		"length": BinaryWriter.UNKNOWN_LENGTH_KIND,
		"int_format": BinaryWriter.UNKNOWN_INT_FORMAT,
		"float_format": BinaryWriter.UNKNOWN_FLOAT_FORMAT,
		"variant_type": BinaryWriter.UNSUPPORTED_VARIANT_TYPE,
	}
	for case_name in cases:
		var writer = memory_writer()
		_cause_error(writer, case_name)
		assert_eq(writer.get_error(), cases[case_name], "case %s" % case_name)
		assert_true(writer.has_error(), "case %s" % case_name)

func test_new_format_and_variant_errors() -> void:
	# unknown format arguments are validated before anything is written
	for bad_format in [16, 255, -1]:
		var int_writer = memory_writer()
		int_writer.write_int(1, (bad_format) | BinaryWriter.INT_NO_TRUNCATE)
		assert_error(int_writer, BinaryWriter.UNKNOWN_INT_FORMAT)
		assert_eq(int_writer.get_total_bytes(), 0)

	for bad_format in [8, 14, 255, -1]:
		var float_writer = memory_writer()
		float_writer.write_float(1.5, bad_format)
		assert_error(float_writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT)
		assert_eq(float_writer.get_total_bytes(), 0)

	# unsupported variant types are rejected before the type tag is written
	var variant_writer = memory_writer()
	variant_writer.write_variant(StringName("x"))
	assert_error(variant_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(variant_writer.get_total_bytes(), 0)

	var array_writer = memory_writer()
	array_writer.write_array([1, StringName("x")], BinaryWriter.LENGTH_U8)
	assert_error(array_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(array_writer.get_total_bytes(), 0)

func test_generic_out_of_range_error_is_never_emitted() -> void:
	# OUT_OF_RANGE and UNKNOWN exist but are never emitted
	assert_eq(BinaryWriter.OUT_OF_RANGE, 7)
	assert_eq(BinaryWriter.UNKNOWN, 255)

	var writer = memory_writer()
	writer.write_u8(999, false)
	assert_ne(writer.get_error(), BinaryWriter.OUT_OF_RANGE)
	assert_ne(writer.get_error(), BinaryWriter.UNKNOWN)
