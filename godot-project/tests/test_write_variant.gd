extends "res://tests/framework.gd"

# helpers
func _variant_writer(buffer_size: int = 64, endian: int = 0):
	return memory_writer(buffer_size, endian)

func _endian_sequence(endian: int) -> PackedByteArray:
	var writer = _variant_writer(64, endian)
	writer.write_variant(42)
	writer.write_variant(1.5)
	writer.write_variant("ab", BinaryWriter.U16)
	writer.write_variant(true)
	writer.close()
	return writer.get_sink().get_data()



# supported variants
func test_tag_ids_match_variant_type_ids() -> void:
	assert_eq(typeof(null), 0)
	assert_eq(typeof(true), 1)
	assert_eq(typeof(0), 2)
	assert_eq(typeof(0.0), 3)
	assert_eq(typeof(""), 4)

	var values := [null, true, 0, 0.0, ""]
	for i in values.size():
		assert_eq(typeof(values[i]), i, "type id %d" % i)
		var writer = _variant_writer()
		writer.write_variant(values[i])
		writer.close()
		assert_eq(writer.get_sink().get_data()[0], i, "tag for type id %d" % i)

func test_nil_writes_only_its_tag() -> void:
	var writer = _variant_writer()
	writer.write_variant(null)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0x00])

func test_bool_writes_tag_and_u8_payload() -> void:
	var writer = _variant_writer()
	writer.write_variant(true)
	writer.write_variant(false)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 4)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0x01, 0x01, 0x01, 0x00])

func test_int_default_uses_i64() -> void:
	var writer = _variant_writer()
	writer.write_variant(42)
	writer.close()
	assert_bytes_eq(
		writer.get_sink().get_data(),
		[0x02, 0x2A, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]
	)

func test_int_formats_write_exact_payloads() -> void:
	var cases := [
		[BinaryWriter.INT_I8, 42, [0x2A]],
		[BinaryWriter.INT_U8, 200, [0xC8]],
		[BinaryWriter.INT_I16, -300, [0xD4, 0xFE]],
		[BinaryWriter.INT_U16, 60000, [0x60, 0xEA]],
		[BinaryWriter.INT_I32, -70000, [0x90, 0xEE, 0xFE, 0xFF]],
		[BinaryWriter.INT_U32, 3000000000, [0x00, 0x5E, 0xD0, 0xB2]],
		[BinaryWriter.INT_I64, -1, [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]],
		[BinaryWriter.INT_U64, 1, [0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]],
	]
	for entry in cases:
		var writer = _variant_writer()
		writer.write_variant(entry[1], BinaryWriter.U64, false, entry[0])
		assert_no_error(writer)
		writer.close()
		var expected := [0x02]
		expected.append_array(entry[2])
		assert_bytes_eq(writer.get_sink().get_data(), expected, "int format %d" % entry[0])

func test_int_u64_reinterprets_negative_values() -> void:
	var writer = _variant_writer()
	writer.write_variant(-1, BinaryWriter.U64, false, BinaryWriter.INT_U64)
	writer.write_variant(-2, BinaryWriter.U64, false, BinaryWriter.INT_U64)
	writer.close()
	assert_bytes_eq(
		writer.get_sink().get_data(),
		[
			0x02, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
			0x02, 0xFE, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
		]
	)

func test_int_truncate_skips_range_check() -> void:
	var writer = _variant_writer()
	writer.write_variant(300, BinaryWriter.U64, true, BinaryWriter.INT_I8)
	assert_no_error(writer)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0x02, 0x2C])

	var unsigned_writer = _variant_writer()
	unsigned_writer.write_variant(-1, BinaryWriter.U64, true, BinaryWriter.INT_U8)
	assert_no_error(unsigned_writer)
	unsigned_writer.close()
	assert_bytes_eq(unsigned_writer.get_sink().get_data(), [0x02, 0xFF])

