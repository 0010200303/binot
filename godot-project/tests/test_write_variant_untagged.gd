extends "res://tests/framework.gd"

# special untagged tags for the packed arrays (BinaryWriter::Type 40..49)
const PACKED_BYTE_TAG := 40
const PACKED_INT32_TAG := 41
const PACKED_INT64_TAG := 42
const PACKED_FLOAT32_TAG := 43
const PACKED_FLOAT64_TAG := 44
const PACKED_STRING_TAG := 45
const PACKED_VECTOR2_TAG := 46
const PACKED_VECTOR3_TAG := 47
const PACKED_COLOR_TAG := 48
const PACKED_VECTOR4_TAG := 49

# array type tags written inside an untagged array
# ARRAY_TYPED_MASK/ARRAY_HOMOGENEOUS_MASK are inherited from framework.gd
const ARRAY_UNKNOWN_TAG := 39
const ARRAY_TYPE_TAG := 28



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

func _utf8(text: String) -> Array:
	return Array(text.to_utf8_buffer())

func _le(value: int, width: int) -> Array:
	var out: Array = []
	for i in width:
		out.append((value >> (8 * i)) & 0xFF)
	return out

func _be(value: int, width: int) -> Array:
	var out := _le(value, width)
	out.reverse()
	return out

func _prefix(count: int, kind: int, endian: int = 0) -> Array:
	var width := 0
	match kind:
		BinaryWriter.LENGTH_U8: width = 1
		BinaryWriter.LENGTH_U16: width = 2
		BinaryWriter.LENGTH_U32: width = 4
		BinaryWriter.LENGTH_U64: width = 8
	if endian == BinaryWriter.BIG:
		return _be(count, width)
	return _le(count, width)

func _f32_values(values: Array) -> Array:
	var out: Array = []
	for value in values:
		out.append_array(_f32(value))
	return out

func _f32_values_be(values: Array) -> Array:
	var out: Array = []
	for value in values:
		var bytes: Array = _f32(value)
		bytes.reverse()
		out.append_array(bytes)
	return out

# expected untagged bytes for a packed array: count prefix + special tag + payload
# raw numeric/vector/color payloads are host-order copies, string arrays use the
# same length kind for their inner prefixes
func _packed_expected(value, tag: int, kind: int = BinaryWriter.LENGTH_U64, endian: int = 0) -> Array:
	var count: int = value.size()
	var out: Array = _prefix(count, kind, endian)
	if typeof(value) == TYPE_PACKED_STRING_ARRAY:
		for text in value:
			var utf8: PackedByteArray = text.to_utf8_buffer()
			out.append_array(_prefix(utf8.size(), kind, endian))
			out.append_array(utf8)
	elif typeof(value) == TYPE_PACKED_BYTE_ARRAY:
		out.append_array(Array(value))
	else:
		out.append_array(Array(value.to_byte_array()))
	return out

func _f64_be(value: float) -> Array:
	var bytes := _f64(value)
	bytes.reverse()
	return bytes

# default (u64 prefixes, little endian, i64/f32 formats) untagged payloads for
# every geometry type: [value, payload]
func _geometry_cases() -> Array:
	return [
		[Vector2(1.5, -2.5), _default_floats([1.5, -2.5])],
		[Vector2i(1, -2), _i64(1) + _i64(-2)],
		[Rect2(1.5, 2.5, 3.5, 4.5), _default_floats([1.5, 2.5, 3.5, 4.5])],
		[Rect2i(1, -2, 3, -4), _i64(1) + _i64(-2) + _i64(3) + _i64(-4)],
		[Vector3(1.5, -2.5, 3.5), _default_floats([1.5, -2.5, 3.5])],
		[Vector3i(1, -2, 3), _i64(1) + _i64(-2) + _i64(3)],
		[
			Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5)),
			_default_floats([1.5, 2.5, 3.5, 4.5, 5.5, 6.5]),
		],
		[Vector4(1.5, 2.5, 3.5, 4.5), _default_floats([1.5, 2.5, 3.5, 4.5])],
		[Vector4i(1, -2, 3, -4), _i64(1) + _i64(-2) + _i64(3) + _i64(-4)],
		[Plane(Vector3(1.5, 2.5, 3.5), 4.5), _default_floats([1.5, 2.5, 3.5, 4.5])],
		[Quaternion(1.5, 2.5, 3.5, 4.5), _default_floats([1.5, 2.5, 3.5, 4.5])],
		[
			AABB(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5)),
			_default_floats([1.5, 2.5, 3.5, 4.5, 5.5, 6.5]),
		],
		[
			Basis(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5), Vector3(7.5, 8.5, 9.5)),
			_default_floats([1.5, 4.5, 7.5, 2.5, 5.5, 8.5, 3.5, 6.5, 9.5]),
		],
		[
			Transform3D(
				Basis(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5), Vector3(7.5, 8.5, 9.5)),
				Vector3(10.5, 11.5, 12.5)
			),
			_default_floats(
				[1.5, 4.5, 7.5, 2.5, 5.5, 8.5, 3.5, 6.5, 9.5, 10.5, 11.5, 12.5]
			),
		],
		[
			Projection(
				Vector4(1.5, 2.5, 3.5, 4.5), Vector4(5.5, 6.5, 7.5, 8.5),
				Vector4(9.5, 10.5, 11.5, 12.5), Vector4(13.5, 14.5, 15.5, 16.5)
			),
			_default_floats([
				1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5, 8.5,
				9.5, 10.5, 11.5, 12.5, 13.5, 14.5, 15.5, 16.5,
			]),
		],
	]

# packed profiles: [value, special tag]
func _packed_cases() -> Array:
	return [
		[PackedByteArray([0, 255]), PACKED_BYTE_TAG],
		[PackedInt32Array([1, -2]), PACKED_INT32_TAG],
		[PackedInt64Array([1, -1]), PACKED_INT64_TAG],
		[PackedFloat32Array([1.5, -2.5]), PACKED_FLOAT32_TAG],
		[PackedFloat64Array([1.5, -2.5]), PACKED_FLOAT64_TAG],
		[PackedStringArray(["a", "é"]), PACKED_STRING_TAG],
		[PackedVector2Array([Vector2(1.5, -2.5)]), PACKED_VECTOR2_TAG],
		[PackedVector3Array([Vector3(1, 2, 3)]), PACKED_VECTOR3_TAG],
		[PackedColorArray([Color(1.0, 0.5, 0.25, 1.0)]), PACKED_COLOR_TAG],
		[PackedVector4Array([Vector4(1, 2, 3, 4)]), PACKED_VECTOR4_TAG],
	]

# one-element typed array for every supported builtin: [value, builtin, payload]
func _typed_array_cases() -> Array:
	var cases: Array = []
	cases.append([Array([true], TYPE_BOOL, &"", null), TYPE_BOOL, [0x01]])
	cases.append([Array([1], TYPE_INT, &"", null), TYPE_INT, _i64(1)])
	cases.append([Array([1.5], TYPE_FLOAT, &"", null), TYPE_FLOAT, _default_float(1.5)])
	cases.append([
		Array(["a"], TYPE_STRING, &"", null), TYPE_STRING,
		_prefix(1, BinaryWriter.LENGTH_U64) + _utf8("a"),
	])
	cases.append([
		Array([Color(1.0, 0.5, 0.25, 1.0)], TYPE_COLOR, &"", null), TYPE_COLOR,
		_f32_values([1.0, 0.5, 0.25, 1.0]),
	])
	for case in _geometry_cases():
		cases.append([Array([case[0]], typeof(case[0]), &"", null), typeof(case[0]), case[1]])
	for case in _packed_cases():
		cases.append([
			Array([case[0]], typeof(case[0]), &"", null), typeof(case[0]),
			_packed_expected(case[0], case[1]),
		])
	var arrays_value = Array([[1, 2], [1, "a"]], TYPE_ARRAY, &"", null)
	var arrays_payload: Array = _prefix(2, BinaryWriter.LENGTH_U64)
	arrays_payload.append(ARRAY_HOMOGENEOUS_MASK | TYPE_INT)
	arrays_payload.append_array(_i64(1))
	arrays_payload.append_array(_i64(2))
	arrays_payload.append_array(_prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_UNKNOWN_TAG])
	arrays_payload.append(TYPE_INT)
	arrays_payload.append_array(_i64(1))
	arrays_payload.append(TYPE_STRING)
	arrays_payload.append_array(_prefix(1, BinaryWriter.LENGTH_U64))
	arrays_payload.append_array(_utf8("a"))
	cases.append([arrays_value, TYPE_ARRAY, arrays_payload])
	return cases

func _deep_nested_value(depth: int):
	var value = 1
	for i in depth:
		value = [value]
	return value

func _deep_nested_expected(depth: int) -> Array:
	var out: Array = _prefix(1, BinaryWriter.LENGTH_U64)
	out.append(ARRAY_HOMOGENEOUS_MASK | TYPE_INT)
	out.append_array(_i64(1))
	for i in range(depth - 1):
		out = _prefix(1, BinaryWriter.LENGTH_U64) + [ARRAY_HOMOGENEOUS_MASK | TYPE_ARRAY] + out
	return out

func _untagged_bytes(value, endian: int = 0) -> PackedByteArray:
	var writer = _variant_writer(128, endian)
	writer.write_variant_untagged(value)
	assert_no_error(writer)
	writer.close()
	return writer.get_sink().get_data()

