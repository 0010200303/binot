extends "res://tests/framework.gd"

const I64_MIN := -9223372036854775807 - 1
const I64_MAX := 9223372036854775807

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

func _f32(value: float) -> Array:
	return Array(PackedFloat32Array([value]).to_byte_array())

func _f64(value: float) -> Array:
	return Array(PackedFloat64Array([value]).to_byte_array())

func _default_float_be(value: float) -> Array:
	var bytes: Array = _default_float(value)
	bytes.reverse()
	return bytes

func _default_floats(values: Array) -> Array:
	var bytes: Array = []
	for value in values:
		bytes.append_array(_default_float(value))
	return bytes

func _default_floats_be(values: Array) -> Array:
	var bytes: Array = []
	for value in values:
		bytes.append_array(_default_float_be(value))
	return bytes

func _i64(value: int) -> Array:
	return Array(PackedInt64Array([value]).to_byte_array())

func _variant_bytes(value, endian: int = 0) -> PackedByteArray:
	var writer = _variant_writer(128, endian)
	writer.write_variant(value)
	assert_no_error(writer)
	writer.close()
	return writer.get_sink().get_data()

func _variant_bytes_custom(value, truncate: bool, int_format: int, float_format: int, endian: int = 0) -> PackedByteArray:
	var writer = _variant_writer(128, endian)
	writer.write_variant(value, BinaryWriter.U64, truncate, int_format, float_format)
	assert_no_error(writer)
	writer.close()
	return writer.get_sink().get_data()

func _variant_bytes_len(value, length_kind: int, endian: int = 0) -> PackedByteArray:
	var writer = _variant_writer(256, endian)
	writer.write_variant(value, length_kind)
	assert_no_error(writer)
	writer.close()
	return writer.get_sink().get_data()

func _untagged_bytes_len(value, length_kind: int, endian: int = 0) -> PackedByteArray:
	var writer = _variant_writer(256, endian)
	writer.write_variant_untagged(value, length_kind)
	assert_no_error(writer)
	writer.close()
	return writer.get_sink().get_data()

func _f32_be(value: float) -> Array:
	var bytes: Array = _f32(value)
	bytes.reverse()
	return bytes

func _count_prefix(count: int, length_kind: int, endian: int = 0) -> Array:
	var width := 8
	match length_kind:
		BinaryWriter.U8:
			width = 1
		BinaryWriter.U16:
			width = 2
		BinaryWriter.U32:
			width = 4
		BinaryWriter.U64:
			width = 8
	var bytes: Array = []
	for i in range(width):
		bytes.append((count >> (i * 8)) & 0xFF)
	if endian == BinaryWriter.BIG:
		bytes.reverse()
	return bytes

func _packed_raw_bytes(value) -> Array:
	var bytes: Array = []
	if value is PackedByteArray:
		for byte in value:
			bytes.append(byte)
		return bytes
	bytes.append_array(value.to_byte_array())
	return bytes

func _packed_variant_bytes(
	value, variant_tag: int, packed_tag: int, length_kind: int, endian: int = 0
) -> PackedByteArray:
	var expected: Array = [variant_tag]
	expected.append_array(_count_prefix(value.size(), length_kind, endian))
	expected.append_array([packed_tag])
	expected.append_array(_packed_raw_bytes(value))
	return PackedByteArray(expected)

func _packed_string_bytes(
	values: PackedStringArray, length_kind: int, endian: int = 0
) -> PackedByteArray:
	var expected: Array = [0x22]
	expected.append_array(_count_prefix(values.size(), length_kind, endian))
	expected.append_array([0x2D])
	for text in values:
		var utf8 := text.to_utf8_buffer()
		expected.append_array(_count_prefix(utf8.size(), length_kind, endian))
		expected.append_array(utf8)
	return PackedByteArray(expected)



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

func test_float_default_uses_default_float_format() -> void:
	var writer = _variant_writer()
	writer.write_variant(1.5)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0x03] + _default_float(1.5))

