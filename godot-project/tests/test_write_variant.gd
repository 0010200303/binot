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
	writer.write_variant("ab", BinaryWriter.LENGTH_U16)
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
	writer.write_variant(value, BinaryWriter.LENGTH_U64, int_format_with_truncate(int_format, truncate), float_format)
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

func _variant_bytes_allow(
	value, length_kind: int, allow_homogeneous: bool, endian: int = 0
) -> PackedByteArray:
	var writer = _variant_writer(256, endian)
	writer.write_variant(value, length_kind, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT, allow_homogeneous)
	assert_no_error(writer)
	writer.close()
	return writer.get_sink().get_data()

func _untagged_bytes_allow(
	value, length_kind: int, allow_homogeneous: bool, endian: int = 0
) -> PackedByteArray:
	var writer = _variant_writer(256, endian)
	writer.write_variant_untagged(value, length_kind, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT, allow_homogeneous)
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
		BinaryWriter.LENGTH_U8:
			width = 1
		BinaryWriter.LENGTH_U16:
			width = 2
		BinaryWriter.LENGTH_U32:
			width = 4
		BinaryWriter.LENGTH_U64:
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
	expected.append_array(_packed_raw_bytes(value))
	return PackedByteArray(expected)

func _packed_string_bytes(
	values: PackedStringArray, length_kind: int, endian: int = 0
) -> PackedByteArray:
	var expected: Array = [0x22]
	expected.append_array(_count_prefix(values.size(), length_kind, endian))
	for text in values:
		var utf8 := text.to_utf8_buffer()
		expected.append_array(_count_prefix(utf8.size(), length_kind, endian))
		expected.append_array(utf8)
	return PackedByteArray(expected)

func _i64_be(value: int) -> Array:
	var bytes: Array = _i64(value)
	bytes.reverse()
	return bytes

func _deep_array(depth: int) -> Array:
	var value: Variant = 1
	for i in range(depth):
		value = [value]
	var result: Array = value
	return result

func _deep_expected(
	depth: int, length_kind: int, payload: Array,
	endian: int = 0, innermost_tag: int = 0x42
) -> Array:
	var bytes: Array = [0x1C]
	for level in range(depth - 1):
		bytes.append_array(_count_prefix(1, length_kind, endian))
		bytes.append_array([28 | ARRAY_HOMOGENEOUS_MASK])
	bytes.append_array(_count_prefix(1, length_kind, endian))
	bytes.append_array([innermost_tag])
	bytes.append_array(payload)
	return bytes

func _typed_array_cases() -> Array:
	var cases: Array = []
	var t_bool: Array[bool] = [true]
	cases.append([t_bool, true, 1])
	var t_int: Array[int] = [42]
	cases.append([t_int, 42, 2])
	var t_float: Array[float] = [1.5]
	cases.append([t_float, 1.5, 3])
	var t_string: Array[String] = ["hi"]
	cases.append([t_string, "hi", 4])
	var t_vector2: Array[Vector2] = [Vector2(1.5, -2.5)]
	cases.append([t_vector2, Vector2(1.5, -2.5), 5])
	var t_vector2i: Array[Vector2i] = [Vector2i(1, -2)]
	cases.append([t_vector2i, Vector2i(1, -2), 6])
	var t_rect2: Array[Rect2] = [Rect2(1.5, 2.5, 3.5, 4.5)]
	cases.append([t_rect2, Rect2(1.5, 2.5, 3.5, 4.5), 7])
	var t_rect2i: Array[Rect2i] = [Rect2i(1, -2, 3, -4)]
	cases.append([t_rect2i, Rect2i(1, -2, 3, -4), 8])
	var t_vector3: Array[Vector3] = [Vector3(1.5, -2.5, 3.5)]
	cases.append([t_vector3, Vector3(1.5, -2.5, 3.5), 9])
	var t_vector3i: Array[Vector3i] = [Vector3i(1, -2, 3)]
	cases.append([t_vector3i, Vector3i(1, -2, 3), 10])
	var t_transform2d: Array[Transform2D] = [
		Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5))
	]
	cases.append([
		t_transform2d,
		Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5)),
		11,
	])
	var t_vector4: Array[Vector4] = [Vector4(1.5, 2.5, 3.5, 4.5)]
	cases.append([t_vector4, Vector4(1.5, 2.5, 3.5, 4.5), 12])
	var t_vector4i: Array[Vector4i] = [Vector4i(1, -2, 3, -4)]
	cases.append([t_vector4i, Vector4i(1, -2, 3, -4), 13])
	var t_plane: Array[Plane] = [Plane(Vector3(1.5, 2.5, 3.5), 4.5)]
	cases.append([t_plane, Plane(Vector3(1.5, 2.5, 3.5), 4.5), 14])
	var t_quaternion: Array[Quaternion] = [Quaternion(1.5, 2.5, 3.5, 4.5)]
	cases.append([t_quaternion, Quaternion(1.5, 2.5, 3.5, 4.5), 15])
	var t_aabb: Array[AABB] = [
		AABB(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5))
	]
	cases.append([t_aabb, AABB(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5)), 16])
	var t_basis: Array[Basis] = [
		Basis(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5), Vector3(7.5, 8.5, 9.5))
	]
	cases.append([
		t_basis,
		Basis(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5), Vector3(7.5, 8.5, 9.5)),
		17,
	])
	var t_transform3d: Array[Transform3D] = [
		Transform3D(
			Basis(Vector3(2.0, 0.0, 0.0), Vector3(0.0, 3.0, 0.0), Vector3(0.0, 0.0, 4.0)),
			Vector3(10.0, 11.0, 12.0)
		)
	]
	cases.append([
		t_transform3d,
		Transform3D(
			Basis(Vector3(2.0, 0.0, 0.0), Vector3(0.0, 3.0, 0.0), Vector3(0.0, 0.0, 4.0)),
			Vector3(10.0, 11.0, 12.0)
		),
		18,
	])
	var t_projection: Array[Projection] = [
		Projection(
			Vector4(1.5, 2.5, 3.5, 4.5),
			Vector4(5.5, 6.5, 7.5, 8.5),
			Vector4(9.5, 10.5, 11.5, 12.5),
			Vector4(13.5, 14.5, 15.5, 16.5)
		)
	]
	cases.append([
		t_projection,
		Projection(
			Vector4(1.5, 2.5, 3.5, 4.5),
			Vector4(5.5, 6.5, 7.5, 8.5),
			Vector4(9.5, 10.5, 11.5, 12.5),
			Vector4(13.5, 14.5, 15.5, 16.5)
		),
		19,
	])
	var t_color: Array[Color] = [Color(0.25, 0.5, 0.75, 1.0)]
	cases.append([t_color, Color(0.25, 0.5, 0.75, 1.0), 20])
	var t_array: Array[Array] = [[1, 2]]
	cases.append([t_array, [1, 2], 28])
	var t_packed_byte: Array[PackedByteArray] = [PackedByteArray([1, 2])]
	cases.append([t_packed_byte, PackedByteArray([1, 2]), 29])
	var t_packed_int32: Array[PackedInt32Array] = [PackedInt32Array([1, -2])]
	cases.append([t_packed_int32, PackedInt32Array([1, -2]), 30])
	var t_packed_int64: Array[PackedInt64Array] = [PackedInt64Array([1, -2])]
	cases.append([t_packed_int64, PackedInt64Array([1, -2]), 31])
	var t_packed_float32: Array[PackedFloat32Array] = [PackedFloat32Array([1.5, -2.5])]
	cases.append([t_packed_float32, PackedFloat32Array([1.5, -2.5]), 32])
	var t_packed_float64: Array[PackedFloat64Array] = [PackedFloat64Array([1.5, -2.5])]
	cases.append([t_packed_float64, PackedFloat64Array([1.5, -2.5]), 33])
	var t_packed_string: Array[PackedStringArray] = [PackedStringArray(["a", "bc"])]
	cases.append([t_packed_string, PackedStringArray(["a", "bc"]), 34])
	var t_packed_vector2: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(1.5, 2.5)])
	]
	cases.append([t_packed_vector2, PackedVector2Array([Vector2(1.5, 2.5)]), 35])
	var t_packed_vector3: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(1.5, 2.5, 3.5)])
	]
	cases.append([t_packed_vector3, PackedVector3Array([Vector3(1.5, 2.5, 3.5)]), 36])
	var t_packed_color: Array[PackedColorArray] = [
		PackedColorArray([Color(0.25, 0.5, 0.75, 1.0)])
	]
	cases.append([t_packed_color, PackedColorArray([Color(0.25, 0.5, 0.75, 1.0)]), 37])
	var t_packed_vector4: Array[PackedVector4Array] = [
		PackedVector4Array([Vector4(1.5, 2.5, 3.5, 4.5)])
	]
	cases.append([
		t_packed_vector4, PackedVector4Array([Vector4(1.5, 2.5, 3.5, 4.5)]), 38
	])
	return cases