func _untagged_bytes_custom(
	value, length_kind: int, truncate: bool, int_format: int, float_format: int,
	endian: int = 0, allow_homogeneous: bool = true
) -> PackedByteArray:
	var writer = _variant_writer(128, endian)
	writer.write_variant_untagged(
		value, length_kind, int_format_with_truncate(int_format, truncate),
		float_format, allow_homogeneous
	)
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
	value, length_kind: int, truncate: bool, int_format: int, float_format: int,
	endian: int = 0, allow_homogeneous: bool = true
) -> PackedByteArray:
	var writer = _variant_writer(128, endian)
	writer.write_variant(
		value, length_kind, int_format_with_truncate(int_format, truncate),
		float_format, allow_homogeneous
	)
	assert_no_error(writer)
	writer.close()
	return writer.get_sink().get_data()

func _assert_tag_plus_untagged(
	value, length_kind: int, truncate: bool, int_format: int, float_format: int,
	endian: int = 0, allow_homogeneous: bool = true
) -> void:
	var tagged := _tagged_bytes_custom(
		value, length_kind, truncate, int_format, float_format, endian, allow_homogeneous
	)
	var untagged := _untagged_bytes_custom(
		value, length_kind, truncate, int_format, float_format, endian, allow_homogeneous
	)
	assert_eq(tagged.size(), untagged.size() + 1)
	assert_eq(tagged[0], typeof(value))
	assert_bytes_eq(tagged.slice(1), untagged, "type id %d" % typeof(value))

func _endian_sequence(endian: int) -> PackedByteArray:
	var writer = _variant_writer(128, endian)
	writer.write_variant_untagged(0x01020304, BinaryWriter.LENGTH_U64, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT)
	writer.write_variant_untagged(1.5)
	writer.write_variant_untagged("ab", BinaryWriter.LENGTH_U16)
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
		[(BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), 42, [0x2A]],
		[BinaryWriter.LENGTH_U8, 200, [0xC8]],
		[(BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), -300, [0xD4, 0xFE]],
		[BinaryWriter.LENGTH_U16, 60000, [0x60, 0xEA]],
		[(BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), -70000, [0x90, 0xEE, 0xFE, 0xFF]],
		[BinaryWriter.LENGTH_U32, 3000000000, [0x00, 0x5E, 0xD0, 0xB2]],
		[(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), -1, [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]],
		[BinaryWriter.LENGTH_U64, 1, [0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]],
	]
	for entry in cases:
		assert_bytes_eq(
			_untagged_bytes_custom(
				entry[1], BinaryWriter.LENGTH_U64, false, entry[0], BinaryWriter.DEFAULT_FLOAT_FORMAT
			),
			entry[2],
			"int format %d" % entry[0]
		)

func test_int_truncate_skips_range_check() -> void:
	assert_bytes_eq(
		_untagged_bytes_custom(
			300, BinaryWriter.LENGTH_U64, true, (BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		[0x2C]
	)
	assert_bytes_eq(
		_untagged_bytes_custom(
			-1, BinaryWriter.LENGTH_U64, true, BinaryWriter.LENGTH_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		[0xFF]
	)

func test_int_range_error_writes_nothing() -> void:
	var writer = _variant_writer()
	writer.write_variant_untagged(300, BinaryWriter.LENGTH_U64, (BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT)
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
		[BinaryWriter.F32, 1.5, [0x00, 0x00, 0xC0, 0x3F]],
		[(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN), -2.5, [0x00, 0x00, 0x20, 0xC0]],
		[(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), 1.5, [0x00, 0x00, 0xC0, 0x3F]],
		[BinaryWriter.F64, 1.5, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF8, 0x3F]],
		[(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN), -2.5, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0xC0]],
		[(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), 2.5, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x40]],
	]
	for entry in cases:
		assert_bytes_eq(
			_untagged_bytes_custom(
				entry[1], BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), entry[0]
			),
			entry[2],
			"float format %d" % entry[0]
		)

func test_float_special_value_matrix() -> void:
	var cases := [
		[BinaryWriter.F64, NAN, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF8, 0x7F]],
		[BinaryWriter.F64, INF, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x7F]],
		[(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN), INF, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x7F]],
		[BinaryWriter.F32, NAN, [0x00, 0x00, 0xC0, 0x7F]],
		[BinaryWriter.F32, INF, [0x00, 0x00, 0x80, 0x7F]],
		[(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN), INF, [0x00, 0x00, 0x80, 0x7F]],
	]
	for entry in cases:
		assert_bytes_eq(
			_untagged_bytes_custom(
				entry[1], BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), entry[0]
			),
			entry[2],
			"float format %d" % entry[0]
		)

func test_float_format_reject_matrix() -> void:
	var cases := [
		[(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), NAN, BinaryWriter.F64_NAN],
		[(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), INF, BinaryWriter.F64_INF],
		[(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN), NAN, BinaryWriter.F64_NAN],
		[(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), NAN, BinaryWriter.F32_NAN],
		[(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), INF, BinaryWriter.F32_INF],
		[(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), 1e39, BinaryWriter.F32_INF],
		[(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN), NAN, BinaryWriter.F32_NAN],
	]
	for entry in cases:
		var writer = _variant_writer()
		writer.write_variant_untagged(entry[1], BinaryWriter.LENGTH_U64, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), entry[0])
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
		[BinaryWriter.LENGTH_U8, [0x02, 0x61, 0x62]],
		[BinaryWriter.LENGTH_U16, [0x02, 0x00, 0x61, 0x62]],
		[BinaryWriter.LENGTH_U32, [0x02, 0x00, 0x00, 0x00, 0x61, 0x62]],
		[BinaryWriter.LENGTH_U64, [0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x61, 0x62]],
	]
	for entry in cases:
		assert_bytes_eq(
			_untagged_bytes_custom(
				"ab", entry[0], false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT
			),
			entry[1],
			"length kind %d" % entry[0]
		)

func test_string_empty_uses_zero_length() -> void:
	assert_bytes_eq(_untagged_bytes(""), [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])
	assert_bytes_eq(
		_untagged_bytes_custom(
			"", BinaryWriter.LENGTH_U8, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT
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
	writer.write_variant_untagged("a".repeat(256), BinaryWriter.LENGTH_U8)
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
			Vector2(1.5, -2.5), BinaryWriter.LENGTH_U64, false,
			(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)
		),
		vector_expected
	)

	var matrix_expected: Array = []
	for value in [1.5, 2.5, 3.5, 4.5, 5.5, 6.5]:
		matrix_expected.append_array(_f64(value))
	assert_bytes_eq(
		_untagged_bytes_custom(
			Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5)),
			BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)
		),
		matrix_expected
	)

