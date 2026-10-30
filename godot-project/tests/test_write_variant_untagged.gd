extends "res://tests/framework.gd"

# helpers
func _variant_writer(buffer_size: int = 64, endian: int = 0):
	return memory_writer(buffer_size, endian)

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

func _untagged_bytes(value, endian: int = 0) -> PackedByteArray:
	var writer = _variant_writer(128, endian)
	writer.write_variant_untagged(value)
	assert_no_error(writer)
	writer.close()
	return writer.get_sink().get_data()

func _untagged_bytes_custom(
	value, length_kind: int, truncate: bool, int_format: int, float_format: int, endian: int = 0
) -> PackedByteArray:
	var writer = _variant_writer(128, endian)
	writer.write_variant_untagged(value, length_kind, truncate, int_format, float_format)
	assert_no_error(writer)
	writer.close()
	return writer.get_sink().get_data()

func _tagged_bytes(value, endian: int = 0) -> PackedByteArray:
	var writer = _variant_writer(128, endian)
	writer.write_variant(value)
	assert_no_error(writer)
	writer.close()
	return writer.get_sink().get_data()

func _tagged_bytes_custom(
	value, length_kind: int, truncate: bool, int_format: int, float_format: int, endian: int = 0
) -> PackedByteArray:
	var writer = _variant_writer(128, endian)
	writer.write_variant(value, length_kind, truncate, int_format, float_format)
	assert_no_error(writer)
	writer.close()
	return writer.get_sink().get_data()

func _assert_tag_plus_untagged(
	value, length_kind: int, truncate: bool, int_format: int, float_format: int, endian: int = 0
) -> void:
	var tagged := _tagged_bytes_custom(value, length_kind, truncate, int_format, float_format, endian)
	var untagged := _untagged_bytes_custom(value, length_kind, truncate, int_format, float_format, endian)
	assert_eq(tagged.size(), untagged.size() + 1)
	assert_eq(tagged[0], typeof(value))
	assert_bytes_eq(tagged.slice(1), untagged, "type id %d" % typeof(value))

func _endian_sequence(endian: int) -> PackedByteArray:
	var writer = _variant_writer(128, endian)
	writer.write_variant_untagged(
		0x01020304, BinaryWriter.U64, false, BinaryWriter.INT_I32,
		BinaryWriter.DEFAULT_FLOAT_FORMAT
	)
	writer.write_variant_untagged(1.5)
	writer.write_variant_untagged("ab", BinaryWriter.U16)
	writer.write_variant_untagged(Vector2(1, 2))
	writer.close()
	return writer.get_sink().get_data()



# base payloads
func test_nil_writes_nothing() -> void:
	var writer = _variant_writer()
	writer.write_variant_untagged(null)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 0)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [])
	assert_eq(_untagged_bytes(null).size(), 0)

func test_bool_payload_bytes() -> void:
	assert_bytes_eq(_untagged_bytes(true), [0x01])
	assert_bytes_eq(_untagged_bytes(false), [0x00])

func test_int_default_uses_i64() -> void:
	assert_bytes_eq(
		_untagged_bytes(42),
		[0x2A, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]
	)
	assert_eq(_untagged_bytes(42).size(), 8)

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
		assert_bytes_eq(
			_untagged_bytes_custom(
				entry[1], BinaryWriter.U64, false, entry[0], BinaryWriter.DEFAULT_FLOAT_FORMAT
			),
			entry[2],
			"int format %d" % entry[0]
		)

func test_int_truncate_skips_range_check() -> void:
	assert_bytes_eq(
		_untagged_bytes_custom(
			300, BinaryWriter.U64, true, BinaryWriter.INT_I8, BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		[0x2C]
	)
	assert_bytes_eq(
		_untagged_bytes_custom(
			-1, BinaryWriter.U64, true, BinaryWriter.INT_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		[0xFF]
	)

func test_int_range_error_writes_nothing() -> void:
	var writer = _variant_writer()
	writer.write_variant_untagged(
		300, BinaryWriter.U64, false, BinaryWriter.INT_I8, BinaryWriter.DEFAULT_FLOAT_FORMAT
	)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 0)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [])