func test_float_default_uses_f64() -> void:
	var writer = _variant_writer()
	writer.write_variant(1.5)
	writer.close()
	assert_bytes_eq(
		writer.get_sink().get_data(),
		[0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF8, 0x3F]
	)

func test_float_formats_write_exact_payloads() -> void:
	var cases := [
		[BinaryWriter.FLOAT_F32_INF_NAN, 1.5, [0x00, 0x00, 0xC0, 0x3F]],
		[BinaryWriter.FLOAT_F32_INF, -2.5, [0x00, 0x00, 0x20, 0xC0]],
		[BinaryWriter.FLOAT_F32, 1.5, [0x00, 0x00, 0xC0, 0x3F]],
		[BinaryWriter.FLOAT_F64_INF_NAN, 1.5, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF8, 0x3F]],
		[BinaryWriter.FLOAT_F64_INF, -2.5, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0xC0]],
		[BinaryWriter.FLOAT_F64, 2.5, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x40]],
	]
	for entry in cases:
		var writer = _variant_writer()
		writer.write_variant(entry[1], BinaryWriter.U64, false, BinaryWriter.INT_I64, entry[0])
		assert_no_error(writer)
		writer.close()
		var expected := [0x03]
		expected.append_array(entry[2])
		assert_bytes_eq(writer.get_sink().get_data(), expected, "float format %d" % entry[0])

func test_float_inf_nan_accepts_special_values() -> void:
	var cases := [
		[BinaryWriter.FLOAT_F64_INF_NAN, NAN, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF8, 0x7F]],
		[BinaryWriter.FLOAT_F64_INF_NAN, INF, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x7F]],
		[BinaryWriter.FLOAT_F64_INF, INF, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x7F]],
		[BinaryWriter.FLOAT_F32_INF_NAN, NAN, [0x00, 0x00, 0xC0, 0x7F]],
		[BinaryWriter.FLOAT_F32_INF_NAN, INF, [0x00, 0x00, 0x80, 0x7F]],
		[BinaryWriter.FLOAT_F32_INF, INF, [0x00, 0x00, 0x80, 0x7F]],
	]
	for entry in cases:
		var writer = _variant_writer()
		writer.write_variant(entry[1], BinaryWriter.U64, false, BinaryWriter.INT_I64, entry[0])
		assert_no_error(writer)
		writer.close()
		var expected := [0x03]
		expected.append_array(entry[2])
		assert_bytes_eq(writer.get_sink().get_data(), expected, "float format %d" % entry[0])

func test_string_default_uses_u64_length_prefix() -> void:
	var writer = _variant_writer()
	writer.write_variant("hi")
	writer.close()
	assert_bytes_eq(
		writer.get_sink().get_data(),
		[0x04, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x68, 0x69]
	)

func test_string_length_kinds_write_exact_prefixes() -> void:
	var cases := [
		[BinaryWriter.U8, [0x02]],
		[BinaryWriter.U16, [0x02, 0x00]],
		[BinaryWriter.U32, [0x02, 0x00, 0x00, 0x00]],
		[BinaryWriter.U64, [0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]],
	]
	for entry in cases:
		var writer = _variant_writer()
		writer.write_variant("ab", entry[0])
		assert_no_error(writer)
		writer.close()
		var expected := [0x04]
		expected.append_array(entry[1])
		expected.append_array([0x61, 0x62])
		assert_bytes_eq(writer.get_sink().get_data(), expected, "length kind %d" % entry[0])

func test_string_empty_uses_zero_length() -> void:
	var default_writer = _variant_writer()
	default_writer.write_variant("")
	default_writer.close()
	assert_bytes_eq(
		default_writer.get_sink().get_data(),
		[0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]
	)

	var u8_writer = _variant_writer()
	u8_writer.write_variant("", BinaryWriter.U8)
	u8_writer.close()
	assert_bytes_eq(u8_writer.get_sink().get_data(), [0x04, 0x00])