func _empty_typed_array_cases() -> Array:
	var cases: Array = []
	var e_bool: Array[bool] = []
	cases.append([e_bool, 1])
	var e_int: Array[int] = []
	cases.append([e_int, 2])
	var e_float: Array[float] = []
	cases.append([e_float, 3])
	var e_string: Array[String] = []
	cases.append([e_string, 4])
	var e_vector2: Array[Vector2] = []
	cases.append([e_vector2, 5])
	var e_vector2i: Array[Vector2i] = []
	cases.append([e_vector2i, 6])
	var e_rect2: Array[Rect2] = []
	cases.append([e_rect2, 7])
	var e_rect2i: Array[Rect2i] = []
	cases.append([e_rect2i, 8])
	var e_vector3: Array[Vector3] = []
	cases.append([e_vector3, 9])
	var e_vector3i: Array[Vector3i] = []
	cases.append([e_vector3i, 10])
	var e_transform2d: Array[Transform2D] = []
	cases.append([e_transform2d, 11])
	var e_vector4: Array[Vector4] = []
	cases.append([e_vector4, 12])
	var e_vector4i: Array[Vector4i] = []
	cases.append([e_vector4i, 13])
	var e_plane: Array[Plane] = []
	cases.append([e_plane, 14])
	var e_quaternion: Array[Quaternion] = []
	cases.append([e_quaternion, 15])
	var e_aabb: Array[AABB] = []
	cases.append([e_aabb, 16])
	var e_basis: Array[Basis] = []
	cases.append([e_basis, 17])
	var e_transform3d: Array[Transform3D] = []
	cases.append([e_transform3d, 18])
	var e_projection: Array[Projection] = []
	cases.append([e_projection, 19])
	var e_color: Array[Color] = []
	cases.append([e_color, 20])
	var e_array: Array[Array] = []
	cases.append([e_array, 28])
	var e_packed_byte: Array[PackedByteArray] = []
	cases.append([e_packed_byte, 29])
	var e_packed_int32: Array[PackedInt32Array] = []
	cases.append([e_packed_int32, 30])
	var e_packed_int64: Array[PackedInt64Array] = []
	cases.append([e_packed_int64, 31])
	var e_packed_float32: Array[PackedFloat32Array] = []
	cases.append([e_packed_float32, 32])
	var e_packed_float64: Array[PackedFloat64Array] = []
	cases.append([e_packed_float64, 33])
	var e_packed_string: Array[PackedStringArray] = []
	cases.append([e_packed_string, 34])
	var e_packed_vector2: Array[PackedVector2Array] = []
	cases.append([e_packed_vector2, 35])
	var e_packed_vector3: Array[PackedVector3Array] = []
	cases.append([e_packed_vector3, 36])
	var e_packed_color: Array[PackedColorArray] = []
	cases.append([e_packed_color, 37])
	var e_packed_vector4: Array[PackedVector4Array] = []
	cases.append([e_packed_vector4, 38])
	return cases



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
		[BinaryWriter.I8, 42, [0x2A]],
		[BinaryWriter.LENGTH_U8, 200, [0xC8]],
		[(BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), -300, [0xD4, 0xFE]],
		[BinaryWriter.LENGTH_U16, 60000, [0x60, 0xEA]],
		[(BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), -70000, [0x90, 0xEE, 0xFE, 0xFF]],
		[BinaryWriter.LENGTH_U32, 3000000000, [0x00, 0x5E, 0xD0, 0xB2]],
		[(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), -1, [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]],
		[BinaryWriter.LENGTH_U64, 1, [0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]],
	]
	for entry in cases:
		var writer = _variant_writer()
		writer.write_variant(entry[1], BinaryWriter.LENGTH_U64, entry[0])
		assert_no_error(writer)
		writer.close()
		var expected := [0x02]
		expected.append_array(entry[2])
		assert_bytes_eq(writer.get_sink().get_data(), expected, "int format %d" % entry[0])

func test_int_u64_reinterprets_negative_values() -> void:
	var writer = _variant_writer()
	writer.write_variant(-1, BinaryWriter.LENGTH_U64, BinaryWriter.LENGTH_U64)
	writer.write_variant(-2, BinaryWriter.LENGTH_U64, BinaryWriter.LENGTH_U64)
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
	writer.write_variant(300, BinaryWriter.LENGTH_U64, BinaryWriter.I8)
	assert_no_error(writer)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0x02, 0x2C])

	var unsigned_writer = _variant_writer()
	unsigned_writer.write_variant(-1, BinaryWriter.LENGTH_U64, BinaryWriter.U8)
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
	explicit.write_variant(1.5, BinaryWriter.LENGTH_U64, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT)
	omitted.close()
	explicit.close()
	assert_bytes_eq(omitted.get_sink().get_data(), explicit.get_sink().get_data())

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
		var writer = _variant_writer()
		writer.write_variant(entry[1], BinaryWriter.LENGTH_U64, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), entry[0])
		assert_no_error(writer)
		writer.close()
		var expected := [0x03]
		expected.append_array(entry[2])
		assert_bytes_eq(writer.get_sink().get_data(), expected, "float format %d" % entry[0])