func test_float_default_uses_default_float_format() -> void:
	assert_bytes_eq(_untagged_bytes(1.5), _default_float(1.5))
	assert_eq(_untagged_bytes(1.5).size(), default_float_width())

func test_float_default_special_values_report_errors() -> void:
	var nan_writer = _variant_writer()
	nan_writer.write_variant_untagged(NAN)
	assert_error(nan_writer, default_float_nan_error())
	assert_eq(nan_writer.get_total_bytes(), 0)

	var inf_writer = _variant_writer()
	inf_writer.write_variant_untagged(INF)
	assert_error(inf_writer, default_float_inf_error())
	assert_eq(inf_writer.get_total_bytes(), 0)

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
		assert_bytes_eq(
			_untagged_bytes_custom(
				entry[1], BinaryWriter.U64, false, BinaryWriter.INT_I64, entry[0]
			),
			entry[2],
			"float format %d" % entry[0]
		)

func test_float_special_value_matrix() -> void:
	var cases := [
		[BinaryWriter.FLOAT_F64_INF_NAN, NAN, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF8, 0x7F]],
		[BinaryWriter.FLOAT_F64_INF_NAN, INF, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x7F]],
		[BinaryWriter.FLOAT_F64_INF, INF, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x7F]],
		[BinaryWriter.FLOAT_F32_INF_NAN, NAN, [0x00, 0x00, 0xC0, 0x7F]],
		[BinaryWriter.FLOAT_F32_INF_NAN, INF, [0x00, 0x00, 0x80, 0x7F]],
		[BinaryWriter.FLOAT_F32_INF, INF, [0x00, 0x00, 0x80, 0x7F]],
	]
	for entry in cases:
		assert_bytes_eq(
			_untagged_bytes_custom(
				entry[1], BinaryWriter.U64, false, BinaryWriter.INT_I64, entry[0]
			),
			entry[2],
			"float format %d" % entry[0]
		)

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
		writer.write_variant_untagged(
			entry[1], BinaryWriter.U64, false, BinaryWriter.INT_I64, entry[0]
		)
		assert_error(writer, entry[2], "float format %d" % entry[0])
		assert_eq(writer.get_bytes_written(), 0)
		assert_eq(writer.get_bytes_pending(), 0)
		assert_eq(writer.get_total_bytes(), 0)

func test_string_default_uses_u64_length_prefix() -> void:
	assert_bytes_eq(
		_untagged_bytes("hi"),
		[0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x68, 0x69]
	)

func test_string_length_kinds_write_exact_prefixes() -> void:
	var cases := [
		[BinaryWriter.U8, [0x02, 0x61, 0x62]],
		[BinaryWriter.U16, [0x02, 0x00, 0x61, 0x62]],
		[BinaryWriter.U32, [0x02, 0x00, 0x00, 0x00, 0x61, 0x62]],
		[BinaryWriter.U64, [0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x61, 0x62]],
	]
	for entry in cases:
		assert_bytes_eq(
			_untagged_bytes_custom(
				"ab", entry[0], false, BinaryWriter.INT_I64, BinaryWriter.DEFAULT_FLOAT_FORMAT
			),
			entry[1],
			"length kind %d" % entry[0]
		)

func test_string_empty_uses_zero_length() -> void:
	assert_bytes_eq(_untagged_bytes(""), [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])
	assert_bytes_eq(
		_untagged_bytes_custom(
			"", BinaryWriter.U8, false, BinaryWriter.INT_I64, BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		[0x00]
	)

func test_string_unicode_uses_utf8_byte_length() -> void:
	assert_eq("é".length(), 1)
	assert_eq("é".to_utf8_buffer().size(), 2)

	var text := "é😀"
	var utf8 := text.to_utf8_buffer()
	assert_eq(utf8.size(), 6)
	var expected: Array = _i64(utf8.size())
	expected.append_array(utf8)
	assert_bytes_eq(_untagged_bytes(text), expected)
	assert_eq(_untagged_bytes(text).size(), 8 + utf8.size())

func test_string_prefix_overflow_writes_nothing() -> void:
	var writer = _variant_writer()
	writer.write_variant_untagged("a".repeat(256), BinaryWriter.U8)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 0)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [])