func test_geometry_int_vector_explicit_int_format() -> void:
	assert_bytes_eq(
		_untagged_bytes_custom(
			Vector2i(1, 2), BinaryWriter.LENGTH_U64, false,
			BinaryWriter.LENGTH_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		[0x01, 0x02]
	)
	assert_bytes_eq(
		_untagged_bytes_custom(
			Vector2i(300, -1), BinaryWriter.LENGTH_U64, true,
			BinaryWriter.LENGTH_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		[0x2C, 0xFF]
	)

	var writer = _variant_writer()
	writer.write_variant_untagged(Vector2i(300, 2), BinaryWriter.LENGTH_U64, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT)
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
			Vector2i(0x0102, 0x0304), BinaryWriter.LENGTH_U64, false,
			BinaryWriter.LENGTH_U16, BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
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



# color payload
func test_color_payload_bytes() -> void:
	var expected := _f32_values([1.0, 0.5, 0.25, 1.0])
	assert_eq(expected.size(), 16)
	assert_bytes_eq(_untagged_bytes(Color(1.0, 0.5, 0.25, 1.0)), expected)

	# write_color always emits f32, so the float format argument is ignored
	assert_bytes_eq(
		_untagged_bytes_custom(
			Color(1.0, 0.5, 0.25, 1.0), BinaryWriter.LENGTH_U64, false,
			(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)
		),
		expected
	)
	assert_bytes_eq(
		_untagged_bytes_custom(
			Color(1.0, 0.5, 0.25, 1.0), BinaryWriter.LENGTH_U64, false,
			(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.F32
		),
		expected
	)

func test_color_big_endian_swaps_components() -> void:
	# color is written through write_f32, so BIG swaps each component
	assert_bytes_eq(
		_untagged_bytes(Color(1.0, 0.5, 0.25, 1.0), BinaryWriter.BIG),
		_f32_values_be([1.0, 0.5, 0.25, 1.0])
	)

func test_color_special_components_use_plain_f32_checks() -> void:
	var inf_writer = _variant_writer()
	inf_writer.write_variant_untagged(Color(INF, 0.0, 0.0, 1.0))
	assert_error(inf_writer, BinaryWriter.F32_INF)
	assert_eq(inf_writer.get_total_bytes(), 0)

	var nan_writer = _variant_writer()
	nan_writer.write_variant_untagged(Color(1.0, NAN, 0.0, 1.0))
	assert_error(nan_writer, BinaryWriter.F32_NAN)
	assert_eq(nan_writer.get_total_bytes(), 4) # r written before g fails
	nan_writer.close()
	assert_bytes_eq(nan_writer.get_sink().get_data(), _f32(1.0))



# packed array payloads
func test_packed_byte_array_bytes() -> void:
	var value := PackedByteArray([0x00, 0x01, 0xFE, 0xFF])
	var raw: Array = Array(value)
	var expected: Array = _prefix(4, BinaryWriter.LENGTH_U64) + raw
	assert_eq(raw.size(), 4)
	assert_bytes_eq(_untagged_bytes(value), expected)
	assert_bytes_eq(
		_untagged_bytes_custom(
			value, BinaryWriter.LENGTH_U8, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		_prefix(4, BinaryWriter.LENGTH_U8) + raw
	)
	assert_bytes_eq(
		_untagged_bytes_custom(
			value, BinaryWriter.LENGTH_U16, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		_prefix(4, BinaryWriter.LENGTH_U16) + raw
	)
	assert_bytes_eq(
		_untagged_bytes(PackedByteArray()),
		_prefix(0, BinaryWriter.LENGTH_U64)
	)

func test_packed_int32_array_bytes() -> void:
	var min32 := -2147483647 - 1
	var value := PackedInt32Array([1, -2, min32, 2147483647])
	var raw: Array = Array(value.to_byte_array())
	assert_eq(raw.size(), 16)
	assert_bytes_eq(
		_untagged_bytes(value),
		_prefix(4, BinaryWriter.LENGTH_U64) + raw
	)
	# negative values are raw two's complement bytes
	assert_bytes_eq(
		_untagged_bytes(PackedInt32Array([-1])),
		_prefix(1, BinaryWriter.LENGTH_U64) + [0xFF, 0xFF, 0xFF, 0xFF]
	)
	assert_bytes_eq(
		_untagged_bytes(PackedInt32Array([min32])),
		_prefix(1, BinaryWriter.LENGTH_U64) + [0x00, 0x00, 0x00, 0x80]
	)
	assert_bytes_eq(
		_untagged_bytes_custom(
			value, BinaryWriter.LENGTH_U16, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		_prefix(4, BinaryWriter.LENGTH_U16) + raw
	)

func test_packed_int64_array_bytes() -> void:
	var value := PackedInt64Array([1, -1, 0x0102030405060708])
	var raw: Array = Array(value.to_byte_array())
	assert_eq(raw.size(), 24)
	assert_bytes_eq(
		_untagged_bytes(value),
		_prefix(3, BinaryWriter.LENGTH_U64) + raw
	)
	assert_bytes_eq(
		_untagged_bytes(PackedInt64Array([-1])),
		_prefix(1, BinaryWriter.LENGTH_U64) +
		[0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]
	)
	assert_bytes_eq(
		_untagged_bytes_custom(
			value, BinaryWriter.LENGTH_U8, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		_prefix(3, BinaryWriter.LENGTH_U8) + raw
	)

func test_packed_float32_array_bytes() -> void:
	var value := PackedFloat32Array([1.5, -2.5])
	var raw: Array = Array(value.to_byte_array())
	assert_eq(raw.size(), 8)
	assert_bytes_eq(
		_untagged_bytes(value),
		_prefix(2, BinaryWriter.LENGTH_U64) + raw
	)
	assert_bytes_eq(
		_untagged_bytes(PackedFloat32Array([1.5])),
		_prefix(1, BinaryWriter.LENGTH_U64) + [0x00, 0x00, 0xC0, 0x3F]
	)
	# raw payload skips the float checks, so NaN/Inf are stored as-is
	assert_bytes_eq(
		_untagged_bytes(PackedFloat32Array([NAN, INF])),
		_prefix(2, BinaryWriter.LENGTH_U64) +
		Array(PackedFloat32Array([NAN, INF]).to_byte_array())
	)

func test_packed_float64_array_bytes() -> void:
	var value := PackedFloat64Array([1.5, -2.5])
	var raw: Array = Array(value.to_byte_array())
	assert_eq(raw.size(), 16)
	assert_bytes_eq(
		_untagged_bytes(value),
		_prefix(2, BinaryWriter.LENGTH_U64) + raw
	)
	assert_bytes_eq(
		_untagged_bytes(PackedFloat64Array([1.5])),
		_prefix(1, BinaryWriter.LENGTH_U64) +
		[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF8, 0x3F]
	)

func test_packed_string_array_bytes() -> void:
	var value := PackedStringArray(["a", "bc", "é"])
	var expected: Array = _prefix(3, BinaryWriter.LENGTH_U64)
	for text in value:
		var utf8 := text.to_utf8_buffer()
		expected.append_array(_prefix(utf8.size(), BinaryWriter.LENGTH_U64))
		expected.append_array(utf8)
	assert_bytes_eq(_untagged_bytes(value), expected)

	# the outer count and the inner string prefixes both use the length kind
	for kind in [BinaryWriter.LENGTH_U8, BinaryWriter.LENGTH_U16]:
		assert_bytes_eq(
			_untagged_bytes_custom(
				value, kind, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
				BinaryWriter.DEFAULT_FLOAT_FORMAT
			),
			_packed_expected(value, PACKED_STRING_TAG, kind),
			"length kind %d" % kind
		)
	assert_bytes_eq(
		_untagged_bytes(value, BinaryWriter.BIG),
		_packed_expected(value, PACKED_STRING_TAG, BinaryWriter.LENGTH_U64, BinaryWriter.BIG)
	)
	assert_bytes_eq(
		_untagged_bytes(PackedStringArray()),
		_prefix(0, BinaryWriter.LENGTH_U64)
	)

func test_packed_vector2_array_bytes() -> void:
	var value := PackedVector2Array([Vector2(1.5, -2.5), Vector2(3.5, 4.5)])
	var raw: Array = Array(value.to_byte_array())
	assert_eq(raw.size(), 2 * 2 * default_float_width())
	assert_bytes_eq(
		_untagged_bytes(value),
		_prefix(2, BinaryWriter.LENGTH_U64) + raw
	)
	# float_format is validated but the raw real_t payload is not converted
	assert_bytes_eq(
		_untagged_bytes_custom(
			value, BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)
		),
		_prefix(2, BinaryWriter.LENGTH_U64) + raw
	)
	# BIG swaps the prefix only, the raw copy keeps host order
	assert_bytes_eq(
		_untagged_bytes(value, BinaryWriter.BIG),
		_prefix(2, BinaryWriter.LENGTH_U64, BinaryWriter.BIG) + raw
	)

func test_packed_vector3_array_bytes() -> void:
	var value := PackedVector3Array([Vector3(1.5, -2.5, 3.5)])
	var raw: Array = Array(value.to_byte_array())
	assert_eq(raw.size(), 3 * default_float_width())
	assert_bytes_eq(
		_untagged_bytes(value),
		_prefix(1, BinaryWriter.LENGTH_U64) + raw
	)
	# float_format is validated but the raw real_t payload is not converted
	assert_bytes_eq(
		_untagged_bytes_custom(
			value, BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)
		),
		_prefix(1, BinaryWriter.LENGTH_U64) + raw
	)
	assert_bytes_eq(
		_untagged_bytes(value, BinaryWriter.BIG),
		_prefix(1, BinaryWriter.LENGTH_U64, BinaryWriter.BIG) + raw
	)

func test_packed_vector4_array_bytes() -> void:
	var value := PackedVector4Array([Vector4(1.5, -2.5, 3.5, -4.5)])
	var raw: Array = Array(value.to_byte_array())
	assert_eq(raw.size(), 4 * default_float_width())
	assert_bytes_eq(
		_untagged_bytes(value),
		_prefix(1, BinaryWriter.LENGTH_U64) + raw
	)
	# float_format is validated but the raw real_t payload is not converted
	assert_bytes_eq(
		_untagged_bytes_custom(
			value, BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)
		),
		_prefix(1, BinaryWriter.LENGTH_U64) + raw
	)
	assert_bytes_eq(
		_untagged_bytes(value, BinaryWriter.BIG),
		_prefix(1, BinaryWriter.LENGTH_U64, BinaryWriter.BIG) + raw
	)

func test_packed_color_array_bytes() -> void:
	var value := PackedColorArray([Color(1.0, 0.5, 0.25, 1.0)])
	var raw: Array = Array(value.to_byte_array())
	assert_eq(raw.size(), 16)
	assert_bytes_eq(
		_untagged_bytes(value),
		_prefix(1, BinaryWriter.LENGTH_U64) + raw
	)
	# float_format is validated but the raw float payload is not converted
	assert_bytes_eq(
		_untagged_bytes_custom(
			value, BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)
		),
		_prefix(1, BinaryWriter.LENGTH_U64) + raw
	)
	# BIG swaps the prefix only, the raw copy keeps host order
	assert_bytes_eq(
		_untagged_bytes(value, BinaryWriter.BIG),
		_prefix(1, BinaryWriter.LENGTH_U64, BinaryWriter.BIG) + raw
	)

func test_packed_arrays_empty_all_types() -> void:
	var cases := [
		[PackedByteArray(), PACKED_BYTE_TAG],
		[PackedInt32Array(), PACKED_INT32_TAG],
		[PackedInt64Array(), PACKED_INT64_TAG],
		[PackedFloat32Array(), PACKED_FLOAT32_TAG],
		[PackedFloat64Array(), PACKED_FLOAT64_TAG],
		[PackedStringArray(), PACKED_STRING_TAG],
		[PackedVector2Array(), PACKED_VECTOR2_TAG],
		[PackedVector3Array(), PACKED_VECTOR3_TAG],
		[PackedVector4Array(), PACKED_VECTOR4_TAG],
		[PackedColorArray(), PACKED_COLOR_TAG],
	]
	assert_eq(cases.size(), 10)
	for case in cases:
		assert_bytes_eq(
			_untagged_bytes(case[0]),
			_prefix(0, BinaryWriter.LENGTH_U64),
			"empty packed tag %d" % case[1]
		)
		assert_bytes_eq(
			_untagged_bytes_custom(
				case[0], BinaryWriter.LENGTH_U8, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
				BinaryWriter.DEFAULT_FLOAT_FORMAT
			),
			[0x00],
			"empty packed tag %d u8 prefix" % case[1]
		)

func test_packed_array_length_kind_propagation() -> void:
	var cases := [
		[PackedByteArray([0, 1, 255]), PACKED_BYTE_TAG],
		[PackedInt32Array([1, -2]), PACKED_INT32_TAG],
		[PackedInt64Array([1, -1]), PACKED_INT64_TAG],
		[PackedFloat32Array([1.5, -2.5]), PACKED_FLOAT32_TAG],
		[PackedFloat64Array([1.5, -2.5]), PACKED_FLOAT64_TAG],
		[PackedStringArray(["a", "é"]), PACKED_STRING_TAG],
		[PackedVector2Array([Vector2(1.5, -2.5)]), PACKED_VECTOR2_TAG],
		[PackedVector3Array([Vector3(1, 2, 3)]), PACKED_VECTOR3_TAG],
		[PackedVector4Array([Vector4(1, 2, 3, 4)]), PACKED_VECTOR4_TAG],
		[PackedColorArray([Color(1.0, 0.5, 0.25, 1.0)]), PACKED_COLOR_TAG],
	]
	assert_eq(cases.size(), 10)
	for case in cases:
		for kind in [
			BinaryWriter.LENGTH_U8, BinaryWriter.LENGTH_U16, BinaryWriter.LENGTH_U32, BinaryWriter.LENGTH_U64
		]:
			assert_bytes_eq(
				_untagged_bytes_custom(
					case[0], kind, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
					BinaryWriter.DEFAULT_FLOAT_FORMAT
				),
				_packed_expected(case[0], case[1], kind),
				"tag %d kind %d" % [case[1], kind]
			)
		# big endian prefixes swap, raw payload bytes stay host order
		assert_bytes_eq(
			_untagged_bytes(case[0], BinaryWriter.BIG),
			_packed_expected(case[0], case[1], BinaryWriter.LENGTH_U64, BinaryWriter.BIG),
			"tag %d big endian" % case[1]
		)

func test_packed_array_invalid_formats_rejected() -> void:
	var value := PackedByteArray([0, 1])
	for bad in [4, -1]:
		var writer = _variant_writer()
		writer.write_variant_untagged(value, bad)
		assert_error(writer, BinaryWriter.UNKNOWN_LENGTH_KIND, "length kind %d" % bad)
		assert_eq(writer.get_total_bytes(), 0)

	var int_writer = _variant_writer()
	int_writer.write_variant_untagged(value, BinaryWriter.LENGTH_U64, 16)
	assert_error(int_writer, BinaryWriter.UNKNOWN_INT_FORMAT)
	assert_eq(int_writer.get_total_bytes(), 0)

	# float_format is validated even though the raw payload is not converted
	var float_writer = _variant_writer()
	float_writer.write_variant_untagged(value, BinaryWriter.LENGTH_U64, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), 8)
	assert_error(float_writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT)
	assert_eq(float_writer.get_total_bytes(), 0)

	var color_writer = _variant_writer()
	color_writer.write_variant_untagged(Color(1.0, 0.5, 0.25, 1.0), BinaryWriter.LENGTH_U64, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), 8)
	assert_error(color_writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT)
	assert_eq(color_writer.get_total_bytes(), 0)

func test_packed_array_prefix_overflow_errors() -> void:
	# outer count does not fit the u8 prefix -> nothing written
	var big_count := PackedByteArray()
	big_count.resize(256)
	var overflow_writer = _variant_writer()
	overflow_writer.write_variant_untagged(big_count, BinaryWriter.LENGTH_U8)
	assert_error(overflow_writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(overflow_writer.get_total_bytes(), 0)

	# inner string prefix overflow leaves the bytes written before the failure
	var strings := PackedStringArray(["a", "a".repeat(256)])
	var string_writer = _variant_writer()
	string_writer.write_variant_untagged(strings, BinaryWriter.LENGTH_U8)
	assert_error(string_writer, BinaryWriter.OUT_OF_RANGE_U8)
	var expected: Array = [0x02, 0x01, 0x61]
	assert_eq(string_writer.get_total_bytes(), expected.size())
	string_writer.close()
	assert_bytes_eq(string_writer.get_sink().get_data(), expected)



# array payloads
func test_array_default_prefix_nuance() -> void:
	# untagged writers default to a u64 length prefix while write_array defaults to u32
	var value := [1, 2]
	var direct = _variant_writer()
	direct.write_array(value)
	assert_no_error(direct)
	var untagged = _variant_writer()
	untagged.write_variant_untagged(value)
	assert_no_error(untagged)
	var direct_bytes := finalize(direct)
	var untagged_bytes := finalize(untagged)
	assert_eq(untagged_bytes.size(), direct_bytes.size() + 4, "u64 vs u32 prefix")

	var matched = _variant_writer()
	matched.write_variant_untagged(value, BinaryWriter.LENGTH_U32)
	assert_no_error(matched)
	assert_eq(finalize(matched), direct_bytes)

func test_array_empty_untagged_bytes() -> void:
	assert_bytes_eq(
		_untagged_bytes([]),
		_prefix(0, BinaryWriter.LENGTH_U64) + [ARRAY_UNKNOWN_TAG]
	)
	var typed_empty: Array[int] = []
	assert_bytes_eq(
		_untagged_bytes(typed_empty),
		_prefix(0, BinaryWriter.LENGTH_U64) + [ARRAY_TYPED_MASK | TYPE_INT]
	)
	var typed_empty_strings: Array[String] = []
	assert_bytes_eq(
		_untagged_bytes(typed_empty_strings),
		_prefix(0, BinaryWriter.LENGTH_U64) + [ARRAY_TYPED_MASK | TYPE_STRING]
	)

func test_array_homogeneous_untagged_bytes() -> void:
	var expected: Array = _prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_HOMOGENEOUS_MASK | TYPE_INT]
	expected.append_array(_i64(1))
	expected.append_array(_i64(2))
	assert_eq(expected.size(), 25)
	assert_bytes_eq(_untagged_bytes([1, 2]), expected)

	var colors := [Color(1.0, 0.5, 0.25, 1.0), Color(0.0, 1.0, 0.0, 1.0)]
	var color_expected: Array = _prefix(2, BinaryWriter.LENGTH_U64)
	color_expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_COLOR)
	color_expected.append_array(_f32_values([1.0, 0.5, 0.25, 1.0]))
	color_expected.append_array(_f32_values([0.0, 1.0, 0.0, 1.0]))
	assert_bytes_eq(_untagged_bytes(colors), color_expected)
	assert_eq(color_expected.size(), 41)