func test_float_inf_nan_accepts_special_values() -> void:
	var cases := [
		[BinaryWriter.F64, NAN, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF8, 0x7F]],
		[BinaryWriter.F64, INF, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x7F]],
		[(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN), INF, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x7F]],
		[BinaryWriter.F32, NAN, [0x00, 0x00, 0xC0, 0x7F]],
		[BinaryWriter.F32, INF, [0x00, 0x00, 0x80, 0x7F]],
		[(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN), INF, [0x00, 0x00, 0x80, 0x7F]],
	]
	for entry in cases:
		var writer = _variant_writer()
		writer.write_variant(entry[1], BinaryWriter.LENGTH_U64, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), entry[0])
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
		[BinaryWriter.LENGTH_U8, [0x02]],
		[BinaryWriter.LENGTH_U16, [0x02, 0x00]],
		[BinaryWriter.LENGTH_U32, [0x02, 0x00, 0x00, 0x00]],
		[BinaryWriter.LENGTH_U64, [0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]],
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
	u8_writer.write_variant("", BinaryWriter.LENGTH_U8)
	u8_writer.close()
	assert_bytes_eq(u8_writer.get_sink().get_data(), [0x04, 0x00])

func test_string_unicode_uses_utf8_byte_length() -> void:
	assert_eq("é".length(), 1)
	assert_eq("é".to_utf8_buffer().size(), 2)

	var text := "é😀"
	var utf8 := text.to_utf8_buffer()
	assert_eq(utf8.size(), 6)
	var writer = _variant_writer()
	writer.write_variant(text, BinaryWriter.LENGTH_U8)
	assert_no_error(writer)
	writer.close()
	var expected := PackedByteArray([0x04, utf8.size()])
	expected.append_array(utf8)
	assert_bytes_eq(writer.get_sink().get_data(), expected)



# payload errors after the tag
func test_nan_default_reports_after_tag() -> void:
	var writer = _variant_writer()
	writer.write_variant(NAN, BinaryWriter.LENGTH_U64, BinaryWriter.DEFAULT_INT_FORMAT, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(writer, BinaryWriter.F32_NAN)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_total_bytes(), 1)
	writer.close()
	assert_eq(writer.get_bytes_written(), 1)
	assert_bytes_eq(writer.get_sink().get_data(), [0x03])

func test_inf_default_reports_after_tag() -> void:
	var writer = _variant_writer()
	writer.write_variant(INF, BinaryWriter.LENGTH_U64, BinaryWriter.DEFAULT_INT_FORMAT, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(writer, BinaryWriter.F32_INF)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0x03])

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
		writer.write_variant(entry[1], BinaryWriter.LENGTH_U64, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), entry[0])
		assert_error(writer, entry[2], "float format %d" % entry[0])
		assert_eq(writer.get_bytes_written(), 0)
		assert_eq(writer.get_bytes_pending(), 1)
		assert_eq(writer.get_total_bytes(), 1)
		writer.close()
		assert_bytes_eq(writer.get_sink().get_data(), [0x03])

func test_int_range_error_after_tag() -> void:
	var writer = _variant_writer()
	writer.write_variant(300, BinaryWriter.LENGTH_U64, (BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE))
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0x02])

	var unsigned_writer = _variant_writer()
	unsigned_writer.write_variant(-1, BinaryWriter.LENGTH_U64, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE))
	assert_error(unsigned_writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(unsigned_writer.get_total_bytes(), 1)

func test_string_prefix_overflow_after_tag() -> void:
	var writer = _variant_writer()
	writer.write_variant("a".repeat(256), BinaryWriter.LENGTH_U8)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0x04])

	var u16_writer = _variant_writer()
	u16_writer.write_variant("a".repeat(65536), BinaryWriter.LENGTH_U16)
	assert_error(u16_writer, BinaryWriter.OUT_OF_RANGE_U16)
	assert_eq(u16_writer.get_bytes_pending(), 1)
	u16_writer.close()
	assert_bytes_eq(u16_writer.get_sink().get_data(), [0x04])

func test_partial_tag_is_flushed_on_close() -> void:
	var writer = _variant_writer()
	writer.write_variant(NAN, BinaryWriter.LENGTH_U64, BinaryWriter.DEFAULT_INT_FORMAT, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(writer, BinaryWriter.F32_NAN)
	assert_eq(writer.get_bytes_pending(), 1)
	# a later valid variant must not be written and must not clear the error
	writer.write_variant(42)
	assert_error(writer, BinaryWriter.F32_NAN)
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
			Vector2(1.5, -2.5), false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)
		),
		expected
	)

	var matrix_expected: Array = [0x0B]
	for value in [1.5, 2.5, 3.5, 4.5, 5.5, 6.5]:
		matrix_expected.append_array(_f64(value))
	assert_bytes_eq(
		_variant_bytes_custom(
			Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5)),
			false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)
		),
		matrix_expected
	)

func test_geometry_int_vector_explicit_int_format() -> void:
	assert_bytes_eq(
		_variant_bytes_custom(
			Vector2i(1, 2), false, BinaryWriter.LENGTH_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		[0x06, 0x01, 0x02]
	)
	# truncate casts oversized components instead of failing
	assert_bytes_eq(
		_variant_bytes_custom(
			Vector2i(300, -1), true, BinaryWriter.LENGTH_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		[0x06, 0x2C, 0xFF]
	)
	# without truncate the first out-of-range component fails after the tag
	var writer = _variant_writer()
	writer.write_variant(Vector2i(300, 2), BinaryWriter.LENGTH_U64, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT)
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
			BinaryWriter.LENGTH_U16, BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.BIG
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
		color, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)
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
		_packed_variant_bytes(value, 0x1D, 0x28, BinaryWriter.LENGTH_U64)
	)
	assert_eq(_variant_bytes(value).size(), 1 + 8 + 4)

func test_packed_int32_array_variant_bytes() -> void:
	var value := PackedInt32Array([1, -2, 2147483647, -2147483648])
	assert_bytes_eq(
		_variant_bytes(value),
		_packed_variant_bytes(value, 0x1E, 0x29, BinaryWriter.LENGTH_U64)
	)

func test_packed_int64_array_variant_bytes() -> void:
	# int64 packed arrays used to miss their dispatch branch
	var value := PackedInt64Array([1, -2, I64_MIN, I64_MAX])
	var expected := _packed_variant_bytes(value, 0x1F, 0x2A, BinaryWriter.LENGTH_U64)
	assert_bytes_eq(_variant_bytes(value), expected)
	assert_eq(expected.size(), 1 + 8 + 4 * 8)

func test_packed_float32_array_variant_bytes() -> void:
	var value := PackedFloat32Array([1.5, -2.5, 0.0, 1e30])
	assert_bytes_eq(
		_variant_bytes(value),
		_packed_variant_bytes(value, 0x20, 0x2B, BinaryWriter.LENGTH_U64)
	)