# geometry payloads
func test_vector2_payload_bytes() -> void:
	var expected: Array = _default_floats([1.5, -2.5])
	assert_bytes_eq(_untagged_bytes(Vector2(1.5, -2.5)), expected)
	assert_eq(expected.size(), 2 * default_float_width())

func test_vector2i_payload_bytes() -> void:
	var expected: Array = _i64(1)
	expected.append_array(_i64(-2))
	assert_bytes_eq(_untagged_bytes(Vector2i(1, -2)), expected)
	assert_eq(expected.size(), 2 * 8)

func test_rect2_payload_bytes() -> void:
	var expected: Array = _default_floats([1.5, 2.5, 3.5, 4.5])
	assert_bytes_eq(_untagged_bytes(Rect2(1.5, 2.5, 3.5, 4.5)), expected)

func test_rect2i_payload_bytes() -> void:
	var expected: Array = []
	for value in [1, -2, 3, -4]:
		expected.append_array(_i64(value))
	assert_bytes_eq(_untagged_bytes(Rect2i(1, -2, 3, -4)), expected)

func test_vector3_payload_bytes() -> void:
	var expected: Array = _default_floats([1.5, -2.5, 3.5])
	assert_bytes_eq(_untagged_bytes(Vector3(1.5, -2.5, 3.5)), expected)

func test_vector3i_payload_bytes() -> void:
	var expected: Array = []
	for value in [1, -2, 3]:
		expected.append_array(_i64(value))
	assert_bytes_eq(_untagged_bytes(Vector3i(1, -2, 3)), expected)

func test_transform2d_payload_bytes() -> void:
	var value := Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5))
	var expected: Array = _default_floats([1.5, 2.5, 3.5, 4.5, 5.5, 6.5])
	assert_bytes_eq(_untagged_bytes(value), expected)

func test_vector4_payload_bytes() -> void:
	var expected: Array = _default_floats([1.5, 2.5, 3.5, 4.5])
	assert_bytes_eq(_untagged_bytes(Vector4(1.5, 2.5, 3.5, 4.5)), expected)

func test_vector4i_payload_bytes() -> void:
	var expected: Array = []
	for value in [1, -2, 3, -4]:
		expected.append_array(_i64(value))
	assert_bytes_eq(_untagged_bytes(Vector4i(1, -2, 3, -4)), expected)

func test_plane_payload_bytes() -> void:
	var expected: Array = _default_floats([1.5, 2.5, 3.5, 4.5])
	assert_bytes_eq(_untagged_bytes(Plane(Vector3(1.5, 2.5, 3.5), 4.5)), expected)

func test_quaternion_payload_bytes() -> void:
	var expected: Array = _default_floats([1.5, 2.5, 3.5, 4.5])
	assert_bytes_eq(_untagged_bytes(Quaternion(1.5, 2.5, 3.5, 4.5)), expected)

func test_aabb_payload_bytes() -> void:
	var expected: Array = _default_floats([1.5, 2.5, 3.5, 4.5, 5.5, 6.5])
	assert_bytes_eq(
		_untagged_bytes(AABB(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5))),
		expected
	)

func test_basis_payload_bytes() -> void:
	var value := Basis(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5), Vector3(7.5, 8.5, 9.5))
	var expected: Array = _default_floats([1.5, 4.5, 7.5, 2.5, 5.5, 8.5, 3.5, 6.5, 9.5])
	assert_bytes_eq(_untagged_bytes(value), expected)