func test_array_mixed_untagged_bytes() -> void:
	var expected: Array = _prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_UNKNOWN_TAG]
	expected.append(TYPE_INT)
	expected.append_array(_i64(1))
	expected.append(TYPE_STRING)
	expected.append_array(_prefix(1, BinaryWriter.LENGTH_U64))
	expected.append_array(_utf8("a"))
	assert_eq(expected.size(), 28)
	assert_bytes_eq(_untagged_bytes([1, "a"]), expected)

func test_array_typed_untagged_bytes() -> void:
	var typed: Array[int] = [1, 2]
	var expected: Array = _prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_TYPED_MASK | TYPE_INT]
	expected.append_array(_i64(1))
	expected.append_array(_i64(2))
	assert_bytes_eq(_untagged_bytes(typed), expected)

	var typed_strings: Array[String] = ["a", "bc"]
	var string_expected: Array = _prefix(2, BinaryWriter.LENGTH_U64)
	string_expected.append(ARRAY_TYPED_MASK | TYPE_STRING)
	string_expected.append_array(_prefix(1, BinaryWriter.LENGTH_U64))
	string_expected.append_array(_utf8("a"))
	string_expected.append_array(_prefix(2, BinaryWriter.LENGTH_U64))
	string_expected.append_array(_utf8("bc"))
	assert_bytes_eq(_untagged_bytes(typed_strings), string_expected)