func test_packed_float64_array_variant_bytes() -> void:
	var value := PackedFloat64Array([1.5, -2.5, INF])
	assert_bytes_eq(
		_variant_bytes(value),
		_packed_variant_bytes(value, 0x21, 0x2C, BinaryWriter.LENGTH_U64)
	)

func test_packed_string_array_variant_bytes() -> void:
	var value := PackedStringArray(["a", "bc", ""])
	assert_bytes_eq(
		_variant_bytes(value),
		_packed_string_bytes(value, BinaryWriter.LENGTH_U64)
	)

func test_packed_vector2_array_variant_bytes() -> void:
	var value := PackedVector2Array([Vector2(1.5, -2.5), Vector2(0.0, 1.0)])
	var expected := _packed_variant_bytes(value, 0x23, 0x2E, BinaryWriter.LENGTH_U64)
	assert_bytes_eq(_variant_bytes(value), expected)
	assert_eq(expected.size(), 1 + 8 + 2 * 2 * default_float_width())
	# float_format is validated but does not convert the raw payload
	assert_bytes_eq(
		_variant_bytes_custom(value, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)),
		_variant_bytes(value),
		"packed vector payload stays raw"
	)

func test_packed_vector3_array_variant_bytes() -> void:
	var value := PackedVector3Array([Vector3(1.5, -2.5, 3.5)])
	var expected := _packed_variant_bytes(value, 0x24, 0x2F, BinaryWriter.LENGTH_U64)
	assert_bytes_eq(_variant_bytes(value), expected)
	assert_eq(expected.size(), 1 + 8 + 3 * default_float_width())

func test_packed_vector4_array_variant_bytes() -> void:
	var value := PackedVector4Array([Vector4(1.5, 2.5, 3.5, -4.5)])
	var expected := _packed_variant_bytes(value, 0x26, 0x31, BinaryWriter.LENGTH_U64)
	assert_bytes_eq(_variant_bytes(value), expected)
	assert_eq(expected.size(), 1 + 8 + 4 * default_float_width())

func test_packed_color_array_variant_bytes() -> void:
	var value := PackedColorArray([
		Color(0.25, 0.5, 0.75, 1.0),
		Color(-0.5, 1.75, 0.0, 0.5),
	])
	var expected := _packed_variant_bytes(value, 0x25, 0x30, BinaryWriter.LENGTH_U64)
	assert_bytes_eq(_variant_bytes(value), expected)
	assert_eq(expected.size(), 1 + 8 + 2 * 4 * 4)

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
			entry[0], entry[1], entry[2], BinaryWriter.LENGTH_U64
		)
		assert_eq(expected.size(), 1 + 8)
		assert_bytes_eq(_variant_bytes(entry[0]), expected, "type id %d" % entry[1])
	assert_bytes_eq(
		_variant_bytes(PackedStringArray()),
		_packed_string_bytes(PackedStringArray(), BinaryWriter.LENGTH_U64)
	)

func test_packed_array_length_kinds() -> void:
	var value := PackedInt32Array([1, -2])
	for length_kind in [
		BinaryWriter.LENGTH_U8, BinaryWriter.LENGTH_U16, BinaryWriter.LENGTH_U32, BinaryWriter.LENGTH_U64
	]:
		assert_bytes_eq(
			_variant_bytes_len(value, length_kind),
			_packed_variant_bytes(value, 0x1E, 0x29, length_kind),
			"length kind %d" % length_kind
		)
	var u8_bytes := _variant_bytes_len(value, BinaryWriter.LENGTH_U8)
	var u64_bytes := _variant_bytes_len(value, BinaryWriter.LENGTH_U64)
	assert_eq(u8_bytes.size() + 7, u64_bytes.size())

	# packed string inner prefixes honour length_kind too
	var strings := PackedStringArray(["a", "bc"])
	assert_bytes_eq(
		_variant_bytes_len(strings, BinaryWriter.LENGTH_U8),
		_packed_string_bytes(strings, BinaryWriter.LENGTH_U8)
	)
	assert_bytes_eq(
		_variant_bytes_len(strings, BinaryWriter.LENGTH_U32),
		_packed_string_bytes(strings, BinaryWriter.LENGTH_U32)
	)

func test_packed_array_big_endian_prefixes() -> void:
	var value := PackedInt32Array([1, 2])
	var expected: Array = [0x1E]
	expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64, BinaryWriter.BIG))
	expected.append_array(value.to_byte_array())
	assert_bytes_eq(_variant_bytes(value, BinaryWriter.BIG), expected)

	var expected_u16: Array = [0x1E]
	expected_u16.append_array(_count_prefix(2, BinaryWriter.LENGTH_U16, BinaryWriter.BIG))
	expected_u16.append_array(value.to_byte_array())
	assert_bytes_eq(
		_variant_bytes_len(value, BinaryWriter.LENGTH_U16, BinaryWriter.BIG), expected_u16
	)

	# packed string length prefixes are swapped, string bytes stay raw
	var strings := PackedStringArray(["ab"])
	var string_expected: Array = [0x22]
	string_expected.append_array(_count_prefix(1, BinaryWriter.LENGTH_U16, BinaryWriter.BIG))
	string_expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U16, BinaryWriter.BIG))
	string_expected.append_array([0x61, 0x62])
	assert_bytes_eq(
		_variant_bytes_len(strings, BinaryWriter.LENGTH_U16, BinaryWriter.BIG),
	string_expected
	)

	# packed payloads stay host order even for a big-endian writer
	var colors := PackedColorArray([Color(0.25, 0.5, 0.75, 1.0)])
	var color_expected: Array = [0x25]
	color_expected.append_array(_count_prefix(1, BinaryWriter.LENGTH_U64, BinaryWriter.BIG))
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
		var tagged := _variant_bytes_len(value, BinaryWriter.LENGTH_U64)
		var untagged := _untagged_bytes_len(value, BinaryWriter.LENGTH_U64)
		assert_eq(tagged.size(), untagged.size() + 1)
		assert_eq(tagged[0], typeof(value))
		assert_bytes_eq(tagged.slice(1), untagged, "type id %d" % typeof(value))

	# same check with a short prefix and big endian
	for value in values:
		var tagged := _variant_bytes_len(value, BinaryWriter.LENGTH_U16, BinaryWriter.BIG)
		var untagged := _untagged_bytes_len(value, BinaryWriter.LENGTH_U16, BinaryWriter.BIG)
		assert_eq(tagged[0], typeof(value))
		assert_bytes_eq(tagged.slice(1), untagged, "type id %d" % typeof(value))