func test_omitted_float_format_matches_explicit_default() -> void:
	var omitted = _variant_writer()
	omitted.write_variant(1.5)
	var explicit = _variant_writer()
	explicit.write_variant(
		1.5, BinaryWriter.U64, false, BinaryWriter.INT_I64, BinaryWriter.DEFAULT_FLOAT_FORMAT
	)
	omitted.close()
	explicit.close()
	assert_bytes_eq(omitted.get_sink().get_data(), explicit.get_sink().get_data())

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
	assert_error(writer, default_float_nan_error())
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_total_bytes(), 1)
	writer.close()
	assert_eq(writer.get_bytes_written(), 1)
	assert_bytes_eq(writer.get_sink().get_data(), [0x03])

func test_inf_default_reports_after_tag() -> void:
	var writer = _variant_writer()
	writer.write_variant(INF)
	assert_error(writer, default_float_inf_error())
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
	assert_error(writer, default_float_nan_error())
	assert_eq(writer.get_bytes_pending(), 1)
	# a later valid variant must not be written and must not clear the error
	writer.write_variant(42)
	assert_error(writer, default_float_nan_error())
	assert_eq(writer.get_total_bytes(), 1)
	writer.close()
	assert_eq(writer.get_bytes_written(), 1)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_bytes_eq(writer.get_sink().get_data(), [0x03])



# geometry variants
func test_geometry_type_ids_match_variant_type_ids() -> void:
	var cases := [
		[Vector2(1, 2), 5],
		[Vector2i(1, 2), 6],
		[Rect2(1, 2, 3, 4), 7],
		[Rect2i(1, 2, 3, 4), 8],
		[Vector3(1, 2, 3), 9],
		[Vector3i(1, 2, 3), 10],
		[Transform2D(), 11],
		[Vector4(1, 2, 3, 4), 12],
		[Vector4i(1, 2, 3, 4), 13],
		[Plane(1, 2, 3, 4), 14],
		[Quaternion(1, 2, 3, 4), 15],
		[AABB(Vector3(1, 2, 3), Vector3(4, 5, 6)), 16],
		[Basis(), 17],
		[Transform3D(), 18],
		[Projection(), 19],
	]
	for entry in cases:
		assert_eq(typeof(entry[0]), entry[1])
		assert_eq(_variant_bytes(entry[0])[0], entry[1], "tag for type id %d" % entry[1])

func test_vector2_variant_bytes() -> void:
	var expected: Array = [0x05]
	expected.append_array(_default_floats([1.5, -2.5]))
	assert_bytes_eq(_variant_bytes(Vector2(1.5, -2.5)), expected)
	assert_eq(_variant_bytes(Vector2(1, 2)).size(), 1 + 2 * default_float_width())

func test_vector2i_variant_bytes() -> void:
	var expected: Array = [0x06]
	expected.append_array(_i64(1))
	expected.append_array(_i64(-2))
	assert_bytes_eq(_variant_bytes(Vector2i(1, -2)), expected)
	assert_eq(expected.size(), 1 + 2 * 8)

func test_rect2_variant_bytes() -> void:
	var expected: Array = [0x07]
	expected.append_array(_default_floats([1.5, 2.5, 3.5, 4.5]))
	assert_bytes_eq(_variant_bytes(Rect2(1.5, 2.5, 3.5, 4.5)), expected)

func test_rect2i_variant_bytes() -> void:
	var expected: Array = [0x08]
	for value in [1, -2, 3, -4]:
		expected.append_array(_i64(value))
	assert_bytes_eq(_variant_bytes(Rect2i(1, -2, 3, -4)), expected)

func test_vector3_variant_bytes() -> void:
	var expected: Array = [0x09]
	expected.append_array(_default_floats([1.5, -2.5, 3.5]))
	assert_bytes_eq(_variant_bytes(Vector3(1.5, -2.5, 3.5)), expected)

func test_vector3i_variant_bytes() -> void:
	var expected: Array = [0x0A]
	for value in [1, -2, 3]:
		expected.append_array(_i64(value))
	assert_bytes_eq(_variant_bytes(Vector3i(1, -2, 3)), expected)

func test_transform2d_variant_bytes() -> void:
	var value := Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5))
	var expected: Array = [0x0B]
	expected.append_array(_default_floats([1.5, 2.5, 3.5, 4.5, 5.5, 6.5]))
	assert_bytes_eq(_variant_bytes(value), expected)