func test_transform3d_payload_bytes() -> void:
	var value := Transform3D(
		Basis(Vector3(2.0, 0.0, 0.0), Vector3(0.0, 3.0, 0.0), Vector3(0.0, 0.0, 4.0)),
		Vector3(10.0, 11.0, 12.0)
	)
	var expected: Array = _default_floats(
		[2.0, 0.0, 0.0, 0.0, 3.0, 0.0, 0.0, 0.0, 4.0, 10.0, 11.0, 12.0]
	)
	assert_bytes_eq(_untagged_bytes(value), expected)

func test_projection_payload_bytes() -> void:
	var value := Projection(
		Vector4(1.5, 2.5, 3.5, 4.5),
		Vector4(5.5, 6.5, 7.5, 8.5),
		Vector4(9.5, 10.5, 11.5, 12.5),
		Vector4(13.5, 14.5, 15.5, 16.5)
	)
	var components: Array = []
	for i in range(1, 17):
		components.append(float(i) + 0.5)
	var expected: Array = _default_floats(components)
	assert_bytes_eq(_untagged_bytes(value), expected)

func test_geometry_explicit_f64_format() -> void:
	var vector_expected: Array = _f64(1.5)
	vector_expected.append_array(_f64(-2.5))
	assert_bytes_eq(
		_untagged_bytes_custom(
			Vector2(1.5, -2.5), BinaryWriter.U64, false,
			BinaryWriter.INT_I64, BinaryWriter.FLOAT_F64
		),
		vector_expected
	)

	var matrix_expected: Array = []
	for value in [1.5, 2.5, 3.5, 4.5, 5.5, 6.5]:
		matrix_expected.append_array(_f64(value))
	assert_bytes_eq(
		_untagged_bytes_custom(
			Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5)),
			BinaryWriter.U64, false, BinaryWriter.INT_I64, BinaryWriter.FLOAT_F64
		),
		matrix_expected
	)

func test_geometry_int_vector_explicit_int_format() -> void:
	assert_bytes_eq(
		_untagged_bytes_custom(
			Vector2i(1, 2), BinaryWriter.U64, false,
			BinaryWriter.INT_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		[0x01, 0x02]
	)
	assert_bytes_eq(
		_untagged_bytes_custom(
			Vector2i(300, -1), BinaryWriter.U64, true,
			BinaryWriter.INT_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		[0x2C, 0xFF]
	)

	var writer = _variant_writer()
	writer.write_variant_untagged(
		Vector2i(300, 2), BinaryWriter.U64, false,
		BinaryWriter.INT_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT
	)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 0)

func test_big_endian_geometry_payloads() -> void:
	var vector_expected: Array = _default_float_be(1.5)
	vector_expected.append_array(_default_float_be(-2.5))
	assert_bytes_eq(_untagged_bytes(Vector2(1.5, -2.5), BinaryWriter.BIG), vector_expected)

	assert_bytes_eq(
		_untagged_bytes_custom(
			Vector2i(0x0102, 0x0304), BinaryWriter.U64, false,
			BinaryWriter.INT_U16, BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
		),
		[0x01, 0x02, 0x03, 0x04]
	)

	var matrix_expected: Array = _default_floats_be([1.5, 2.5, 3.5, 4.5, 5.5, 6.5])
	assert_bytes_eq(
		_untagged_bytes(
			Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5)),
			BinaryWriter.BIG
		),
		matrix_expected
	)