# array variants
func test_empty_typed_unsupported_array_variant_bytes() -> void:
	# the count == 0 early return skips builtin validation, so the variant still
	# writes the masked typed tag for an unsupported element type
	var nodes: Array[NodePath] = []
	assert_true(nodes.is_typed())
	var writer = _variant_writer()
	writer.write_variant(nodes)
	assert_no_error(writer)
	var expected: Array = [0x1C]
	expected.append_array(_count_prefix(0, BinaryWriter.LENGTH_U64))
	expected.append_array([22 | 0x80])
	assert_bytes_eq(finalize(writer), expected)

func test_variant_array_default_prefix_nuance() -> void:
	# variant writers default to a u64 length prefix while write_array defaults to u32
	var value := [1, 2]
	var tagged = _variant_writer()
	tagged.write_variant(value)
	assert_no_error(tagged)
	var direct = _variant_writer()
	direct.write_array(value)
	assert_no_error(direct)
	var tagged_bytes := finalize(tagged)
	var direct_bytes := finalize(direct)
	assert_eq(tagged_bytes[4], 0, "variant array count is u64 by default")
	assert_eq(tagged_bytes.size(), direct_bytes.size() + 4 + 1, "u64 vs u32 prefix")

	var matched = _variant_writer()
	matched.write_variant(value, BinaryWriter.LENGTH_U32)
	assert_no_error(matched)
	var matched_expected: Array = [0x1C]
	matched_expected.append_array(Array(direct_bytes))
	assert_bytes_eq(finalize(matched), matched_expected)

func test_array_empty_variant_bytes() -> void:
	var value: Array = []
	assert_eq(typeof(value), 28)
	var expected: Array = [0x1C]
	expected.append_array(_count_prefix(0, BinaryWriter.LENGTH_U64))
	expected.append_array([0x27])
	assert_bytes_eq(_variant_bytes(value), expected)
	assert_eq(expected.size(), 10)

	var typed: Array[int] = []
	var typed_expected: Array = [0x1C]
	typed_expected.append_array(_count_prefix(0, BinaryWriter.LENGTH_U64))
	typed_expected.append_array([0x82])
	assert_bytes_eq(_variant_bytes(typed), typed_expected)

func test_array_homogeneous_variant_bytes() -> void:
	var value := [1, 2]
	var expected: Array = [0x1C]
	expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	expected.append_array([0x42])
	expected.append_array(_i64(1))
	expected.append_array(_i64(2))
	assert_bytes_eq(_variant_bytes(value), expected)

	# an array of arrays is homogeneous too
	var nested := [[1], [2, 3]]
	var nested_expected: Array = [0x1C]
	nested_expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	nested_expected.append_array([0x5C])
	nested_expected.append_array(_count_prefix(1, BinaryWriter.LENGTH_U64))
	nested_expected.append_array([0x42])
	nested_expected.append_array(_i64(1))
	nested_expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	nested_expected.append_array([0x42])
	nested_expected.append_array(_i64(2))
	nested_expected.append_array(_i64(3))
	assert_bytes_eq(_variant_bytes(nested), nested_expected)

func test_array_mixed_variant_bytes() -> void:
	var value := [1, "a"]
	var expected: Array = [0x1C]
	expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	expected.append_array([0x27])
	expected.append_array([0x02])
	expected.append_array(_i64(1))
	expected.append_array([0x04])
	expected.append_array(_count_prefix(1, BinaryWriter.LENGTH_U64))
	expected.append_array([0x61])
	assert_bytes_eq(_variant_bytes(value), expected)

func test_typed_arrays_variant_bytes() -> void:
	var ints: Array[int] = [1, 2]
	var int_expected: Array = [0x1C]
	int_expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	int_expected.append_array([0x82])
	int_expected.append_array(_i64(1))
	int_expected.append_array(_i64(2))
	assert_bytes_eq(_variant_bytes(ints), int_expected)

	var strings: Array[String] = ["a", "bc"]
	var string_expected: Array = [0x1C]
	string_expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	string_expected.append_array([0x84])
	string_expected.append_array(_count_prefix(1, BinaryWriter.LENGTH_U64))
	string_expected.append_array([0x61])
	string_expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	string_expected.append_array([0x62, 0x63])
	assert_bytes_eq(_variant_bytes(strings), string_expected)

	var floats: Array[float] = [1.5]
	var float_expected: Array = [0x1C]
	float_expected.append_array(_count_prefix(1, BinaryWriter.LENGTH_U64))
	float_expected.append_array([0x83])
	float_expected.append_array(_default_float(1.5))
	assert_bytes_eq(_variant_bytes(floats), float_expected)

func test_array_allow_homogeneous_flag() -> void:
	var value := [1, 2]
	var default_bytes := _variant_bytes(value)
	assert_bytes_eq(_variant_bytes_allow(value, BinaryWriter.LENGTH_U64, true), default_bytes)

	var disabled: Array = [0x1C]
	disabled.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	disabled.append_array([0x27])
	disabled.append_array([0x02])
	disabled.append_array(_i64(1))
	disabled.append_array([0x02])
	disabled.append_array(_i64(2))
	var disabled_bytes := _variant_bytes_allow(value, BinaryWriter.LENGTH_U64, false)
	assert_bytes_eq(disabled_bytes, disabled)
	assert_true(disabled_bytes.size() > default_bytes.size())

	# the flag only affects the top-level array, nested arrays keep homogeneous tags
	var nested := [[1], [2]]
	var nested_expected: Array = [0x1C]
	nested_expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	nested_expected.append_array([0x27])
	for number in [1, 2]:
		nested_expected.append_array([0x1C])
		nested_expected.append_array(_count_prefix(1, BinaryWriter.LENGTH_U64))
		nested_expected.append_array([0x42])
		nested_expected.append_array(_i64(number))
	assert_bytes_eq(
		_variant_bytes_allow(nested, BinaryWriter.LENGTH_U64, false), nested_expected
	)

func test_array_length_kind_propagation() -> void:
	var value := [1, 2]
	for length_kind in [
		BinaryWriter.LENGTH_U8, BinaryWriter.LENGTH_U16, BinaryWriter.LENGTH_U32, BinaryWriter.LENGTH_U64
	]:
		var expected: Array = [0x1C]
		expected.append_array(_count_prefix(2, length_kind))
		expected.append_array([0x42])
		expected.append_array(_i64(1))
		expected.append_array(_i64(2))
		assert_bytes_eq(
			_variant_bytes_len(value, length_kind), expected,
			"length kind %d" % length_kind
		)

	# string elements use the propagated length kind for their prefixes too
	var mixed := [1, "ab"]
	var mixed_expected: Array = [0x1C]
	mixed_expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U8))
	mixed_expected.append_array([0x27])
	mixed_expected.append_array([0x02])
	mixed_expected.append_array(_i64(1))
	mixed_expected.append_array([0x04])
	mixed_expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U8))
	mixed_expected.append_array([0x61, 0x62])
	assert_bytes_eq(_variant_bytes_len(mixed, BinaryWriter.LENGTH_U8), mixed_expected)