func test_array_length_kind_propagation() -> void:
	for kind in [BinaryWriter.LENGTH_U8, BinaryWriter.LENGTH_U16, BinaryWriter.LENGTH_U32, BinaryWriter.LENGTH_U64]:
		var expected: Array = _prefix(2, kind) + [ARRAY_HOMOGENEOUS_MASK | TYPE_INT]
		expected.append_array(_i64(1))
		expected.append_array(_i64(2))
		assert_bytes_eq(
			_untagged_bytes_custom(
				[1, 2], kind, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
				BinaryWriter.DEFAULT_FLOAT_FORMAT
			),
			expected,
			"array length kind %d" % kind
		)

	# string payloads inside the array also use the array length kind
	for kind in [BinaryWriter.LENGTH_U8, BinaryWriter.LENGTH_U16]:
		var expected: Array = _prefix(1, kind)
		expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_STRING)
		expected.append_array(_prefix(2, kind))
		expected.append_array(_utf8("ab"))
		assert_bytes_eq(
			_untagged_bytes_custom(
				["ab"], kind, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
				BinaryWriter.DEFAULT_FLOAT_FORMAT
			),
			expected,
			"string inner prefix kind %d" % kind
		)

	var typed: Array[int] = [7]
	assert_bytes_eq(
		_untagged_bytes_custom(
			typed, BinaryWriter.LENGTH_U16, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		_prefix(1, BinaryWriter.LENGTH_U16) + [ARRAY_TYPED_MASK | TYPE_INT] + _i64(7)
	)

func test_array_allow_homogeneous_false() -> void:
	var expected: Array = _prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_UNKNOWN_TAG]
	expected.append(TYPE_INT)
	expected.append_array(_i64(1))
	expected.append(TYPE_INT)
	expected.append_array(_i64(2))
	assert_bytes_eq(
		_untagged_bytes_custom(
			[1, 2], BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			BinaryWriter.DEFAULT_FLOAT_FORMAT, 0, false
		),
		expected
	)

	# typed arrays keep the typed layout regardless of allow_homogeneous
	var typed: Array[int] = [1, 2]
	var typed_expected: Array = _prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_TYPED_MASK | TYPE_INT]
	typed_expected.append_array(_i64(1))
	typed_expected.append_array(_i64(2))
	assert_bytes_eq(
		_untagged_bytes_custom(
			typed, BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			BinaryWriter.DEFAULT_FLOAT_FORMAT, 0, false
		),
		typed_expected
	)

	# mixed arrays are unaffected by the flag
	assert_bytes_eq(
		_untagged_bytes_custom(
			[1, "a"], BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			BinaryWriter.DEFAULT_FLOAT_FORMAT, 0, false
		),
		_untagged_bytes([1, "a"])
	)
	# omitted flag defaults to true
	assert_bytes_eq(
		_untagged_bytes([1, 2]),
		_untagged_bytes_custom(
			[1, 2], BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			BinaryWriter.DEFAULT_FLOAT_FORMAT, 0, true
		)
	)
	assert_bytes_ne(
		_untagged_bytes([1, 2]),
		_untagged_bytes_custom(
			[1, 2], BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			BinaryWriter.DEFAULT_FLOAT_FORMAT, 0, false
		)
	)

func test_array_nested_homogeneous() -> void:
	var inner_1: Array = _prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_HOMOGENEOUS_MASK | TYPE_INT]
	inner_1.append_array(_i64(1))
	inner_1.append_array(_i64(2))
	var inner_2: Array = _prefix(1, BinaryWriter.LENGTH_U64) + [ARRAY_HOMOGENEOUS_MASK | TYPE_INT]
	inner_2.append_array(_i64(3))
	var expected: Array = _prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_HOMOGENEOUS_MASK | TYPE_ARRAY]
	expected.append_array(inner_1)
	expected.append_array(inner_2)
	assert_eq(expected.size(), 51)
	assert_bytes_eq(_untagged_bytes([[1, 2], [3]]), expected)

func test_array_mixed_nested() -> void:
	var inner: Array = _prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_HOMOGENEOUS_MASK | TYPE_INT]
	inner.append_array(_i64(2))
	inner.append_array(_i64(3))
	var expected: Array = _prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_UNKNOWN_TAG]
	expected.append(TYPE_INT)
	expected.append_array(_i64(1))
	expected.append(ARRAY_TYPE_TAG)
	expected.append_array(inner)
	assert_eq(expected.size(), 44)
	assert_bytes_eq(_untagged_bytes([1, [2, 3]]), expected)

func test_array_nested_three_levels() -> void:
	var expected: Array = _prefix(1, BinaryWriter.LENGTH_U64) + [ARRAY_HOMOGENEOUS_MASK | TYPE_ARRAY]
	expected.append_array(_prefix(1, BinaryWriter.LENGTH_U64) + [ARRAY_HOMOGENEOUS_MASK | TYPE_ARRAY])
	var inner: Array = _prefix(1, BinaryWriter.LENGTH_U64) + [ARRAY_HOMOGENEOUS_MASK | TYPE_INT]
	inner.append_array(_i64(1))
	expected.append_array(inner)
	assert_eq(expected.size(), 35)
	assert_bytes_eq(_untagged_bytes([[[1]]]), expected)

func test_array_packed_and_color_elements() -> void:
	var packed_values := [PackedByteArray([1, 2]), PackedByteArray([3])]
	var packed_expected: Array = _prefix(2, BinaryWriter.LENGTH_U64)
	packed_expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_PACKED_BYTE_ARRAY)
	packed_expected.append_array(_prefix(2, BinaryWriter.LENGTH_U64) + [1, 2])
	packed_expected.append_array(_prefix(1, BinaryWriter.LENGTH_U64) + [3])
	assert_eq(packed_expected.size(), 28)
	assert_bytes_eq(_untagged_bytes(packed_values), packed_expected)

	var mixed_expected: Array = _prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_UNKNOWN_TAG]
	mixed_expected.append(TYPE_INT)
	mixed_expected.append_array(_i64(1))
	mixed_expected.append(TYPE_PACKED_BYTE_ARRAY)
	mixed_expected.append_array(_prefix(2, BinaryWriter.LENGTH_U64) + [1, 2])
	assert_bytes_eq(_untagged_bytes([1, PackedByteArray([1, 2])]), mixed_expected)

	var color_expected: Array = _prefix(2, BinaryWriter.LENGTH_U64)
	color_expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_COLOR)
	color_expected.append_array(_f32_values([1.0, 0.5, 0.25, 1.0]))
	color_expected.append_array(_f32_values([0.0, 1.0, 0.0, 1.0]))
	assert_bytes_eq(
		_untagged_bytes([Color(1.0, 0.5, 0.25, 1.0), Color(0.0, 1.0, 0.0, 1.0)]),
		color_expected
	)

func test_array_geometry_elements() -> void:
	var values := [Vector2(1.5, -2.5), Vector2(3.5, 4.5)]
	var expected: Array = _prefix(2, BinaryWriter.LENGTH_U64)
	expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_VECTOR2)
	expected.append_array(_f32_values([1.5, -2.5]))
	expected.append_array(_f32_values([3.5, 4.5]))
	assert_eq(expected.size(), 25)
	assert_bytes_eq(_untagged_bytes(values), expected)

	var mixed: Array = _prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_UNKNOWN_TAG]
	mixed.append(TYPE_INT)
	mixed.append_array(_i64(1))
	mixed.append(TYPE_VECTOR2)
	mixed.append_array(_f32_values([1.5, -2.5]))
	assert_bytes_eq(_untagged_bytes([1, Vector2(1.5, -2.5)]), mixed)

func test_array_big_endian() -> void:
	var expected: Array = _prefix(2, BinaryWriter.LENGTH_U64, BinaryWriter.BIG)
	expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_INT)
	expected.append_array(_be(1, 8))
	expected.append_array(_be(2, 8))
	assert_bytes_eq(_untagged_bytes([1, 2], BinaryWriter.BIG), expected)

	var string_expected: Array = _prefix(1, BinaryWriter.LENGTH_U64, BinaryWriter.BIG)
	string_expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_STRING)
	string_expected.append_array(_prefix(2, BinaryWriter.LENGTH_U64, BinaryWriter.BIG))
	string_expected.append_array(_utf8("ab"))
	assert_bytes_eq(_untagged_bytes(["ab"], BinaryWriter.BIG), string_expected)

	# packed payload stays host order, only the array and packed count prefixes swap
	var packed_expected: Array = _prefix(1, BinaryWriter.LENGTH_U64, BinaryWriter.BIG)
	packed_expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_PACKED_BYTE_ARRAY)
	packed_expected.append_array(_prefix(2, BinaryWriter.LENGTH_U64, BinaryWriter.BIG))
	packed_expected.append_array([1, 2])
	assert_bytes_eq(_untagged_bytes([PackedByteArray([1, 2])], BinaryWriter.BIG), packed_expected)

	var color_expected: Array = _prefix(1, BinaryWriter.LENGTH_U64, BinaryWriter.BIG)
	color_expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_COLOR)
	color_expected.append_array(_f32_values_be([1.0, 0.5, 0.25, 1.0]))
	assert_bytes_eq(
		_untagged_bytes([Color(1.0, 0.5, 0.25, 1.0)], BinaryWriter.BIG), color_expected
	)

	var nested_expected: Array = _prefix(2, BinaryWriter.LENGTH_U64, BinaryWriter.BIG)
	nested_expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_ARRAY)
	nested_expected.append_array(_prefix(2, BinaryWriter.LENGTH_U64, BinaryWriter.BIG))
	nested_expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_INT)
	nested_expected.append_array(_be(1, 8))
	nested_expected.append_array(_be(2, 8))
	nested_expected.append_array(_prefix(1, BinaryWriter.LENGTH_U64, BinaryWriter.BIG))
	nested_expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_INT)
	nested_expected.append_array(_be(3, 8))
	assert_eq(nested_expected.size(), 51)
	assert_bytes_eq(_untagged_bytes([[1, 2], [3]], BinaryWriter.BIG), nested_expected)