func test_string_unicode_uses_utf8_byte_length() -> void:
	assert_eq("é".length(), 1)
	assert_eq("é".to_utf8_buffer().size(), 2)

	var text := "é😀"
	var utf8 := text.to_utf8_buffer()
	assert_eq(utf8.size(), 6)
	var writer = _variant_writer()
	writer.write_variant(text, BinaryWriter.U8)
	assert_no_error(writer)
	writer.close()
	var expected := PackedByteArray([0x04, utf8.size()])
	expected.append_array(utf8)
	assert_bytes_eq(writer.get_sink().get_data(), expected)



# payload errors after the tag
func test_nan_default_reports_after_tag() -> void:
	var writer = _variant_writer()
	writer.write_variant(NAN)
	assert_error(writer, BinaryWriter.F64_NAN)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_total_bytes(), 1)
	writer.close()
	assert_eq(writer.get_bytes_written(), 1)
	assert_bytes_eq(writer.get_sink().get_data(), [0x03])

func test_inf_default_reports_after_tag() -> void:
	var writer = _variant_writer()
	writer.write_variant(INF)
	assert_error(writer, BinaryWriter.F64_INF)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0x03])

func test_float_format_reject_matrix() -> void:
	var cases := [
		[BinaryWriter.FLOAT_F64, NAN, BinaryWriter.F64_NAN],
		[BinaryWriter.FLOAT_F64, INF, BinaryWriter.F64_INF],
		[BinaryWriter.FLOAT_F64_INF, NAN, BinaryWriter.F64_NAN],
		[BinaryWriter.FLOAT_F32, NAN, BinaryWriter.F32_NAN],
		[BinaryWriter.FLOAT_F32, INF, BinaryWriter.F32_INF],
		[BinaryWriter.FLOAT_F32, 1e39, BinaryWriter.F32_INF],
		[BinaryWriter.FLOAT_F32_INF, NAN, BinaryWriter.F32_NAN],
	]
	for entry in cases:
		var writer = _variant_writer()
		writer.write_variant(entry[1], BinaryWriter.U64, false, BinaryWriter.INT_I64, entry[0])
		assert_error(writer, entry[2], "float format %d" % entry[0])
		assert_eq(writer.get_bytes_written(), 0)
		assert_eq(writer.get_bytes_pending(), 1)
		assert_eq(writer.get_total_bytes(), 1)
		writer.close()
		assert_bytes_eq(writer.get_sink().get_data(), [0x03])

func test_int_range_error_after_tag() -> void:
	var writer = _variant_writer()
	writer.write_variant(300, BinaryWriter.U64, false, BinaryWriter.INT_I8)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0x02])

	var unsigned_writer = _variant_writer()
	unsigned_writer.write_variant(-1, BinaryWriter.U64, false, BinaryWriter.INT_U8)
	assert_error(unsigned_writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(unsigned_writer.get_total_bytes(), 1)

func test_string_prefix_overflow_after_tag() -> void:
	var writer = _variant_writer()
	writer.write_variant("a".repeat(256), BinaryWriter.U8)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0x04])

	var u16_writer = _variant_writer()
	u16_writer.write_variant("a".repeat(65536), BinaryWriter.U16)
	assert_error(u16_writer, BinaryWriter.OUT_OF_RANGE_U16)
	assert_eq(u16_writer.get_bytes_pending(), 1)
	u16_writer.close()
	assert_bytes_eq(u16_writer.get_sink().get_data(), [0x04])

func test_partial_tag_is_flushed_on_close() -> void:
	var writer = _variant_writer()
	writer.write_variant(NAN)
	assert_error(writer, BinaryWriter.F64_NAN)
	assert_eq(writer.get_bytes_pending(), 1)
	# a later valid variant must not be written and must not clear the error
	writer.write_variant(42)
	assert_error(writer, BinaryWriter.F64_NAN)
	assert_eq(writer.get_total_bytes(), 1)
	writer.close()
	assert_eq(writer.get_bytes_written(), 1)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_bytes_eq(writer.get_sink().get_data(), [0x03])