func test_array_mixed_nested_variant_bytes() -> void:
	var value := [1, [2, 3]]
	var expected: Array = [0x1C]
	expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	expected.append_array([0x27])
	expected.append_array([0x02])
	expected.append_array(_i64(1))
	expected.append_array([0x1C])
	expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	expected.append_array([0x42])
	expected.append_array(_i64(2))
	expected.append_array(_i64(3))
	assert_bytes_eq(_variant_bytes(value), expected)

func test_array_three_nesting_levels() -> void:
	var value := [[[1]]]
	var expected: Array = [0x1C]
	expected.append_array(_count_prefix(1, BinaryWriter.LENGTH_U64))
	expected.append_array([0x5C])
	expected.append_array(_count_prefix(1, BinaryWriter.LENGTH_U64))
	expected.append_array([0x5C])
	expected.append_array(_count_prefix(1, BinaryWriter.LENGTH_U64))
	expected.append_array([0x42])
	expected.append_array(_i64(1))
	assert_bytes_eq(_variant_bytes(value), expected)

func test_array_with_packed_and_color_elements() -> void:
	# homogeneous packed byte arrays share one type tag and untagged payloads
	var packed := [PackedByteArray([1, 2]), PackedByteArray([3])]
	var packed_expected: Array = [0x1C]
	packed_expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	packed_expected.append_array([0x5D])
	packed_expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	packed_expected.append_array([0x01, 0x02])
	packed_expected.append_array(_count_prefix(1, BinaryWriter.LENGTH_U64))
	packed_expected.append_array([0x03])
	assert_bytes_eq(_variant_bytes(packed), packed_expected)

	# mixed packed and color elements use per-element variant tags
	var color := Color(0.25, 0.5, 0.75, 1.0)
	var ints := PackedInt32Array([1, -2])
	var mixed := [ints, color]
	var mixed_expected: Array = [0x1C]
	mixed_expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	mixed_expected.append_array([0x27])
	mixed_expected.append_array(_packed_variant_bytes(ints, 0x1E, 0x29, BinaryWriter.LENGTH_U64))
	mixed_expected.append_array([0x14])
	mixed_expected.append_array(_f32(0.25))
	mixed_expected.append_array(_f32(0.5))
	mixed_expected.append_array(_f32(0.75))
	mixed_expected.append_array(_f32(1.0))
	assert_bytes_eq(_variant_bytes(mixed), mixed_expected)

func test_array_tagged_matches_untagged() -> void:
	var arrays := [
		[],
		[1, 2],
		[1, "a"],
		[[1, 2], [3]],
		[1, [2, 3]],
		[PackedByteArray([1]), PackedByteArray([2])],
		[PackedByteArray([1, 2]), Color(0.25, 0.5, 0.75, 1.0)],
	]
	assert_eq(arrays.size(), 7)
	for value in arrays:
		var tagged := _variant_bytes_len(value, BinaryWriter.LENGTH_U64)
		var untagged := _untagged_bytes_len(value, BinaryWriter.LENGTH_U64)
		assert_eq(tagged.size(), untagged.size() + 1)
		assert_eq(tagged[0], 28)
		assert_bytes_eq(tagged.slice(1), untagged)

		var tagged_disabled := _variant_bytes_allow(value, BinaryWriter.LENGTH_U64, false)
		var untagged_disabled := _untagged_bytes_allow(value, BinaryWriter.LENGTH_U64, false)
		assert_eq(tagged_disabled.size(), untagged_disabled.size() + 1)
		assert_bytes_eq(tagged_disabled.slice(1), untagged_disabled)

	var typed: Array[int] = [1, 2]
	var typed_tagged := _variant_bytes(typed)
	assert_eq(typed_tagged[0], 28)
	assert_bytes_eq(typed_tagged.slice(1), _untagged_bytes_len(typed, BinaryWriter.LENGTH_U64))

func test_array_unsupported_element_error() -> void:
	var value := [1, StringName("name")]
	var writer = _variant_writer()
	writer.write_variant(value)
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 1, "only the variant tag is written")
	assert_eq(writer.get_total_bytes(), 1)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0x1C])

	# untagged arrays are prescanned before the count prefix, so nothing is written
	var untagged_writer = _variant_writer()
	untagged_writer.write_variant_untagged(value)
	assert_error(untagged_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(untagged_writer.get_bytes_written(), 0)
	assert_eq(untagged_writer.get_bytes_pending(), 0)
	assert_eq(untagged_writer.get_total_bytes(), 0)

func test_array_deep_error_partial_bytes() -> void:
	var value := [[1], [StringName("name")]]
	var writer = _variant_writer()
	writer.write_variant(value)
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	# variant tag + outer prefix + homogeneous array tag + first inner array
	assert_eq(writer.get_bytes_pending(), 27)
	writer.close()
	var expected: Array = [0x1C]
	expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	expected.append_array([0x5C])
	expected.append_array(_count_prefix(1, BinaryWriter.LENGTH_U64))
	expected.append_array([0x42])
	expected.append_array(_i64(1))
	assert_bytes_eq(writer.get_sink().get_data(), expected)

	var untagged_writer = _variant_writer()
	untagged_writer.write_variant_untagged(value)
	assert_error(untagged_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(untagged_writer.get_bytes_pending(), 26)
	assert_eq(untagged_writer.get_total_bytes(), 26)

func test_array_error_is_sticky() -> void:
	var writer = _variant_writer()
	writer.write_variant([1, StringName("name")])
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(writer.get_total_bytes(), 1)

	writer.write_variant(42)
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE, "a valid write must not clear the error")
	assert_eq(writer.get_total_bytes(), 1)

	writer.write_variant([])
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(writer.get_total_bytes(), 1)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0x1C])



# deep and typed array variants
func test_typed_array_every_supported_builtin() -> void:
	var cases := _typed_array_cases()
	assert_eq(cases.size(), 31)
	for entry in cases:
		var typed = entry[0]
		assert_eq(typeof(typed), 28)
		assert_true(typed.is_typed())
		assert_eq(typed.size(), 1)
		var expected: Array = [0x1C]
		expected.append_array(_count_prefix(1, BinaryWriter.LENGTH_U64))
		expected.append_array([entry[2] | ARRAY_TYPED_MASK])
		expected.append_array(_untagged_bytes_len(entry[1], BinaryWriter.LENGTH_U64))
		assert_bytes_eq(_variant_bytes(typed), expected, "typed builtin %d" % entry[2])
		assert_bytes_eq(
			_untagged_bytes_len(typed, BinaryWriter.LENGTH_U64),
			PackedByteArray(expected.slice(1)),
			"untagged typed builtin %d" % entry[2]
		)