func test_vector4_variant_bytes() -> void:
	var expected: Array = [0x0C]
	expected.append_array(_default_floats([1.5, 2.5, 3.5, 4.5]))
	assert_bytes_eq(_variant_bytes(Vector4(1.5, 2.5, 3.5, 4.5)), expected)

func test_vector4i_variant_bytes() -> void:
	var expected: Array = [0x0D]
	for value in [1, -2, 3, -4]:
		expected.append_array(_i64(value))
	assert_bytes_eq(_variant_bytes(Vector4i(1, -2, 3, -4)), expected)

func test_plane_variant_bytes() -> void:
	var expected: Array = [0x0E]
	expected.append_array(_default_floats([1.5, 2.5, 3.5, 4.5]))
	assert_bytes_eq(_variant_bytes(Plane(Vector3(1.5, 2.5, 3.5), 4.5)), expected)

func test_quaternion_variant_bytes() -> void:
	var expected: Array = [0x0F]
	expected.append_array(_default_floats([1.5, 2.5, 3.5, 4.5]))
	assert_bytes_eq(_variant_bytes(Quaternion(1.5, 2.5, 3.5, 4.5)), expected)

func test_aabb_variant_bytes() -> void:
	var expected: Array = [0x10]
	expected.append_array(_default_floats([1.5, 2.5, 3.5, 4.5, 5.5, 6.5]))
	assert_bytes_eq(
		_variant_bytes(AABB(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5))),
		expected
	)

func test_basis_variant_bytes() -> void:
	var value := Basis(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5), Vector3(7.5, 8.5, 9.5))
	var expected: Array = [0x11]
	# payload is written row by row
	expected.append_array(_default_floats([1.5, 4.5, 7.5, 2.5, 5.5, 8.5, 3.5, 6.5, 9.5]))
	assert_bytes_eq(_variant_bytes(value), expected)

func test_transform3d_variant_bytes() -> void:
	var value := Transform3D(
		Basis(Vector3(2.0, 0.0, 0.0), Vector3(0.0, 3.0, 0.0), Vector3(0.0, 0.0, 4.0)),
		Vector3(10.0, 11.0, 12.0)
	)
	var expected: Array = [0x12]
	expected.append_array(_default_floats(
		[2.0, 0.0, 0.0, 0.0, 3.0, 0.0, 0.0, 0.0, 4.0, 10.0, 11.0, 12.0]
	))
	assert_bytes_eq(_variant_bytes(value), expected)

func test_projection_variant_bytes() -> void:
	var value := Projection(
		Vector4(1.5, 2.5, 3.5, 4.5),
		Vector4(5.5, 6.5, 7.5, 8.5),
		Vector4(9.5, 10.5, 11.5, 12.5),
		Vector4(13.5, 14.5, 15.5, 16.5)
	)
	var components: Array = []
	for i in range(1, 17):
		components.append(float(i) + 0.5)
	var expected: Array = [0x13]
	expected.append_array(_default_floats(components))
	assert_bytes_eq(_variant_bytes(value), expected)

func test_geometry_explicit_f64_format() -> void:
	var expected: Array = [0x05]
	expected.append_array(_f64(1.5))
	expected.append_array(_f64(-2.5))
	assert_bytes_eq(
		_variant_bytes_custom(
			Vector2(1.5, -2.5), false, BinaryWriter.INT_I64, BinaryWriter.FLOAT_F64
		),
		expected
	)

	var matrix_expected: Array = [0x0B]
	for value in [1.5, 2.5, 3.5, 4.5, 5.5, 6.5]:
		matrix_expected.append_array(_f64(value))
	assert_bytes_eq(
		_variant_bytes_custom(
			Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5)),
			false, BinaryWriter.INT_I64, BinaryWriter.FLOAT_F64
		),
		matrix_expected
	)

func test_geometry_int_vector_explicit_int_format() -> void:
	assert_bytes_eq(
		_variant_bytes_custom(
			Vector2i(1, 2), false, BinaryWriter.INT_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		[0x06, 0x01, 0x02]
	)
	# truncate casts oversized components instead of failing
	assert_bytes_eq(
		_variant_bytes_custom(
			Vector2i(300, -1), true, BinaryWriter.INT_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		[0x06, 0x2C, 0xFF]
	)
	# without truncate the first out-of-range component fails after the tag
	var writer = _variant_writer()
	writer.write_variant(
		Vector2i(300, 2), BinaryWriter.U64, false,
		BinaryWriter.INT_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT
	)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0x06])