# tag comparisons
func test_write_variant_equals_tag_plus_untagged() -> void:
	var values := [
		null, true, false, 0, 42, -1, 1.5, 2.5, "", "hi", "é",
		Vector2(1.5, -2.5),
		Vector2i(1, -2),
		Rect2(1.5, 2.5, 3.5, 4.5),
		Rect2i(1, -2, 3, -4),
		Vector3(1.5, -2.5, 3.5),
		Vector3i(1, -2, 3),
		Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5)),
		Vector4(1.5, 2.5, 3.5, 4.5),
		Vector4i(1, -2, 3, -4),
		Plane(Vector3(1.5, 2.5, 3.5), 4.5),
		Quaternion(1.5, 2.5, 3.5, 4.5),
		AABB(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5)),
		Basis(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5), Vector3(7.5, 8.5, 9.5)),
		Transform3D(),
		Projection(),
	]
	assert_eq(values.size(), 26)
	for value in values:
		var tagged := _tagged_bytes(value)
		var untagged := _untagged_bytes(value)
		assert_eq(tagged.size(), untagged.size() + 1, "type id %d" % typeof(value))
		assert_eq(tagged[0], typeof(value))
		assert_bytes_eq(tagged.slice(1), untagged, "type id %d" % typeof(value))

func test_tag_plus_untagged_with_explicit_options() -> void:
	_assert_tag_plus_untagged(
		42, BinaryWriter.U8, false, BinaryWriter.INT_I32,
		BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		1.5, BinaryWriter.U16, false, BinaryWriter.INT_I64,
		BinaryWriter.FLOAT_F64, BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		"ab", BinaryWriter.U16, false, BinaryWriter.INT_I64,
		BinaryWriter.FLOAT_F32, BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		Vector2(1.5, -2.5), BinaryWriter.U64, false, BinaryWriter.INT_I64,
		BinaryWriter.FLOAT_F64, BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		Vector2i(1, 2), BinaryWriter.U64, false, BinaryWriter.INT_U8,
		BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		Vector2i(300, -1), BinaryWriter.U64, true, BinaryWriter.INT_U8,
		BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		Quaternion(1.5, 2.5, 3.5, 4.5), BinaryWriter.U8, false, BinaryWriter.INT_U16,
		BinaryWriter.FLOAT_F64, BinaryWriter.LITTLE
	)



# unsupported types
func test_unsupported_variant_types_write_nothing() -> void:
	var rid: RID
	var signal_value: Signal
	var callable: Callable
	var unsupported := [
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
	assert_eq(unsupported.size(), 19)
	for value in unsupported:
		assert_true(typeof(value) > 19, "type id %d must be unsupported" % typeof(value))
		var writer = _variant_writer()
		writer.write_variant_untagged(value)
		assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE, "type id %d" % typeof(value))
		assert_eq(writer.get_bytes_written(), 0)
		assert_eq(writer.get_bytes_pending(), 0)
		assert_eq(writer.get_total_bytes(), 0)

func test_unsupported_variant_error_is_sticky() -> void:
	var writer = _variant_writer()
	writer.write_variant_untagged(Color(1, 0, 0))
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(writer.get_total_bytes(), 0)

	writer.write_variant_untagged(42)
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
		writer.write_variant_untagged(42, bad)
		assert_error(writer, BinaryWriter.UNKNOWN_LENGTH_KIND, "length kind %d" % bad)
		assert_eq(writer.get_bytes_written(), 0)
		assert_eq(writer.get_bytes_pending(), 0)
		assert_eq(writer.get_total_bytes(), 0)

func test_invalid_int_format_is_rejected() -> void:
	for bad in [-1, 8, 100]:
		var writer = _variant_writer()
		writer.write_variant_untagged(42, BinaryWriter.U64, false, bad)
		assert_error(writer, BinaryWriter.UNKNOWN_INT_FORMAT, "int format %d" % bad)
		assert_eq(writer.get_total_bytes(), 0)

func test_invalid_float_format_is_rejected() -> void:
	for bad in [-1, 6, 100]:
		var writer = _variant_writer()
		writer.write_variant_untagged(1.5, BinaryWriter.U64, false, BinaryWriter.INT_I64, bad)
		assert_error(writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT, "float format %d" % bad)
		assert_eq(writer.get_total_bytes(), 0)