# unsupported variants
func test_unsupported_variant_types_write_nothing() -> void:
	var rid: RID
	var signal_value: Signal
	var callable: Callable
	var unsupported := [
		Vector2(1, 2),
		Vector2i(1, 2),
		Rect2(0, 0, 4, 4),
		Rect2i(0, 0, 4, 4),
		Vector3(1, 2, 3),
		Vector3i(1, 2, 3),
		Transform2D(),
		Vector4(1, 2, 3, 4),
		Vector4i(1, 2, 3, 4),
		Plane(1, 2, 3, 4),
		Quaternion(0, 0, 0, 1),
		AABB(Vector3(), Vector3(1, 1, 1)),
		Basis(),
		Transform3D(),
		Projection(),
		Color(1, 0, 0),
		StringName("name"),
		NodePath("a/b"),
		rid,
		RefCounted.new(),
		callable,
		signal_value,
		Dictionary(),
		[],
		PackedByteArray([1]),
		PackedInt32Array([1]),
		PackedInt64Array([1]),
		PackedFloat32Array([1.0]),
		PackedFloat64Array([1.0]),
		PackedStringArray(["a"]),
		PackedVector2Array([Vector2()]),
		PackedVector3Array([Vector3()]),
		PackedVector4Array([Vector4()]),
		PackedColorArray([Color()]),
	]
	assert_eq(unsupported.size(), 34)
	for value in unsupported:
		assert_true(typeof(value) > 4, "type id %d must be unsupported" % typeof(value))
		var writer = _variant_writer()
		writer.write_variant(value)
		assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE, "type id %d" % typeof(value))
		assert_eq(writer.get_bytes_written(), 0)
		assert_eq(writer.get_bytes_pending(), 0)
		assert_eq(writer.get_total_bytes(), 0)

func test_supported_variant_types_are_nil_through_string() -> void:
	var values := [null, true, 0, 0.0, ""]
	assert_eq(values.size(), 5)
	for i in values.size():
		var writer = _variant_writer()
		writer.write_variant(values[i])
		assert_no_error(writer)
		writer.close()
		var data = writer.get_sink().get_data()
		assert_eq(data[0], i)
		assert_true(data.size() > 1 or i == 0, "type id %d writes a payload" % i)

func test_unsupported_variant_error_is_sticky() -> void:
	var writer = _variant_writer()
	writer.write_variant(Vector2(1, 2))
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(writer.get_total_bytes(), 0)

	writer.write_variant(42)
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(writer.get_total_bytes(), 0)

	writer.write_u8(0xFF)
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(writer.get_total_bytes(), 0)
	writer.close()
	assert_eq(writer.get_sink().get_size(), 0)



# invalid formats
func test_invalid_length_kind_is_rejected() -> void:
	for bad in [-1, 4, 1 << 40]:
		var writer = _variant_writer()
		writer.write_variant(42, bad)
		assert_error(writer, BinaryWriter.UNKNOWN_LENGTH_KIND, "length kind %d" % bad)
		assert_eq(writer.get_bytes_written(), 0)
		assert_eq(writer.get_bytes_pending(), 0)
		assert_eq(writer.get_total_bytes(), 0)

func test_invalid_int_format_is_rejected() -> void:
	for bad in [-1, 8, 100]:
		var writer = _variant_writer()
		writer.write_variant(42, BinaryWriter.U64, false, bad)
		assert_error(writer, BinaryWriter.UNKNOWN_INT_FORMAT, "int format %d" % bad)
		assert_eq(writer.get_total_bytes(), 0)

func test_invalid_float_format_is_rejected() -> void:
	for bad in [-1, 6, 100]:
		var writer = _variant_writer()
		writer.write_variant(1.5, BinaryWriter.U64, false, BinaryWriter.INT_I64, bad)
		assert_error(writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT, "float format %d" % bad)
		assert_eq(writer.get_total_bytes(), 0)