func test_array_errors_inside_elements() -> void:
	var writer = _variant_writer()
	writer.write_variant_untagged([1, StringName("x")])
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(writer.get_total_bytes(), 0)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [])

	# deep nested unsupported leaves the prior tags and elements written
	var deep_writer = _variant_writer()
	deep_writer.write_variant_untagged([[1], [2, StringName("x")]])
	assert_error(deep_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	var deep_expected: Array = _prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_HOMOGENEOUS_MASK | TYPE_ARRAY]
	deep_expected.append_array(_prefix(1, BinaryWriter.LENGTH_U64) + [ARRAY_HOMOGENEOUS_MASK | TYPE_INT])
	deep_expected.append_array(_i64(1))
	assert_eq(deep_writer.get_total_bytes(), deep_expected.size())
	deep_writer.close()
	assert_bytes_eq(deep_writer.get_sink().get_data(), deep_expected)

	# mixed nested only writes the nested array tag before its prescan fails
	var mixed_writer = _variant_writer()
	mixed_writer.write_variant_untagged([1, [2, StringName("x")]])
	assert_error(mixed_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	var mixed_expected: Array = _prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_UNKNOWN_TAG]
	mixed_expected.append(TYPE_INT)
	mixed_expected.append_array(_i64(1))
	mixed_expected.append(ARRAY_TYPE_TAG)
	assert_eq(mixed_writer.get_total_bytes(), mixed_expected.size())
	mixed_writer.close()
	assert_bytes_eq(mixed_writer.get_sink().get_data(), mixed_expected)

	# the first error is sticky
	var sticky_writer = _variant_writer()
	sticky_writer.write_variant_untagged([1, StringName("x")])
	assert_error(sticky_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	sticky_writer.write_variant_untagged([1, 2])
	assert_error(sticky_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(sticky_writer.get_total_bytes(), 0)

func test_array_invalid_formats_rejected() -> void:
	for bad in [4, -1]:
		var writer = _variant_writer()
		writer.write_variant_untagged([1], bad)
		assert_error(writer, BinaryWriter.UNKNOWN_LENGTH_KIND, "length kind %d" % bad)
		assert_eq(writer.get_total_bytes(), 0)

	var int_writer = _variant_writer()
	int_writer.write_variant_untagged([1], BinaryWriter.LENGTH_U64, 16)
	assert_error(int_writer, BinaryWriter.UNKNOWN_INT_FORMAT)
	assert_eq(int_writer.get_total_bytes(), 0)

	var float_writer = _variant_writer()
	float_writer.write_variant_untagged([1.5], BinaryWriter.LENGTH_U64, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), 8)
	assert_error(float_writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT)
	assert_eq(float_writer.get_total_bytes(), 0)

func test_array_tagged_equals_tag_plus_untagged() -> void:
	var values := [
		[],
		[1, 2],
		[1, "a"],
		[[1, 2], [3]],
		[Color(1.0, 0.5, 0.25, 1.0), Color(0.0, 1.0, 0.0, 1.0)],
		[PackedByteArray([1, 2])],
	]
	assert_eq(values.size(), 6)
	for value in values:
		_assert_tag_plus_untagged(
			value, BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			BinaryWriter.DEFAULT_FLOAT_FORMAT
		)
		_assert_tag_plus_untagged(
			value, BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			BinaryWriter.DEFAULT_FLOAT_FORMAT, 0, false
		)

	var typed: Array[int] = [1, 2]
	_assert_tag_plus_untagged(
		typed, BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
		BinaryWriter.DEFAULT_FLOAT_FORMAT
	)
	_assert_tag_plus_untagged(
		typed, BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
		BinaryWriter.DEFAULT_FLOAT_FORMAT, 0, false
	)
	_assert_tag_plus_untagged(
		[1, 2], BinaryWriter.LENGTH_U8, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
		BinaryWriter.DEFAULT_FLOAT_FORMAT
	)
	_assert_tag_plus_untagged(
		[1, 2], BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
		BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
	)



# typed and nested arrays
func test_typed_arrays_all_supported_builtins() -> void:
	var cases := _typed_array_cases()
	assert_eq(cases.size(), 31)
	for case in cases:
		assert_true(case[0].is_typed(), "builtin %d must be typed" % case[1])
		assert_eq(case[0].get_typed_builtin(), case[1])
		var expected: Array = _prefix(case[0].size(), BinaryWriter.LENGTH_U64)
		expected.append(case[1] | ARRAY_TYPED_MASK)
		expected.append_array(case[2])
		assert_bytes_eq(_untagged_bytes(case[0]), expected, "typed builtin %d" % case[1])
		_assert_tag_plus_untagged(
			case[0], BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			BinaryWriter.DEFAULT_FLOAT_FORMAT
		)

func test_typed_array_length_kind_propagation() -> void:
	var typed: Array[int] = [1]
	for kind in [BinaryWriter.LENGTH_U8, BinaryWriter.LENGTH_U16, BinaryWriter.LENGTH_U32, BinaryWriter.LENGTH_U64]:
		var expected: Array = _prefix(1, kind) + [TYPE_INT | ARRAY_TYPED_MASK]
		expected.append_array(_i64(1))
		assert_bytes_eq(
			_untagged_bytes_custom(
				typed, kind, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
				BinaryWriter.DEFAULT_FLOAT_FORMAT
			),
			expected,
			"typed array length kind %d" % kind
		)

func test_all_types_mixed_array() -> void:
	var values: Array = [null, true, 42, 1.5, "hi", Color(1.0, 0.5, 0.25, 1.0)]
	var payloads: Array = [
		[],
		[0x01],
		_i64(42),
		_default_float(1.5),
		_prefix(2, BinaryWriter.LENGTH_U64) + _utf8("hi"),
		_f32_values([1.0, 0.5, 0.25, 1.0]),
	]
	for case in _geometry_cases():
		values.append(case[0])
		payloads.append(case[1])
	for case in _packed_cases():
		values.append(case[0])
		payloads.append(_packed_expected(case[0], case[1]))

	values.append([1, 2])
	payloads.append(
		_prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_HOMOGENEOUS_MASK | TYPE_INT] +
		_i64(1) + _i64(2)
	)
	var mixed_payload: Array = _prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_UNKNOWN_TAG]
	mixed_payload.append(TYPE_INT)
	mixed_payload.append_array(_i64(1))
	mixed_payload.append(TYPE_STRING)
	mixed_payload.append_array(_prefix(1, BinaryWriter.LENGTH_U64))
	mixed_payload.append_array(_utf8("a"))
	values.append([1, "a"])
	payloads.append(mixed_payload)

	assert_eq(values.size(), 33)
	var expected: Array = _prefix(33, BinaryWriter.LENGTH_U64) + [ARRAY_UNKNOWN_TAG]
	for i in values.size():
		expected.append(typeof(values[i]))
		expected.append_array(payloads[i])
	assert_bytes_eq(_untagged_bytes(values), expected)
	assert_bytes_eq(_tagged_bytes(values), [ARRAY_TYPE_TAG] + expected)

func test_deep_nesting_5_10_20_levels() -> void:
	for depth in [5, 10, 20]:
		var value = _deep_nested_value(depth)
		var expected := _deep_nested_expected(depth)
		assert_eq(expected.size(), 17 + 9 * (depth - 1), "depth %d size" % depth)
		var actual := _untagged_bytes(value)
		assert_eq(actual.size(), expected.size(), "depth %d written size" % depth)
		assert_bytes_eq(actual, expected, "depth %d bytes" % depth)
		for level in depth:
			var tag_index: int = level * 9 + 8
			var wanted_tag: int = (
				(ARRAY_HOMOGENEOUS_MASK | TYPE_INT) if level == depth - 1
				else (ARRAY_HOMOGENEOUS_MASK | TYPE_ARRAY)
			)
			assert_eq(actual[tag_index], wanted_tag, "depth %d level %d tag" % [depth, level])
		_assert_tag_plus_untagged(
			value, BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			BinaryWriter.DEFAULT_FLOAT_FORMAT
		)