func test_big_endian_geometry_payloads() -> void:
	var vector_expected: Array = [0x05]
	vector_expected.append_array(_default_float_be(1.5))
	vector_expected.append_array(_default_float_be(-2.5))
	assert_bytes_eq(_variant_bytes(Vector2(1.5, -2.5), BinaryWriter.BIG), vector_expected)

	assert_bytes_eq(
		_variant_bytes_custom(
			Vector2i(0x0102, 0x0304), false,
			BinaryWriter.INT_U16, BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
		),
		[0x06, 0x01, 0x02, 0x03, 0x04]
	)

	var matrix_expected: Array = [0x0B]
	matrix_expected.append_array(_default_floats_be([1.5, 2.5, 3.5, 4.5, 5.5, 6.5]))
	assert_bytes_eq(
		_variant_bytes(
			Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5)),
			BinaryWriter.BIG
		),
		matrix_expected
	)



# color and packed arrays
func test_color_variant_bytes() -> void:
	var color := Color(0.25, -0.5, 1.75, 0.0)
	assert_eq(typeof(color), 20)
	var expected: Array = [0x14]
	expected.append_array(_f32(0.25))
	expected.append_array(_f32(-0.5))
	expected.append_array(_f32(1.75))
	expected.append_array(_f32(0.0))
	assert_bytes_eq(_variant_bytes(color), expected)
	assert_eq(expected.size(), 1 + 4 * 4)

func test_color_float_format_is_ignored() -> void:
	var color := Color(0.25, 0.5, 0.75, 1.0)
	var default_bytes := _variant_bytes(color)
	var f64_bytes := _variant_bytes_custom(
		color, false, BinaryWriter.INT_I64, BinaryWriter.FLOAT_F64
	)
	assert_bytes_eq(f64_bytes, default_bytes, "write_color always writes f32")

func test_color_big_endian_bytes() -> void:
	var color := Color(0.25, 0.5, 0.75, 1.0)
	var expected: Array = [0x14]
	for channel in [0.25, 0.5, 0.75, 1.0]:
		expected.append_array(_f32_be(channel))
	assert_bytes_eq(_variant_bytes(color, BinaryWriter.BIG), expected)

func test_supported_variant_type_ids() -> void:
	var cases := [
		[Color(0.25, 0.5, 0.75, 1.0), 20],
		[PackedByteArray([1]), 29],
		[PackedInt32Array([1]), 30],
		[PackedInt64Array([1]), 31],
		[PackedFloat32Array([1.0]), 32],
		[PackedFloat64Array([1.0]), 33],
		[PackedStringArray(["a"]), 34],
		[PackedVector2Array([Vector2(1, 2)]), 35],
		[PackedVector3Array([Vector3(1, 2, 3)]), 36],
		[PackedColorArray([Color(1, 0, 0)]), 37],
		[PackedVector4Array([Vector4(1, 2, 3, 4)]), 38],
	]
	assert_eq(cases.size(), 11)
	for entry in cases:
		assert_eq(typeof(entry[0]), entry[1])
		assert_eq(_variant_bytes(entry[0])[0], entry[1], "tag for type id %d" % entry[1])

func test_packed_byte_array_variant_bytes() -> void:
	var value := PackedByteArray([0, 1, 127, 255])
	assert_bytes_eq(
		_variant_bytes(value),
		_packed_variant_bytes(value, 0x1D, 0x28, BinaryWriter.U64)
	)
	assert_eq(_variant_bytes(value).size(), 1 + 8 + 1 + 4)

func test_packed_int32_array_variant_bytes() -> void:
	var value := PackedInt32Array([1, -2, 2147483647, -2147483648])
	assert_bytes_eq(
		_variant_bytes(value),
		_packed_variant_bytes(value, 0x1E, 0x29, BinaryWriter.U64)
	)