func test_format_validation_precedes_variant_checks() -> void:
	var length_writer = _variant_writer()
	length_writer.write_variant(Vector2(1, 2), 99)
	assert_error(length_writer, BinaryWriter.UNKNOWN_LENGTH_KIND)
	assert_eq(length_writer.get_total_bytes(), 0)

	var int_writer = _variant_writer()
	int_writer.write_variant(Vector2(1, 2), BinaryWriter.U64, false, 99)
	assert_error(int_writer, BinaryWriter.UNKNOWN_INT_FORMAT)
	assert_eq(int_writer.get_total_bytes(), 0)

	var float_writer = _variant_writer()
	float_writer.write_variant([], BinaryWriter.U64, false, BinaryWriter.INT_I64, 99)
	assert_error(float_writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT)
	assert_eq(float_writer.get_total_bytes(), 0)

	var unsupported_writer = _variant_writer()
	unsupported_writer.write_variant(Vector2(1, 2))
	assert_error(unsupported_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(unsupported_writer.get_total_bytes(), 0)



# defaults and argument lists
func test_omitted_arguments_match_explicit_defaults() -> void:
	var values := [null, true, 42, 1.5, "hi"]
	for value in values:
		var implicit_writer = _variant_writer()
		implicit_writer.write_variant(value)
		implicit_writer.close()

		var explicit_writer = _variant_writer()
		explicit_writer.write_variant(
			value, BinaryWriter.U64, false,
			BinaryWriter.INT_I64, BinaryWriter.FLOAT_F64
		)
		explicit_writer.close()
		assert_bytes_eq(
			implicit_writer.get_sink().get_data(),
			explicit_writer.get_sink().get_data(),
			"defaults for type id %d" % typeof(value)
		)

func test_partial_argument_lists_keep_defaults() -> void:
	var expected := [0x02, 0x2A, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]

	var w2 = _variant_writer()
	w2.write_variant(42, BinaryWriter.U8)
	w2.close()
	assert_bytes_eq(w2.get_sink().get_data(), expected)

	var w3 = _variant_writer()
	w3.write_variant(42, BinaryWriter.U8, false)
	w3.close()
	assert_bytes_eq(w3.get_sink().get_data(), expected)

	var w4 = _variant_writer()
	w4.write_variant(42, BinaryWriter.U8, false, BinaryWriter.INT_I64)
	w4.close()
	assert_bytes_eq(w4.get_sink().get_data(), expected)

	var w5 = _variant_writer()
	w5.write_variant(42, BinaryWriter.U8, false, BinaryWriter.INT_I64, BinaryWriter.FLOAT_F32)
	w5.close()
	assert_bytes_eq(w5.get_sink().get_data(), expected)

func test_options_are_independent_per_variant_type() -> void:
	var null_writer = _variant_writer()
	null_writer.write_variant(
		null, BinaryWriter.U8, true, BinaryWriter.INT_I8, BinaryWriter.FLOAT_F32
	)
	null_writer.close()
	assert_bytes_eq(null_writer.get_sink().get_data(), [0x00])

	var bool_writer = _variant_writer()
	bool_writer.write_variant(
		true, BinaryWriter.U16, true, BinaryWriter.INT_U8, BinaryWriter.FLOAT_F32
	)
	bool_writer.close()
	assert_bytes_eq(bool_writer.get_sink().get_data(), [0x01, 0x01])

	var int_writer = _variant_writer()
	int_writer.write_variant(
		300, BinaryWriter.U8, true, BinaryWriter.INT_I8, BinaryWriter.FLOAT_F32
	)
	int_writer.close()
	assert_bytes_eq(int_writer.get_sink().get_data(), [0x02, 0x2C])

	var float_writer = _variant_writer()
	float_writer.write_variant(
		1.5, BinaryWriter.U8, true, BinaryWriter.INT_U8, BinaryWriter.FLOAT_F32
	)
	float_writer.close()
	assert_bytes_eq(float_writer.get_sink().get_data(), [0x03, 0x00, 0x00, 0xC0, 0x3F])

	var string_writer = _variant_writer()
	string_writer.write_variant(
		"ab", BinaryWriter.U8, true, BinaryWriter.INT_U8, BinaryWriter.FLOAT_F32
	)
	string_writer.close()
	assert_bytes_eq(string_writer.get_sink().get_data(), [0x04, 0x02, 0x61, 0x62])



# endianness
func test_big_endian_applies_to_payloads_and_prefixes() -> void:
	var writer = _variant_writer(64, BinaryWriter.BIG)
	writer.write_variant(0x01020304, BinaryWriter.U64, false, BinaryWriter.INT_I32)
	writer.write_variant(1.5)
	writer.write_variant("ab", BinaryWriter.U16)
	writer.write_variant(null)
	writer.close()
	assert_bytes_eq(
		writer.get_sink().get_data(),
		[
			0x02, 0x01, 0x02, 0x03, 0x04,
			0x03, 0x3F, 0xF8, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
			0x04, 0x00, 0x02, 0x61, 0x62,
			0x00,
		]
	)

func test_native_endian_matches_host() -> void:
	var native_bytes := _endian_sequence(BinaryWriter.NATIVE)
	var little_bytes := _endian_sequence(BinaryWriter.LITTLE)
	assert_eq(little_bytes.size(), 25)
	# the supported hosts are little endian, so native must equal little here
	assert_bytes_eq(native_bytes, little_bytes)
	assert_bytes_eq(
		little_bytes,
		[
			0x02, 0x2A, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
			0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF8, 0x3F,
			0x04, 0x02, 0x00, 0x61, 0x62,
			0x01, 0x01,
		]
	)



# sequences and accounting
func test_sequence_of_supported_variants() -> void:
	var writer = _variant_writer()
	writer.write_variant(null)
	writer.write_variant(true)
	writer.write_variant(false)
	writer.write_variant(7)
	writer.write_variant(2.5)
	writer.write_variant("ok")
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 34)
	writer.close()
	assert_bytes_eq(
		writer.get_sink().get_data(),
		[
			0x00,
			0x01, 0x01,
			0x01, 0x00,
			0x02, 0x07, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
			0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x40,
			0x04, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x6F, 0x6B,
		]
	)