func test_all_types_mixed_array_variant_bytes() -> void:
	var elements: Array = [
		null, true, 42, 1.5, "hi",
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
		Transform3D(
			Basis(Vector3(2.0, 0.0, 0.0), Vector3(0.0, 3.0, 0.0), Vector3(0.0, 0.0, 4.0)),
			Vector3(10.0, 11.0, 12.0)
		),
		Projection(
			Vector4(1.5, 2.5, 3.5, 4.5),
			Vector4(5.5, 6.5, 7.5, 8.5),
			Vector4(9.5, 10.5, 11.5, 12.5),
			Vector4(13.5, 14.5, 15.5, 16.5)
		),
		Color(0.25, 0.5, 0.75, 1.0),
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
		[1, [2, 3]],
	]
	assert_eq(elements.size(), 32)
	var ids := {}
	for element in elements:
		ids[typeof(element)] = true
	assert_eq(ids.size(), 32)

	var payload: Array = []
	for element in elements:
		payload.append_array(_variant_bytes(element))
	var expected: Array = [0x1C]
	expected.append_array(_count_prefix(elements.size(), BinaryWriter.LENGTH_U64))
	expected.append_array([0x27])
	expected.append_array(payload)
	assert_bytes_eq(_variant_bytes(elements), expected)
	assert_bytes_eq(
		_untagged_bytes_len(elements, BinaryWriter.LENGTH_U64),
		PackedByteArray(expected.slice(1))
	)

func test_deep_array_nesting_5_10_20_levels() -> void:
	for depth in [5, 10, 20]:
		var value := _deep_array(depth)
		var expected := _deep_expected(depth, BinaryWriter.LENGTH_U64, _i64(1))
		var tagged := _variant_bytes(value)
		assert_bytes_eq(tagged, expected, "depth %d" % depth)
		assert_eq(tagged.size(), 9 * depth + 9, "depth %d size" % depth)
		assert_bytes_eq(
			_untagged_bytes_len(value, BinaryWriter.LENGTH_U64),
			PackedByteArray(expected.slice(1)),
			"depth %d untagged" % depth
		)

func test_typed_array_of_arrays_variant_bytes() -> void:
	var mixed := [1, "a"]
	var typed_ints: Array[int] = [1, 2]
	var nested := [[3]]
	var value: Array[Array] = []
	value.append(mixed)
	value.append(typed_ints)
	value.append(nested)
	assert_eq(value.size(), 3)

	var expected: Array = [0x1C]
	expected.append_array(_count_prefix(3, BinaryWriter.LENGTH_U64))
	expected.append_array([28 | ARRAY_TYPED_MASK])
	expected.append_array(_untagged_bytes_len(mixed, BinaryWriter.LENGTH_U64))
	expected.append_array(_untagged_bytes_len(typed_ints, BinaryWriter.LENGTH_U64))
	expected.append_array(_untagged_bytes_len(nested, BinaryWriter.LENGTH_U64))
	assert_bytes_eq(_variant_bytes(value), expected)
	assert_bytes_eq(
		_untagged_bytes_len(value, BinaryWriter.LENGTH_U64),
		PackedByteArray(expected.slice(1))
	)

func test_array_of_empty_typed_arrays_all_builtins() -> void:
	var cases := _empty_typed_array_cases()
	assert_eq(cases.size(), 31)
	var outer: Array = []
	for entry in cases:
		outer.append(entry[0])
	assert_eq(outer.size(), 31)

	var expected: Array = [0x1C]
	expected.append_array(_count_prefix(31, BinaryWriter.LENGTH_U64))
	expected.append_array([28 | ARRAY_HOMOGENEOUS_MASK])
	for entry in cases:
		expected.append_array(_count_prefix(0, BinaryWriter.LENGTH_U64))
		expected.append_array([entry[1] | ARRAY_TYPED_MASK])
	assert_bytes_eq(_variant_bytes(outer), expected)
	assert_bytes_eq(
		_untagged_bytes_len(outer, BinaryWriter.LENGTH_U64),
		PackedByteArray(expected.slice(1))
	)

func test_nested_length_kind_and_endian_propagation() -> void:
	var two_levels := [[1]]
	assert_bytes_eq(
		_variant_bytes_len(two_levels, BinaryWriter.LENGTH_U8),
		_deep_expected(2, BinaryWriter.LENGTH_U8, _i64(1))
	)
	assert_bytes_eq(
		_variant_bytes_len(two_levels, BinaryWriter.LENGTH_U16),
		_deep_expected(2, BinaryWriter.LENGTH_U16, _i64(1))
	)
	assert_bytes_eq(
		_variant_bytes_len(two_levels, BinaryWriter.LENGTH_U16, BinaryWriter.BIG),
		_deep_expected(2, BinaryWriter.LENGTH_U16, _i64_be(1), BinaryWriter.BIG)
	)
	var three_levels := [[[1]]]
	assert_bytes_eq(
		_variant_bytes_len(three_levels, BinaryWriter.LENGTH_U8),
		_deep_expected(3, BinaryWriter.LENGTH_U8, _i64(1))
	)
	var u64_bytes := _variant_bytes_len(three_levels, BinaryWriter.LENGTH_U64)
	var u32_bytes := _variant_bytes_len(three_levels, BinaryWriter.LENGTH_U32)
	assert_eq(u64_bytes.size() - u32_bytes.size(), 3 * 4, "all three prefixes are u64")

func test_nested_int_format_propagation() -> void:
	var value := [[1]]
	assert_bytes_eq(
		_variant_bytes_custom(
			value, false, BinaryWriter.LENGTH_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		_deep_expected(2, BinaryWriter.LENGTH_U64, [0x01])
	)
	var truncated := [[300]]
	assert_bytes_eq(
		_variant_bytes_custom(
			truncated, true, BinaryWriter.LENGTH_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		_deep_expected(2, BinaryWriter.LENGTH_U64, [0x2C])
	)

	# an out-of-range nested element fails after the heads and leaves no payload
	var writer = _variant_writer()
	writer.write_variant(truncated, BinaryWriter.LENGTH_U64, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_bytes_pending(), 1 + 8 + 1 + 8 + 1)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), _deep_expected(2, BinaryWriter.LENGTH_U64, []))

func test_nested_float_format_propagation() -> void:
	var value := [[1.5]]
	assert_bytes_eq(
		_variant_bytes_custom(
			value, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)
		),
		_deep_expected(2, BinaryWriter.LENGTH_U64, _f64(1.5), 0, 0x43)
	)