func test_packed_int64_array_variant_bytes() -> void:
	# int64 packed arrays used to miss their dispatch branch
	var value := PackedInt64Array([1, -2, I64_MIN, I64_MAX])
	var expected := _packed_variant_bytes(value, 0x1F, 0x2A, BinaryWriter.U64)
	assert_bytes_eq(_variant_bytes(value), expected)
	assert_eq(expected.size(), 1 + 8 + 1 + 4 * 8)

func test_packed_float32_array_variant_bytes() -> void:
	var value := PackedFloat32Array([1.5, -2.5, 0.0, 1e30])
	assert_bytes_eq(
		_variant_bytes(value),
		_packed_variant_bytes(value, 0x20, 0x2B, BinaryWriter.U64)
	)

func test_packed_float64_array_variant_bytes() -> void:
	var value := PackedFloat64Array([1.5, -2.5, INF])
	assert_bytes_eq(
		_variant_bytes(value),
		_packed_variant_bytes(value, 0x21, 0x2C, BinaryWriter.U64)
	)

func test_packed_string_array_variant_bytes() -> void:
	var value := PackedStringArray(["a", "bc", ""])
	assert_bytes_eq(
		_variant_bytes(value),
		_packed_string_bytes(value, BinaryWriter.U64)
	)

func test_packed_vector2_array_variant_bytes() -> void:
	var value := PackedVector2Array([Vector2(1.5, -2.5), Vector2(0.0, 1.0)])
	var expected := _packed_variant_bytes(value, 0x23, 0x2E, BinaryWriter.U64)
	assert_bytes_eq(_variant_bytes(value), expected)
	assert_eq(expected.size(), 1 + 8 + 1 + 2 * 2 * default_float_width())
	# float_format is validated but does not convert the raw payload
	assert_bytes_eq(
		_variant_bytes_custom(value, false, BinaryWriter.INT_I64, BinaryWriter.FLOAT_F64),
		_variant_bytes(value),
		"packed vector payload stays raw"
	)

func test_packed_vector3_array_variant_bytes() -> void:
	var value := PackedVector3Array([Vector3(1.5, -2.5, 3.5)])
	var expected := _packed_variant_bytes(value, 0x24, 0x2F, BinaryWriter.U64)
	assert_bytes_eq(_variant_bytes(value), expected)
	assert_eq(expected.size(), 1 + 8 + 1 + 3 * default_float_width())

func test_packed_vector4_array_variant_bytes() -> void:
	var value := PackedVector4Array([Vector4(1.5, 2.5, 3.5, -4.5)])
	var expected := _packed_variant_bytes(value, 0x26, 0x31, BinaryWriter.U64)
	assert_bytes_eq(_variant_bytes(value), expected)
	assert_eq(expected.size(), 1 + 8 + 1 + 4 * default_float_width())

func test_packed_color_array_variant_bytes() -> void:
	var value := PackedColorArray([
		Color(0.25, 0.5, 0.75, 1.0),
		Color(-0.5, 1.75, 0.0, 0.5),
	])
	var expected := _packed_variant_bytes(value, 0x25, 0x30, BinaryWriter.U64)
	assert_bytes_eq(_variant_bytes(value), expected)
	assert_eq(expected.size(), 1 + 8 + 1 + 2 * 4 * 4)

func test_packed_arrays_empty() -> void:
	var cases := [
		[PackedByteArray(), 0x1D, 0x28],
		[PackedInt32Array(), 0x1E, 0x29],
		[PackedInt64Array(), 0x1F, 0x2A],
		[PackedFloat32Array(), 0x20, 0x2B],
		[PackedFloat64Array(), 0x21, 0x2C],
		[PackedVector2Array(), 0x23, 0x2E],
		[PackedVector3Array(), 0x24, 0x2F],
		[PackedColorArray(), 0x25, 0x30],
		[PackedVector4Array(), 0x26, 0x31],
	]
	assert_eq(cases.size(), 9)
	for entry in cases:
		var expected := _packed_variant_bytes(
			entry[0], entry[1], entry[2], BinaryWriter.U64
		)
		assert_eq(expected.size(), 1 + 8 + 1)
		assert_bytes_eq(_variant_bytes(entry[0]), expected, "type id %d" % entry[1])
	assert_bytes_eq(
		_variant_bytes(PackedStringArray()),
		_packed_string_bytes(PackedStringArray(), BinaryWriter.U64)
	)