func test_typed_array_of_arrays() -> void:
	var typed_arrays: Array[Array] = []
	typed_arrays.append([1, 2])
	typed_arrays.append([1, "a"])
	var inner_typed: Array[int] = [3, 4]
	typed_arrays.append(inner_typed)
	assert_true(typed_arrays.is_typed())
	assert_eq(typed_arrays.get_typed_builtin(), TYPE_ARRAY)

	var expected: Array = _prefix(3, BinaryWriter.LENGTH_U64)
	expected.append(ARRAY_TYPED_MASK | TYPE_ARRAY)
	expected.append_array(
		_prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_HOMOGENEOUS_MASK | TYPE_INT] +
		_i64(1) + _i64(2)
	)
	var mixed_inner: Array = _prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_UNKNOWN_TAG]
	mixed_inner.append(TYPE_INT)
	mixed_inner.append_array(_i64(1))
	mixed_inner.append(TYPE_STRING)
	mixed_inner.append_array(_prefix(1, BinaryWriter.LENGTH_U64))
	mixed_inner.append_array(_utf8("a"))
	expected.append_array(mixed_inner)
	expected.append_array(
		_prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_TYPED_MASK | TYPE_INT] +
		_i64(3) + _i64(4)
	)
	assert_bytes_eq(_untagged_bytes(typed_arrays), expected)
	_assert_tag_plus_untagged(
		typed_arrays, BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
		BinaryWriter.DEFAULT_FLOAT_FORMAT
	)

	# an untyped array containing typed arrays uses the homogeneous array path
	var typed_int = Array([1], TYPE_INT, &"", null)
	var typed_string = Array(["a"], TYPE_STRING, &"", null)
	var outer: Array = [typed_int, typed_string]
	var outer_expected: Array = _prefix(2, BinaryWriter.LENGTH_U64)
	outer_expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_ARRAY)
	outer_expected.append_array(
		_prefix(1, BinaryWriter.LENGTH_U64) + [ARRAY_TYPED_MASK | TYPE_INT] + _i64(1)
	)
	outer_expected.append_array(
		_prefix(1, BinaryWriter.LENGTH_U64) + [ARRAY_TYPED_MASK | TYPE_STRING] +
		_prefix(1, BinaryWriter.LENGTH_U64) + _utf8("a")
	)
	assert_bytes_eq(_untagged_bytes(outer), outer_expected)

func test_arrays_of_empty_typed_arrays_all_builtins() -> void:
	var specs := _typed_array_cases()
	var empties: Array = []
	var expected: Array = _prefix(31, BinaryWriter.LENGTH_U64)
	expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_ARRAY)
	for case in specs:
		empties.append(Array([], case[1], &"", null))
		expected.append_array(_prefix(0, BinaryWriter.LENGTH_U64) + [case[1] | ARRAY_TYPED_MASK])
	assert_eq(empties.size(), 31)
	assert_bytes_eq(_untagged_bytes(empties), expected)
	for i in empties.size():
		assert_true(empties[i].is_typed() and empties[i].is_empty())
		assert_bytes_eq(
			_untagged_bytes(empties[i]),
			_prefix(0, BinaryWriter.LENGTH_U64) + [specs[i][1] | ARRAY_TYPED_MASK],
			"empty typed builtin %d" % specs[i][1]
		)

func test_nested_length_kind_and_endian_propagation() -> void:
	var value: Array = [[1, "ab"], [2.5]]
	var expected: Array = _prefix(2, BinaryWriter.LENGTH_U16, BinaryWriter.BIG)
	expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_ARRAY)
	expected.append_array(_prefix(2, BinaryWriter.LENGTH_U16, BinaryWriter.BIG) + [ARRAY_UNKNOWN_TAG])
	expected.append(TYPE_INT)
	expected.append_array(_be(1, 1))
	expected.append(TYPE_STRING)
	expected.append_array(_prefix(2, BinaryWriter.LENGTH_U16, BinaryWriter.BIG))
	expected.append_array(_utf8("ab"))
	expected.append_array(_prefix(1, BinaryWriter.LENGTH_U16, BinaryWriter.BIG))
	expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_FLOAT)
	expected.append_array(_f64_be(2.5))
	assert_bytes_eq(
		_untagged_bytes_custom(
			value, BinaryWriter.LENGTH_U16, false, BinaryWriter.LENGTH_U8,
			(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), BinaryWriter.BIG
		),
		expected
	)

	# the same nesting with defaults uses u64 prefixes and the f32 default width
	var default_expected: Array = _prefix(2, BinaryWriter.LENGTH_U64)
	default_expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_ARRAY)
	default_expected.append_array(_prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_UNKNOWN_TAG])
	default_expected.append(TYPE_INT)
	default_expected.append_array(_i64(1))
	default_expected.append(TYPE_STRING)
	default_expected.append_array(_prefix(2, BinaryWriter.LENGTH_U64))
	default_expected.append_array(_utf8("ab"))
	default_expected.append_array(_prefix(1, BinaryWriter.LENGTH_U64))
	default_expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_FLOAT)
	default_expected.append_array(_default_float(2.5))
	assert_bytes_eq(_untagged_bytes(value), default_expected)

func test_nested_default_prefix_nuance() -> void:
	# untagged arrays default to u64 count prefixes
	var untagged := _untagged_bytes([1])
	assert_eq(untagged.size(), 17)
	assert_bytes_eq(untagged.slice(0, 8), _i64(1))

	# write_array defaults to u32 count prefixes
	var array_writer = _variant_writer(64)
	array_writer.write_array([1])
	assert_no_error(array_writer)
	array_writer.close()
	var array_bytes: PackedByteArray = array_writer.get_sink().get_data()
	assert_eq(array_bytes.size(), 13)
	assert_bytes_eq(array_bytes.slice(0, 4), [0x01, 0x00, 0x00, 0x00])

	# nested inner arrays keep the u64 prefix too
	var nested := _untagged_bytes([[1]])
	assert_eq(nested.size(), 26)
	assert_bytes_eq(nested.slice(9, 17), _i64(1))
	var same_writer = _variant_writer(64)
	same_writer.write_array([[1]], BinaryWriter.LENGTH_U64)
	assert_no_error(same_writer)
	same_writer.close()
	assert_bytes_eq(same_writer.get_sink().get_data(), nested)

func test_nested_error_partial_bytes() -> void:
	var value: Array = [[[1], [2, StringName("x")]]]
	var writer = _variant_writer(256)
	writer.write_variant_untagged(value)
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)

	var expected: Array = _prefix(1, BinaryWriter.LENGTH_U64)
	expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_ARRAY)
	expected.append_array(_prefix(2, BinaryWriter.LENGTH_U64) + [ARRAY_HOMOGENEOUS_MASK | TYPE_ARRAY])
	expected.append_array(_prefix(1, BinaryWriter.LENGTH_U64) + [ARRAY_HOMOGENEOUS_MASK | TYPE_INT])
	expected.append_array(_i64(1))
	assert_eq(writer.get_total_bytes(), expected.size())

	# the first error is sticky and later writes add nothing
	writer.write_variant_untagged([1, 2])
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(writer.get_total_bytes(), expected.size())
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), expected)

func test_nested_empty_unsupported_typed_arrays() -> void:
	var dicts = Array([], TYPE_DICTIONARY, &"", null)
	var string_names = Array([], TYPE_STRING_NAME, &"", null)
	assert_true(dicts.is_typed())
	assert_eq(dicts.get_typed_builtin(), TYPE_DICTIONARY)

	var nested: Array = [dicts, string_names]
	var expected: Array = _prefix(2, BinaryWriter.LENGTH_U64)
	expected.append(ARRAY_HOMOGENEOUS_MASK | TYPE_ARRAY)
	expected.append_array(_prefix(0, BinaryWriter.LENGTH_U64) + [TYPE_DICTIONARY | ARRAY_TYPED_MASK])
	expected.append_array(_prefix(0, BinaryWriter.LENGTH_U64) + [TYPE_STRING_NAME | ARRAY_TYPED_MASK])
	assert_bytes_eq(_untagged_bytes(nested), expected)
	assert_bytes_eq(
		_untagged_bytes(dicts),
		_prefix(0, BinaryWriter.LENGTH_U64) + [TYPE_DICTIONARY | ARRAY_TYPED_MASK]
	)
	assert_bytes_eq(
		_untagged_bytes(string_names),
		_prefix(0, BinaryWriter.LENGTH_U64) + [TYPE_STRING_NAME | ARRAY_TYPED_MASK]
	)

	# a non-empty unsupported typed array fails the prescan with zero bytes
	var bad = Array([Dictionary()], TYPE_DICTIONARY, &"", null)
	var writer = _variant_writer(128)
	writer.write_variant_untagged(bad)
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(writer.get_total_bytes(), 0)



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
		Color(1.0, 0.5, 0.25, 1.0),
		PackedByteArray([0, 1, 255]),
		PackedInt32Array([1, -2]),
		PackedInt64Array([1, -1]),
		PackedFloat32Array([1.5, -2.5]),
		PackedFloat64Array([1.5, -2.5]),
		PackedStringArray(["a", "é"]),
		PackedVector2Array([Vector2(1.5, -2.5)]),
		PackedVector3Array([Vector3(1, 2, 3)]),
		PackedVector4Array([Vector4(1, 2, 3, 4)]),
		PackedColorArray([Color(1.0, 0.5, 0.25, 1.0)]),
		[],
		[1, 2],
		[1, "a"],
		[[1, 2], [3]],
		[Color(1.0, 0.5, 0.25, 1.0), Color(0.0, 1.0, 0.0, 1.0)],
		[PackedByteArray([1, 2])],
	]
	assert_eq(values.size(), 43)
	for value in values:
		var tagged := _tagged_bytes(value)
		var untagged := _untagged_bytes(value)
		assert_eq(tagged.size(), untagged.size() + 1, "type id %d" % typeof(value))
		assert_eq(tagged[0], typeof(value))
		assert_bytes_eq(tagged.slice(1), untagged, "type id %d" % typeof(value))