func test_format_validation_precedes_payload_and_variant_checks() -> void:
	# length kind is validated before int and float formats
	var length_writer = _variant_writer()
	length_writer.write_variant_untagged(42, 99, false, 99, 99)
	assert_error(length_writer, BinaryWriter.UNKNOWN_LENGTH_KIND)
	assert_eq(length_writer.get_total_bytes(), 0)

	# int format is validated before float format
	var int_writer = _variant_writer()
	int_writer.write_variant_untagged(42, BinaryWriter.U64, false, 99, 99)
	assert_error(int_writer, BinaryWriter.UNKNOWN_INT_FORMAT)
	assert_eq(int_writer.get_total_bytes(), 0)

	# invalid formats win over an unsupported variant and write nothing
	var length_color = _variant_writer()
	length_color.write_variant_untagged(Color(1, 0, 0), 99)
	assert_error(length_color, BinaryWriter.UNKNOWN_LENGTH_KIND)
	assert_eq(length_color.get_total_bytes(), 0)

	var int_color = _variant_writer()
	int_color.write_variant_untagged(Color(1, 0, 0), BinaryWriter.U64, false, 99)
	assert_error(int_color, BinaryWriter.UNKNOWN_INT_FORMAT)
	assert_eq(int_color.get_total_bytes(), 0)

	var float_color = _variant_writer()
	float_color.write_variant_untagged(
		Color(1, 0, 0), BinaryWriter.U64, false, BinaryWriter.INT_I64, 99
	)
	assert_error(float_color, BinaryWriter.UNKNOWN_FLOAT_FORMAT)
	assert_eq(float_color.get_total_bytes(), 0)

	# valid formats reach the unsupported-variant check
	var unsupported_writer = _variant_writer()
	unsupported_writer.write_variant_untagged(Color(1, 0, 0))
	assert_error(unsupported_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(unsupported_writer.get_total_bytes(), 0)



# endianness
func test_big_endian_payloads() -> void:
	var writer = _variant_writer(128, BinaryWriter.BIG)
	writer.write_variant_untagged(
		0x01020304, BinaryWriter.U64, false, BinaryWriter.INT_I32,
		BinaryWriter.DEFAULT_FLOAT_FORMAT
	)
	writer.write_variant_untagged(1.5)
	writer.write_variant_untagged("ab", BinaryWriter.U16)
	writer.write_variant_untagged(Vector2(1, 2))
	assert_no_error(writer)
	writer.close()
	var expected: Array = [0x01, 0x02, 0x03, 0x04]
	expected.append_array(_default_float_be(1.5))
	expected.append_array([0x00, 0x02, 0x61, 0x62])
	expected.append_array(_default_floats_be([1.0, 2.0]))
	assert_bytes_eq(writer.get_sink().get_data(), expected)

func test_native_endian_matches_little() -> void:
	var native_bytes := _endian_sequence(BinaryWriter.NATIVE)
	var little_bytes := _endian_sequence(BinaryWriter.LITTLE)
	assert_eq(little_bytes.size(), 8 + 3 * default_float_width())
	assert_bytes_eq(native_bytes, little_bytes)
	var expected: Array = [0x04, 0x03, 0x02, 0x01]
	expected.append_array(_default_float(1.5))
	expected.append_array([0x02, 0x00, 0x61, 0x62])
	expected.append_array(_default_floats([1.0, 2.0]))
	assert_bytes_eq(little_bytes, expected)



# sequences and accounting
func test_sequence_of_payloads() -> void:
	var writer = _variant_writer(128)
	writer.write_variant_untagged(null)
	writer.write_variant_untagged(true)
	writer.write_variant_untagged(false)
	writer.write_variant_untagged(7)
	writer.write_variant_untagged(2.5)
	writer.write_variant_untagged("ok")
	writer.write_variant_untagged(Vector2(1, 2))
	writer.write_variant_untagged(Vector2i(3, 4))
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 36 + 3 * default_float_width())
	writer.close()
	var expected: Array = [
		0x01,
		0x00,
		0x07, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
	]
	expected.append_array(_default_float(2.5))
	expected.append_array([
		0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x6F, 0x6B,
])
	expected.append_array(_default_floats([1.0, 2.0]))
	expected.append_array(_i64(3))
	expected.append_array(_i64(4))
	assert_bytes_eq(writer.get_sink().get_data(), expected)