func test_accounting_with_small_buffer() -> void:
	var writer = _variant_writer(8)
	writer.write_variant(null)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.write_variant(true)
	assert_eq(writer.get_bytes_pending(), 3)
	writer.write_variant("ab", BinaryWriter.U8)
	assert_eq(writer.get_bytes_pending(), 7)
	# the tag alone overflows, so the 7 pending bytes are flushed first
	writer.write_variant("x", BinaryWriter.U32)
	assert_eq(writer.get_bytes_written(), 8)
	assert_eq(writer.get_bytes_pending(), 5)
	assert_eq(writer.get_total_bytes(), 13)
	writer.close()
	assert_eq(writer.get_bytes_written(), 13)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_bytes_eq(
		writer.get_sink().get_data(),
		[0x00, 0x01, 0x01, 0x04, 0x02, 0x61, 0x62, 0x04, 0x01, 0x00, 0x00, 0x00, 0x78]
	)

func test_zero_buffer_writer_counts_direct_writes() -> void:
	var writer = BinaryWriter.create_to_memory()
	assert_eq(writer.get_buffer_size(), 0)
	writer.write_variant(42)
	assert_eq(writer.get_bytes_written(), 9)
	assert_eq(writer.get_bytes_pending(), 0)
	writer.write_variant("x")
	assert_eq(writer.get_bytes_written(), 19)
	writer.write_variant(null)
	assert_eq(writer.get_bytes_written(), 20)
	assert_eq(writer.get_total_bytes(), 20)
	writer.close()
	assert_eq(writer.get_sink().get_size(), 20)