func test_tag_plus_untagged_with_explicit_options() -> void:
	_assert_tag_plus_untagged(
		42, BinaryWriter.LENGTH_U8, false, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE),
		BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		1.5, BinaryWriter.LENGTH_U16, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
		(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		"ab", BinaryWriter.LENGTH_U16, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
		(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		Vector2(1.5, -2.5), BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
		(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		Vector2i(1, 2), BinaryWriter.LENGTH_U64, false, BinaryWriter.LENGTH_U8,
		BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		Vector2i(300, -1), BinaryWriter.LENGTH_U64, true, BinaryWriter.LENGTH_U8,
		BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		Quaternion(1.5, 2.5, 3.5, 4.5), BinaryWriter.LENGTH_U8, false, BinaryWriter.LENGTH_U16,
		(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), BinaryWriter.LITTLE
	)
	_assert_tag_plus_untagged(
		Color(1.0, 0.5, 0.25, 1.0), BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
		(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		PackedStringArray(["a", "bc"]), BinaryWriter.LENGTH_U8, false,
		(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		PackedByteArray([0, 255]), BinaryWriter.LENGTH_U16, false,
		(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		PackedInt32Array([1, -2]), BinaryWriter.LENGTH_U16, false,
		(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		PackedFloat32Array([1.5, -2.5]), BinaryWriter.LENGTH_U8, false,
		(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), BinaryWriter.LITTLE
	)
	_assert_tag_plus_untagged(
		PackedFloat64Array([1.5, -2.5]), BinaryWriter.LENGTH_U32, false,
		(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), BinaryWriter.LITTLE
	)
	_assert_tag_plus_untagged(
		PackedVector2Array([Vector2(1.5, -2.5)]), BinaryWriter.LENGTH_U64, false,
		(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		PackedVector3Array([Vector3(1, 2, 3)]), BinaryWriter.LENGTH_U64, false,
		(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		PackedVector4Array([Vector4(1, 2, 3, 4)]), BinaryWriter.LENGTH_U64, false,
		(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		PackedColorArray([Color(1.0, 0.5, 0.25, 1.0)]), BinaryWriter.LENGTH_U64, false,
		(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		PackedInt64Array([1, -1]), BinaryWriter.LENGTH_U64, false,
		(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		[1, 2], BinaryWriter.LENGTH_U8, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
		BinaryWriter.DEFAULT_FLOAT_FORMAT
	)
	_assert_tag_plus_untagged(
		[1, 2], BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
		BinaryWriter.DEFAULT_FLOAT_FORMAT, 0, false
	)
	_assert_tag_plus_untagged(
		[1, "a"], BinaryWriter.LENGTH_U16, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
		BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		[[1, 2], [3]], BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
		BinaryWriter.DEFAULT_FLOAT_FORMAT
	)
	_assert_tag_plus_untagged(
		[Color(1.0, 0.5, 0.25, 1.0)], BinaryWriter.LENGTH_U64, false,
		(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), BinaryWriter.BIG
	)
	_assert_tag_plus_untagged(
		[PackedByteArray([1, 2])], BinaryWriter.LENGTH_U64, false,
		(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
	)

func test_empty_packed_arrays_tag_plus_untagged() -> void:
	var values := [
		PackedByteArray(),
		PackedInt32Array(),
		PackedInt64Array(),
		PackedFloat32Array(),
		PackedFloat64Array(),
		PackedStringArray(),
		PackedVector2Array(),
		PackedVector3Array(),
		PackedVector4Array(),
		PackedColorArray(),
	]
	assert_eq(values.size(), 10)
	for value in values:
		_assert_tag_plus_untagged(
			value, BinaryWriter.LENGTH_U64, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			BinaryWriter.DEFAULT_FLOAT_FORMAT
		)



# unsupported types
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
	]
	assert_eq(unsupported.size(), 7)
	for value in unsupported:
		assert_true(
			typeof(value) >= 21 and typeof(value) <= 27,
			"type id %d must be unsupported" % typeof(value)
		)
		var writer = _variant_writer()
		writer.write_variant_untagged(value)
		assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE, "type id %d" % typeof(value))
		assert_eq(writer.get_bytes_written(), 0)
		assert_eq(writer.get_bytes_pending(), 0)
		assert_eq(writer.get_total_bytes(), 0)

func test_unsupported_variant_error_is_sticky() -> void:
	var writer = _variant_writer()
	writer.write_variant_untagged(StringName("name"))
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
	for bad in [-1, 16, 100]:
		var writer = _variant_writer()
		writer.write_variant_untagged(42, BinaryWriter.LENGTH_U64, bad)
		assert_error(writer, BinaryWriter.UNKNOWN_INT_FORMAT, "int format %d" % bad)
		assert_eq(writer.get_total_bytes(), 0)

func test_invalid_float_format_is_rejected() -> void:
	for bad in [-1, 8, 100]:
		var writer = _variant_writer()
		writer.write_variant_untagged(1.5, BinaryWriter.LENGTH_U64, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), bad)
		assert_error(writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT, "float format %d" % bad)
		assert_eq(writer.get_total_bytes(), 0)

func test_format_validation_precedes_payload_and_variant_checks() -> void:
	# length kind is validated before int and float formats
	var length_writer = _variant_writer()
	length_writer.write_variant_untagged(42, 99, 99, 99)
	assert_error(length_writer, BinaryWriter.UNKNOWN_LENGTH_KIND)
	assert_eq(length_writer.get_total_bytes(), 0)

	# int format is validated before float format
	var int_writer = _variant_writer()
	int_writer.write_variant_untagged(42, BinaryWriter.LENGTH_U64, 99, 99)
	assert_error(int_writer, BinaryWriter.UNKNOWN_INT_FORMAT)
	assert_eq(int_writer.get_total_bytes(), 0)

	# invalid formats win over an unsupported variant and write nothing
	var length_string_name = _variant_writer()
	length_string_name.write_variant_untagged(StringName("name"), 99)
	assert_error(length_string_name, BinaryWriter.UNKNOWN_LENGTH_KIND)
	assert_eq(length_string_name.get_total_bytes(), 0)

	var int_string_name = _variant_writer()
	int_string_name.write_variant_untagged(StringName("name"), BinaryWriter.LENGTH_U64, 99)
	assert_error(int_string_name, BinaryWriter.UNKNOWN_INT_FORMAT)
	assert_eq(int_string_name.get_total_bytes(), 0)

	var float_string_name = _variant_writer()
	float_string_name.write_variant_untagged(StringName("name"), BinaryWriter.LENGTH_U64, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), 99)
	assert_error(float_string_name, BinaryWriter.UNKNOWN_FLOAT_FORMAT)
	assert_eq(float_string_name.get_total_bytes(), 0)

	# valid formats reach the unsupported-variant check
	var unsupported_writer = _variant_writer()
	unsupported_writer.write_variant_untagged(StringName("name"))
	assert_error(unsupported_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(unsupported_writer.get_total_bytes(), 0)



# endianness
func test_big_endian_payloads() -> void:
	var writer = _variant_writer(128, BinaryWriter.BIG)
	writer.write_variant_untagged(0x01020304, BinaryWriter.LENGTH_U64, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT)
	writer.write_variant_untagged(1.5)
	writer.write_variant_untagged("ab", BinaryWriter.LENGTH_U16)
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
	writer.write_variant_untagged("ab", BinaryWriter.LENGTH_U8)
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
	writer.write_variant_untagged("x", BinaryWriter.LENGTH_U8)
	assert_eq(writer.get_bytes_written(), 10)
	writer.write_variant_untagged(null)
	assert_eq(writer.get_bytes_written(), 10)
	assert_eq(writer.get_total_bytes(), 10)
	writer.close()
	assert_eq(writer.get_sink().get_size(), 10)

func test_partial_argument_lists_keep_defaults() -> void:
	var expected := _untagged_bytes(42)

	var w2 = _variant_writer()
	w2.write_variant_untagged(42, BinaryWriter.LENGTH_U8)
	w2.close()
	assert_bytes_eq(w2.get_sink().get_data(), expected)

	var w3 = _variant_writer()
	w3.write_variant_untagged(42, BinaryWriter.LENGTH_U8)
	w3.close()
	assert_bytes_eq(w3.get_sink().get_data(), expected)

	var w4 = _variant_writer()
	w4.write_variant_untagged(42, BinaryWriter.LENGTH_U8, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE))
	w4.close()
	assert_bytes_eq(w4.get_sink().get_data(), expected)

func test_omitted_arguments_match_explicit_defaults() -> void:
	var values := [
		null, true, 42, 1.5, "hi", Vector2(1, 2), Vector2i(3, 4),
		[], [1, 2], [1, "a"], [[1, 2], [3]],
	]
	for value in values:
		assert_bytes_eq(
			_untagged_bytes(value),
			_untagged_bytes_custom(
				value, BinaryWriter.LENGTH_U64, false,
				(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT
			),
			"defaults for type id %d" % typeof(value)
		)



# sticky errors
func test_payload_error_is_sticky() -> void:
	var writer = _variant_writer()
	writer.write_variant_untagged(300, BinaryWriter.LENGTH_U64, (BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	assert_eq(writer.get_total_bytes(), 0)

	writer.write_variant_untagged(42)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8, "a valid write must not clear the error")
	assert_eq(writer.get_total_bytes(), 0)

	writer.write_variant_untagged(StringName("name"))
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8, "the first error is kept")
	assert_eq(writer.get_total_bytes(), 0)