func test_nested_error_partial_bytes_depth_three() -> void:
	var value := [[[1], [StringName("name")]]]
	var writer = _variant_writer()
	writer.write_variant(value)
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(writer.get_bytes_pending(), 36)
	writer.close()
	var expected: Array = [0x1C]
	expected.append_array(_count_prefix(1, BinaryWriter.LENGTH_U64))
	expected.append_array([28 | ARRAY_HOMOGENEOUS_MASK])
	expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	expected.append_array([28 | ARRAY_HOMOGENEOUS_MASK])
	expected.append_array(_count_prefix(1, BinaryWriter.LENGTH_U64))
	expected.append_array([2 | ARRAY_HOMOGENEOUS_MASK])
	expected.append_array(_i64(1))
	assert_bytes_eq(writer.get_sink().get_data(), expected)

	var untagged_writer = _variant_writer()
	untagged_writer.write_variant_untagged(value)
	assert_error(untagged_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(untagged_writer.get_bytes_pending(), 35)

func test_nested_empty_unsupported_typed_arrays() -> void:
	var nodes: Array[NodePath] = []
	var names: Array[StringName] = []
	var value := [nodes, names]
	var expected: Array = [0x1C]
	expected.append_array(_count_prefix(2, BinaryWriter.LENGTH_U64))
	expected.append_array([28 | ARRAY_HOMOGENEOUS_MASK])
	expected.append_array(_count_prefix(0, BinaryWriter.LENGTH_U64))
	expected.append_array([22 | ARRAY_TYPED_MASK])
	expected.append_array(_count_prefix(0, BinaryWriter.LENGTH_U64))
	expected.append_array([21 | ARRAY_TYPED_MASK])
	assert_bytes_eq(_variant_bytes(value), expected)
	assert_bytes_eq(
		_untagged_bytes_len(value, BinaryWriter.LENGTH_U64),
		PackedByteArray(expected.slice(1))
	)

func test_untagged_array_equals_write_array() -> void:
	var value := [1, [2, 3]]
	for length_kind in [
		BinaryWriter.LENGTH_U8, BinaryWriter.LENGTH_U16, BinaryWriter.LENGTH_U32, BinaryWriter.LENGTH_U64
	]:
		var writer = _variant_writer()
		writer.write_array(value, length_kind)
		assert_no_error(writer)
		var direct: PackedByteArray = finalize(writer)
		assert_bytes_eq(
			_untagged_bytes_len(value, length_kind), direct,
			"length kind %d" % length_kind
		)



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
	]
	assert_eq(unsupported.size(), 7)
	for value in unsupported:
		assert_true(
			typeof(value) >= 21 and typeof(value) <= 27,
			"type id %d must be unsupported" % typeof(value)
		)
		var writer = _variant_writer()
		writer.write_variant(value)
		assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE, "type id %d" % typeof(value))
		assert_eq(writer.get_bytes_written(), 0)
		assert_eq(writer.get_bytes_pending(), 0)
		assert_eq(writer.get_total_bytes(), 0)

func test_supported_scalar_variant_types() -> void:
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
	for bad in [-1, 16, 100]:
		var writer = _variant_writer()
		writer.write_variant(42, BinaryWriter.LENGTH_U64, bad)
		assert_error(writer, BinaryWriter.UNKNOWN_INT_FORMAT, "int format %d" % bad)
		assert_eq(writer.get_total_bytes(), 0)

func test_invalid_float_format_is_rejected() -> void:
	for bad in [-1, 8, 100]:
		var writer = _variant_writer()
		writer.write_variant(1.5, BinaryWriter.LENGTH_U64, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), bad)
		assert_error(writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT, "float format %d" % bad)
		assert_eq(writer.get_total_bytes(), 0)

func test_format_validation_precedes_variant_checks() -> void:
	var length_writer = _variant_writer()
	length_writer.write_variant(StringName("name"), 99)
	assert_error(length_writer, BinaryWriter.UNKNOWN_LENGTH_KIND)
	assert_eq(length_writer.get_total_bytes(), 0)

	var int_writer = _variant_writer()
	int_writer.write_variant(StringName("name"), BinaryWriter.LENGTH_U64, 99)
	assert_error(int_writer, BinaryWriter.UNKNOWN_INT_FORMAT)
	assert_eq(int_writer.get_total_bytes(), 0)

	var float_writer = _variant_writer()
	float_writer.write_variant(StringName("name"), BinaryWriter.LENGTH_U64, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), 99)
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
		explicit_writer.write_variant(value, BinaryWriter.LENGTH_U64, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT)
		explicit_writer.close()
		assert_bytes_eq(
			implicit_writer.get_sink().get_data(),
			explicit_writer.get_sink().get_data(),
			"defaults for type id %d" % typeof(value)
		)

func test_partial_argument_lists_keep_defaults() -> void:
	var expected := [0x02, 0x2A, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]

	var w2 = _variant_writer()
	w2.write_variant(42, BinaryWriter.LENGTH_U8)
	w2.close()
	assert_bytes_eq(w2.get_sink().get_data(), expected)

	var w3 = _variant_writer()
	w3.write_variant(42, BinaryWriter.LENGTH_U8)
	w3.close()
	assert_bytes_eq(w3.get_sink().get_data(), expected)

	var w4 = _variant_writer()
	w4.write_variant(42, BinaryWriter.LENGTH_U8, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE))
	w4.close()
	assert_bytes_eq(w4.get_sink().get_data(), expected)

	var w5 = _variant_writer()
	w5.write_variant(42, BinaryWriter.LENGTH_U8, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	w5.close()
	assert_bytes_eq(w5.get_sink().get_data(), expected)

func test_options_are_independent_per_variant_type() -> void:
	var null_writer = _variant_writer()
	null_writer.write_variant(null, BinaryWriter.LENGTH_U8, BinaryWriter.I8, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	null_writer.close()
	assert_bytes_eq(null_writer.get_sink().get_data(), [0x00])

	var bool_writer = _variant_writer()
	bool_writer.write_variant(true, BinaryWriter.LENGTH_U16, BinaryWriter.U8, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	bool_writer.close()
	assert_bytes_eq(bool_writer.get_sink().get_data(), [0x01, 0x01])

	var int_writer = _variant_writer()
	int_writer.write_variant(300, BinaryWriter.LENGTH_U8, BinaryWriter.I8, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	int_writer.close()
	assert_bytes_eq(int_writer.get_sink().get_data(), [0x02, 0x2C])

	var float_writer = _variant_writer()
	float_writer.write_variant(1.5, BinaryWriter.LENGTH_U8, BinaryWriter.U8, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	float_writer.close()
	assert_bytes_eq(float_writer.get_sink().get_data(), [0x03, 0x00, 0x00, 0xC0, 0x3F])

	var string_writer = _variant_writer()
	string_writer.write_variant("ab", BinaryWriter.LENGTH_U8, BinaryWriter.U8, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	string_writer.close()
	assert_bytes_eq(string_writer.get_sink().get_data(), [0x04, 0x02, 0x61, 0x62])



# endianness
func test_big_endian_applies_to_payloads_and_prefixes() -> void:
	var default_be := _default_float(1.5)
	default_be.reverse()
	var writer = _variant_writer(64, BinaryWriter.BIG)
	writer.write_variant(0x01020304, BinaryWriter.LENGTH_U64, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE))
	writer.write_variant(1.5)
	writer.write_variant("ab", BinaryWriter.LENGTH_U16)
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
	writer.write_variant("ab", BinaryWriter.LENGTH_U8)
	assert_eq(writer.get_bytes_pending(), 7)
	# the tag alone overflows, so the 7 pending bytes are flushed first
	writer.write_variant("x", BinaryWriter.LENGTH_U32)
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