func test_packed_array_length_kinds() -> void:
	var value := PackedInt32Array([1, -2])
	for length_kind in [
		BinaryWriter.U8, BinaryWriter.U16, BinaryWriter.U32, BinaryWriter.U64
	]:
		assert_bytes_eq(
			_variant_bytes_len(value, length_kind),
			_packed_variant_bytes(value, 0x1E, 0x29, length_kind),
			"length kind %d" % length_kind
		)
	var u8_bytes := _variant_bytes_len(value, BinaryWriter.U8)
	var u64_bytes := _variant_bytes_len(value, BinaryWriter.U64)
	assert_eq(u8_bytes.size() + 7, u64_bytes.size())

	# packed string inner prefixes honour length_kind too
	var strings := PackedStringArray(["a", "bc"])
	assert_bytes_eq(
		_variant_bytes_len(strings, BinaryWriter.U8),
		_packed_string_bytes(strings, BinaryWriter.U8)
	)
	assert_bytes_eq(
		_variant_bytes_len(strings, BinaryWriter.U32),
		_packed_string_bytes(strings, BinaryWriter.U32)
	)

func test_packed_array_big_endian_prefixes() -> void:
	var value := PackedInt32Array([1, 2])
	var expected: Array = [0x1E]
	expected.append_array(_count_prefix(2, BinaryWriter.U64, BinaryWriter.BIG))
	expected.append_array([0x29])
	expected.append_array(value.to_byte_array())
	assert_bytes_eq(_variant_bytes(value, BinaryWriter.BIG), expected)

	var expected_u16: Array = [0x1E]
	expected_u16.append_array(_count_prefix(2, BinaryWriter.U16, BinaryWriter.BIG))
	expected_u16.append_array([0x29])
	expected_u16.append_array(value.to_byte_array())
	assert_bytes_eq(
		_variant_bytes_len(value, BinaryWriter.U16, BinaryWriter.BIG), expected_u16
	)

	# packed string length prefixes are swapped, string bytes stay raw
	var strings := PackedStringArray(["ab"])
	var string_expected: Array = [0x22]
	string_expected.append_array(_count_prefix(1, BinaryWriter.U16, BinaryWriter.BIG))
	string_expected.append_array([0x2D])
	string_expected.append_array(_count_prefix(2, BinaryWriter.U16, BinaryWriter.BIG))
	string_expected.append_array([0x61, 0x62])
	assert_bytes_eq(
		_variant_bytes_len(strings, BinaryWriter.U16, BinaryWriter.BIG),
		string_expected
	)

	# packed payloads stay host order even for a big-endian writer
	var colors := PackedColorArray([Color(0.25, 0.5, 0.75, 1.0)])
	var color_expected: Array = [0x25]
	color_expected.append_array(_count_prefix(1, BinaryWriter.U64, BinaryWriter.BIG))
	color_expected.append_array([0x30])
	color_expected.append_array(colors.to_byte_array())
	assert_bytes_eq(_variant_bytes(colors, BinaryWriter.BIG), color_expected)

func test_packed_and_color_tag_plus_untagged() -> void:
	var values := [
		Color(0.25, -0.5, 1.75, 0.0),
		PackedByteArray([1, 2]),
		PackedInt32Array([1, -2]),
		PackedInt64Array([1, -2]),
		PackedFloat32Array([1.5, -2.5]),
		PackedFloat64Array([1.5, -2.5]),
		PackedStringArray(["a", "bc"]),
		PackedVector2Array([Vector2(1.5, 2.5)]),
		PackedVector3Array([Vector3(1.5, 2.5, 3.5)]),
		PackedColorArray([Color(0.25, 0.5, 0.75, 1.0)]),
		PackedVector4Array([Vector4(1.5, 2.5, 3.5, 4.5)]),
	]
	assert_eq(values.size(), 11)
	for value in values:
		var tagged := _variant_bytes_len(value, BinaryWriter.U64)
		var untagged := _untagged_bytes_len(value, BinaryWriter.U64)
		assert_eq(tagged.size(), untagged.size() + 1)
		assert_eq(tagged[0], typeof(value))
		assert_bytes_eq(tagged.slice(1), untagged, "type id %d" % typeof(value))

	# same check with a short prefix and big endian
	for value in values:
		var tagged := _variant_bytes_len(value, BinaryWriter.U16, BinaryWriter.BIG)
		var untagged := _untagged_bytes_len(value, BinaryWriter.U16, BinaryWriter.BIG)
		assert_eq(tagged[0], typeof(value))
		assert_bytes_eq(tagged.slice(1), untagged, "type id %d" % typeof(value))