func test_accounting_with_small_buffer() -> void:
	var writer = _variant_writer(8)
	writer.write_variant_untagged(null)
	assert_eq(writer.get_bytes_pending(), 0)
	writer.write_variant_untagged(true)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 1)
	writer.write_variant_untagged("ab", BinaryWriter.U8)
	assert_eq(writer.get_bytes_pending(), 4)
	# components are appended one by one, so the 8-byte buffer flushes mid-payload
	writer.write_variant_untagged(Vector2i(1, 2))
	assert_eq(writer.get_bytes_written(), 12)
	assert_eq(writer.get_bytes_pending(), 8)
	assert_eq(writer.get_total_bytes(), 20)
	writer.close()
	assert_eq(writer.get_bytes_written(), 20)
	assert_eq(writer.get_bytes_pending(), 0)
	var expected: Array = [0x01, 0x02, 0x61, 0x62]
	expected.append_array(_i64(1))
	expected.append_array(_i64(2))
	assert_bytes_eq(writer.get_sink().get_data(), expected)

func test_zero_buffer_writes_directly() -> void:
	var writer = BinaryWriter.create_to_memory()
	assert_eq(writer.get_buffer_size(), 0)
	writer.write_variant_untagged(42)
	assert_eq(writer.get_bytes_written(), 8)
	assert_eq(writer.get_bytes_pending(), 0)
	writer.write_variant_untagged("x", BinaryWriter.U8)
	assert_eq(writer.get_bytes_written(), 10)
	writer.write_variant_untagged(null)
	assert_eq(writer.get_bytes_written(), 10)
	assert_eq(writer.get_total_bytes(), 10)
	writer.close()
	assert_eq(writer.get_sink().get_size(), 10)

func test_partial_argument_lists_keep_defaults() -> void:
	var expected := _untagged_bytes(42)

	var w2 = _variant_writer()
	w2.write_variant_untagged(42, BinaryWriter.U8)
	w2.close()
	assert_bytes_eq(w2.get_sink().get_data(), expected)

	var w3 = _variant_writer()
	w3.write_variant_untagged(42, BinaryWriter.U8, false)
	w3.close()
	assert_bytes_eq(w3.get_sink().get_data(), expected)

	var w4 = _variant_writer()
	w4.write_variant_untagged(42, BinaryWriter.U8, false, BinaryWriter.INT_I64)
	w4.close()
	assert_bytes_eq(w4.get_sink().get_data(), expected)

func test_omitted_arguments_match_explicit_defaults() -> void:
	var values := [null, true, 42, 1.5, "hi", Vector2(1, 2), Vector2i(3, 4)]
	for value in values:
		assert_bytes_eq(
			_untagged_bytes(value),
			_untagged_bytes_custom(
				value, BinaryWriter.U64, false,
				BinaryWriter.INT_I64, BinaryWriter.DEFAULT_FLOAT_FORMAT
			),
			"defaults for type id %d" % typeof(value)
		)



# sticky errors
func test_payload_error_is_sticky() -> void:
	var writer = _variant_writer()
	writer.write_variant_untagged(
		300, BinaryWriter.U64, false, BinaryWriter.INT_I8,
		BinaryWriter.DEFAULT_FLOAT_FORMAT
	)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	assert_eq(writer.get_total_bytes(), 0)

	writer.write_variant_untagged(42)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8, "a valid write must not clear the error")
	assert_eq(writer.get_total_bytes(), 0)

	writer.write_variant_untagged(Color(1, 0, 0))
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8, "the first error is kept")
	assert_eq(writer.get_total_bytes(), 0)