# unsupported variants
func test_unsupported_variant_types_write_nothing() -> void:
	var rid: RID
	var signal_value: Signal
	var callable: Callable
	var unsupported := [
		StringName("name"),
		NodePath("a/b"),
		rid,
		RefCounted.new(),
		callable,
		signal_value,
		Dictionary(),
		[],
	]
	assert_eq(unsupported.size(), 8)
	for value in unsupported:
		assert_true(
			typeof(value) >= 21 and typeof(value) <= 28,
			"type id %d must be unsupported" % typeof(value)
		)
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
	writer.write_variant(StringName("name"))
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
	length_writer.write_variant(StringName("name"), 99)
	assert_error(length_writer, BinaryWriter.UNKNOWN_LENGTH_KIND)
	assert_eq(length_writer.get_total_bytes(), 0)

	var int_writer = _variant_writer()
	int_writer.write_variant(StringName("name"), BinaryWriter.U64, false, 99)
	assert_error(int_writer, BinaryWriter.UNKNOWN_INT_FORMAT)
	assert_eq(int_writer.get_total_bytes(), 0)

	var float_writer = _variant_writer()
	float_writer.write_variant([], BinaryWriter.U64, false, BinaryWriter.INT_I64, 99)
	assert_error(float_writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT)
	assert_eq(float_writer.get_total_bytes(), 0)

	var unsupported_writer = _variant_writer()
	unsupported_writer.write_variant(StringName("name"))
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
				BinaryWriter.INT_I64, BinaryWriter.DEFAULT_FLOAT_FORMAT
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
	var default_be := _default_float(1.5)
	default_be.reverse()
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
					0x03,
			]
			+ default_be
			+ [
					0x04, 0x00, 0x02, 0x61, 0x62,
					0x00,
		]
	)

func test_native_endian_matches_host() -> void:
	var native_bytes := _endian_sequence(BinaryWriter.NATIVE)
	var little_bytes := _endian_sequence(BinaryWriter.LITTLE)
	assert_eq(little_bytes.size(), 17 + default_float_width())
	# the supported hosts are little endian, so native must equal little here
	assert_bytes_eq(native_bytes, little_bytes)
	var expected: Array = [
		0x02, 0x2A, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
		0x03,
	]
	expected.append_array(_default_float(1.5))
	expected.append_array([0x04, 0x02, 0x00, 0x61, 0x62, 0x01, 0x01])
	assert_bytes_eq(little_bytes, expected)



# sequences and accounting
func test_sequence_of_supported_variants() -> void:
	var writer = _variant_writer(128)
	writer.write_variant(null)
	writer.write_variant(true)
	writer.write_variant(false)
	writer.write_variant(7)
	writer.write_variant(2.5)
	writer.write_variant("ok")
	writer.write_variant(Vector2(1, 2))
	writer.write_variant(Vector2i(3, 4))
	writer.write_variant(Quaternion(1, 2, 3, 4))
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 45 + 7 * default_float_width())
	writer.close()
	var expected: Array = [
		0x00,
		0x01, 0x01,
		0x01, 0x00,
		0x02, 0x07, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
		0x03,
	]
	expected.append_array(_default_float(2.5))
	expected.append_array([
		0x04, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x6F, 0x6B,
])
	expected.append_array([0x05])
	expected.append_array(_default_floats([1.0, 2.0]))
	expected.append_array([0x06])
	expected.append_array(_i64(3))
	expected.append_array(_i64(4))
	expected.append_array([0x0F])
	expected.append_array(_default_floats([1.0, 2.0, 3.0, 4.0]))
	assert_bytes_eq(writer.get_sink().get_data(), expected)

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
