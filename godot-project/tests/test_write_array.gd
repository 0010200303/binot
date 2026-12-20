extends "res://tests/framework.gd"

const TAG_NIL := 0
const TAG_BOOL := 1
const TAG_INT := 2
const TAG_FLOAT := 3
const TAG_STRING := 4
const TAG_VECTOR2 := 5
const TAG_VECTOR2I := 6
const TAG_RECT2 := 7
const TAG_RECT2I := 8
const TAG_VECTOR3 := 9
const TAG_VECTOR3I := 10
const TAG_TRANSFORM2D := 11
const TAG_VECTOR4 := 12
const TAG_VECTOR4I := 13
const TAG_PLANE := 14
const TAG_QUATERNION := 15
const TAG_AABB := 16
const TAG_BASIS := 17
const TAG_TRANSFORM3D := 18
const TAG_PROJECTION := 19
const TAG_COLOR := 20
const TAG_ARRAY := 28
const TAG_PACKED_BYTE := 29
const TAG_PACKED_INT32 := 30
const TAG_PACKED_INT64 := 31
const TAG_PACKED_FLOAT32 := 32
const TAG_PACKED_FLOAT64 := 33
const TAG_PACKED_STRING := 34
const TAG_PACKED_VECTOR2 := 35
const TAG_PACKED_VECTOR3 := 36
const TAG_PACKED_COLOR := 37
const TAG_PACKED_VECTOR4 := 38

# special tags written inside packed array payloads
const PACKED_BYTE_PAYLOAD := 40
const PACKED_INT32_PAYLOAD := 41
const PACKED_INT64_PAYLOAD := 42
const PACKED_FLOAT32_PAYLOAD := 43
const PACKED_FLOAT64_PAYLOAD := 44
const PACKED_STRING_PAYLOAD := 45
const PACKED_VECTOR2_PAYLOAD := 46
const PACKED_VECTOR3_PAYLOAD := 47
const PACKED_COLOR_PAYLOAD := 48
const PACKED_VECTOR4_PAYLOAD := 49

# marker written for arrays whose element type is not known up front
const ARRAY_UNKNOWN_TYPE := 39



# helpers
func _bytes(parts: Array) -> PackedByteArray:
	var out := PackedByteArray()
	for part in parts:
		out.append_array(PackedByteArray(part))
	return out

func _le(value: int, width: int) -> Array:
	var out: Array = []
	for i in width:
		out.append((value >> (8 * i)) & 0xFF)
	return out

func _be(value: int, width: int) -> Array:
	var out := _le(value, width)
	out.reverse()
	return out

func _prefix(count: int, kind: int, big: bool = false) -> Array:
	var width := 0
	match kind:
		BinaryWriter.LENGTH_U8: width = 1
		BinaryWriter.LENGTH_U16: width = 2
		BinaryWriter.LENGTH_U32: width = 4
		BinaryWriter.LENGTH_U64: width = 8
	if big:
		return _be(count, width)
	return _le(count, width)

func _f32(value: float) -> Array:
	return Array(PackedFloat32Array([value]).to_byte_array())

func _f64(value: float) -> Array:
	return Array(PackedFloat64Array([value]).to_byte_array())

func _utf8(text: String) -> Array:
	return Array(text.to_utf8_buffer())

func _nulls(count: int) -> Array:
	var arr: Array = []
	arr.resize(count)
	return arr

func _i64(values: Array) -> Array:
	var out: Array = []
	for value in values:
		out.append_array(_le(value, 8))
	return out

func _default_floats(values: Array) -> Array:
	var out: Array = []
	for value in values:
		out.append_array(_default_float(value))
	return out

func _be_float(value: float) -> Array:
	var out := _default_float(value)
	out.reverse()
	return out

func _string_payload(values: Array, kind: int) -> Array:
	var out: Array = []
	for text in values:
		var encoded := _utf8(text)
		out.append_array(_prefix(encoded.size(), kind))
		out.append_array(encoded)
	return out

func _homogeneous_tag(type_id: int) -> int:
	return type_id | ARRAY_HOMOGENEOUS_MASK

func _typed_tag(type_id: int) -> int:
	return type_id | ARRAY_TYPED_MASK

func _homogeneous_head(
	count: int, type_id: int, kind: int = BinaryWriter.LENGTH_U32, big: bool = false
) -> Array:
	var out := _prefix(count, kind, big)
	out.append(_homogeneous_tag(type_id))
	return out

func _typed_head(
	count: int, type_id: int, kind: int = BinaryWriter.LENGTH_U32, big: bool = false
) -> Array:
	var out := _prefix(count, kind, big)
	out.append(_typed_tag(type_id))
	return out

func _int_sequence(count: int) -> Array[int]:
	var out: Array[int] = []
	for i in count:
		out.append(i)
	return out

func _geometry_cases() -> Array:
	return [
		[Vector2(1.5, -2.5), TAG_VECTOR2, "f", [1.5, -2.5]],
		[Vector2i(3, -4), TAG_VECTOR2I, "i", [3, -4]],
		[Vector3(1.5, -2.5, 3.5), TAG_VECTOR3, "f", [1.5, -2.5, 3.5]],
		[Vector3i(3, -4, 5), TAG_VECTOR3I, "i", [3, -4, 5]],
		[Vector4(1.5, -2.5, 3.5, -4.5), TAG_VECTOR4, "f", [1.5, -2.5, 3.5, -4.5]],
		[Vector4i(3, -4, 5, -6), TAG_VECTOR4I, "i", [3, -4, 5, -6]],
		[Rect2(1.5, -2.5, 3.5, 4.5), TAG_RECT2, "f", [1.5, -2.5, 3.5, 4.5]],
		[Rect2i(3, -4, 5, 6), TAG_RECT2I, "i", [3, -4, 5, 6]],
		[
			Basis(Vector3(1, 2, 3), Vector3(4, 5, 6), Vector3(7, 8, 9)),
			TAG_BASIS, "f", [1, 4, 7, 2, 5, 8, 3, 6, 9],
		],
		[
			Transform2D(Vector2(1, 2), Vector2(3, 4), Vector2(5, 6)),
			TAG_TRANSFORM2D, "f", [1, 2, 3, 4, 5, 6],
		],
		[
			Transform3D(
				Basis(Vector3(1, 2, 3), Vector3(4, 5, 6), Vector3(7, 8, 9)),
				Vector3(10, 11, 12)
			),
			TAG_TRANSFORM3D, "f", [1, 4, 7, 2, 5, 8, 3, 6, 9, 10, 11, 12],
		],
		[Plane(1.5, -2.5, 3.5, 4.5), TAG_PLANE, "f", [1.5, -2.5, 3.5, 4.5]],
		[Quaternion(1.5, -2.5, 3.5, -4.5), TAG_QUATERNION, "f", [1.5, -2.5, 3.5, -4.5]],
		[AABB(Vector3(1, 2, 3), Vector3(4, 5, 6)), TAG_AABB, "f", [1, 2, 3, 4, 5, 6]],
		[
			Projection(
				Vector4(1, 2, 3, 4), Vector4(5, 6, 7, 8),
				Vector4(9, 10, 11, 12), Vector4(13, 14, 15, 16)
			),
			TAG_PROJECTION, "f", [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16],
		],
	]

func _geometry_default_payload(case: Array) -> Array:
	var out: Array = []
	for comp in case[3]:
		if case[2] == "f":
			out.append_array(_default_float(comp))
		else:
			out.append_array(_le(comp, 8))
	return out



func _f32s(values: Array) -> Array:
	var out: Array = []
	for value in values:
		out.append_array(Array(PackedFloat32Array([value]).to_byte_array()))
	return out



# empty arrays
func test_empty_untyped_array_writes_unknown_type_tag() -> void:
	var writer = memory_writer(64)
	writer.write_array([], BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 5)
	assert_eq(writer.get_total_bytes(), 5)
	assert_bytes_eq(finalize(writer), [0x00, 0x00, 0x00, 0x00, ARRAY_UNKNOWN_TYPE])

func test_empty_array_all_length_kinds() -> void:
	var widths := {
		BinaryWriter.LENGTH_U8: 1,
		BinaryWriter.LENGTH_U16: 2,
		BinaryWriter.LENGTH_U32: 4,
		BinaryWriter.LENGTH_U64: 8,
	}
	for kind in widths:
		var writer = memory_writer(64)
		writer.write_array([], kind)
		assert_no_error(writer)
		assert_eq(
			writer.get_total_bytes(), widths[kind] + 1,
			"empty %d prefix width plus tag" % kind
		)
		var expected := PackedByteArray()
		expected.resize(widths[kind])
		expected.append(ARRAY_UNKNOWN_TYPE)
		assert_bytes_eq(finalize(writer), expected)

func test_empty_typed_array_writes_typed_tag() -> void:
	var empty: Array[int] = []
	assert_true(empty.is_typed())
	var writer = memory_writer(64)
	writer.write_array(empty, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 5)
	assert_bytes_eq(
		finalize(writer), [0x00, 0x00, 0x00, 0x00, _typed_tag(TAG_INT)]
	)

func test_empty_typed_unsupported_array_skips_prescan() -> void:
	# the count == 0 early return happens before the element prescan, so the
	# element type of an empty array is never inspected and no error is raised
	var empty: Array[StringName] = []
	assert_true(empty.is_typed())
	var writer = memory_writer(64)
	writer.write_array(empty, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 5)
	assert_bytes_eq(
		finalize(writer), [0x00, 0x00, 0x00, 0x00, _typed_tag(21)]
	)



# empty array type tags
func test_unknown_type_tag_value() -> void:
	assert_eq(ARRAY_UNKNOWN_TYPE, 39)
	assert_eq(ARRAY_UNKNOWN_TYPE & (ARRAY_TYPED_MASK | ARRAY_HOMOGENEOUS_MASK), 0)

func test_empty_untyped_array_is_unknown_for_every_prefix_and_endian() -> void:
	var widths := {
		BinaryWriter.LENGTH_U8: 1,
		BinaryWriter.LENGTH_U16: 2,
		BinaryWriter.LENGTH_U32: 4,
		BinaryWriter.LENGTH_U64: 8,
	}
	for kind in widths:
		for endian in [BinaryWriter.LITTLE, BinaryWriter.BIG]:
			var writer = BinaryWriter.create_to_memory(64, endian)
			writer.write_array([], kind)
			assert_no_error(writer)
			var expected := PackedByteArray()
			expected.resize(widths[kind])
			expected.append(ARRAY_UNKNOWN_TYPE)
			assert_bytes_eq(
				finalize(writer), expected,
				"empty untyped kind %d endian %d" % [kind, endian]
			)

func test_empty_typed_array_all_supported_builtins() -> void:
	var bools: Array[bool] = []
	var ints: Array[int] = []
	var floats: Array[float] = []
	var strings: Array[String] = []
	var vector2s: Array[Vector2] = []
	var vector2is: Array[Vector2i] = []
	var rect2s: Array[Rect2] = []
	var rect2is: Array[Rect2i] = []
	var vector3s: Array[Vector3] = []
	var vector3is: Array[Vector3i] = []
	var transform2ds: Array[Transform2D] = []
	var vector4s: Array[Vector4] = []
	var vector4is: Array[Vector4i] = []
	var planes: Array[Plane] = []
	var quaternions: Array[Quaternion] = []
	var aabbs: Array[AABB] = []
	var bases: Array[Basis] = []
	var transform3ds: Array[Transform3D] = []
	var projections: Array[Projection] = []
	var colors: Array[Color] = []
	var packed_bytes: Array[PackedByteArray] = []
	var packed_int32s: Array[PackedInt32Array] = []
	var packed_int64s: Array[PackedInt64Array] = []
	var packed_float32s: Array[PackedFloat32Array] = []
	var packed_float64s: Array[PackedFloat64Array] = []
	var packed_strings: Array[PackedStringArray] = []
	var packed_vector2s: Array[PackedVector2Array] = []
	var packed_vector3s: Array[PackedVector3Array] = []
	var packed_vector4s: Array[PackedVector4Array] = []
	var packed_colors: Array[PackedColorArray] = []
	var cases := [
		[bools, TAG_BOOL], [ints, TAG_INT], [floats, TAG_FLOAT],
		[strings, TAG_STRING], [vector2s, TAG_VECTOR2],
		[vector2is, TAG_VECTOR2I], [rect2s, TAG_RECT2],
		[rect2is, TAG_RECT2I], [vector3s, TAG_VECTOR3],
		[vector3is, TAG_VECTOR3I], [transform2ds, TAG_TRANSFORM2D],
		[vector4s, TAG_VECTOR4], [vector4is, TAG_VECTOR4I],
		[planes, TAG_PLANE], [quaternions, TAG_QUATERNION],
		[aabbs, TAG_AABB], [bases, TAG_BASIS],
		[transform3ds, TAG_TRANSFORM3D], [projections, TAG_PROJECTION],
		[colors, TAG_COLOR],
		[packed_bytes, TAG_PACKED_BYTE], [packed_int32s, TAG_PACKED_INT32],
		[packed_int64s, TAG_PACKED_INT64],
		[packed_float32s, TAG_PACKED_FLOAT32],
		[packed_float64s, TAG_PACKED_FLOAT64],
		[packed_strings, TAG_PACKED_STRING],
		[packed_vector2s, TAG_PACKED_VECTOR2],
		[packed_vector3s, TAG_PACKED_VECTOR3],
		[packed_vector4s, TAG_PACKED_VECTOR4],
		[packed_colors, TAG_PACKED_COLOR],
	]
	for case in cases:
		var writer = memory_writer(64)
		writer.write_array(case[0], BinaryWriter.LENGTH_U32)
		assert_no_error(writer, "empty typed tag %d" % case[1])
		assert_bytes_eq(
			finalize(writer),
			[0x00, 0x00, 0x00, 0x00, _typed_tag(case[1])],
			"empty typed tag %d" % case[1]
		)

func test_empty_typed_unsupported_builtins_write_masked_tag() -> void:
	# the count == 0 early return skips the element prescan, so unsupported
	# element types still get a typed tag and no error
	var string_names: Array[StringName] = []
	var dictionaries: Array[Dictionary] = []
	var objects: Array[Object] = []
	var cases := [
		[string_names, 21], [dictionaries, 27], [objects, 24],
	]
	for case in cases:
		var writer = memory_writer(64)
		writer.write_array(case[0], BinaryWriter.LENGTH_U32)
		assert_no_error(writer, "empty unsupported typed tag %d" % case[1])
		assert_bytes_eq(
			finalize(writer),
			[0x00, 0x00, 0x00, 0x00, _typed_tag(case[1])],
			"empty unsupported typed tag %d" % case[1]
		)

func test_empty_typed_array_respects_prefix_kinds_and_ignores_homogeneous_flag() -> void:
	var ints: Array[int] = []
	var widths := {
		BinaryWriter.LENGTH_U8: 1,
		BinaryWriter.LENGTH_U16: 2,
		BinaryWriter.LENGTH_U32: 4,
		BinaryWriter.LENGTH_U64: 8,
	}
	for kind in widths:
		for allow_homogeneous in [true, false]:
			var writer = memory_writer(64)
			writer.write_array(ints, kind, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT, allow_homogeneous)
			assert_no_error(writer)
			var expected := PackedByteArray()
			expected.resize(widths[kind])
			expected.append(_typed_tag(TAG_INT))
			assert_bytes_eq(
				finalize(writer), expected,
				"empty typed kind %d allow_homogeneous %s" % [
					kind, str(allow_homogeneous),
				]
			)

func test_mixed_array_writes_unknown_type_tag() -> void:
	# typed and homogeneous arrays carry the element type once; mixed arrays
	# carry ARRAY_UNKNOWN_TYPE, then each element keeps its plain type tag
	var writer = memory_writer(64)
	writer.write_array([1, "a"], BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var data := finalize(writer)
	assert_eq(data.size(), 4 + 1 + (1 + 8) + (1 + 4 + 1))
	assert_eq(data[4], ARRAY_UNKNOWN_TYPE, "mixed arrays carry an unknown type tag")
	assert_eq(data[5], TAG_INT, "first element tag follows the array type tag")
	assert_eq(data[5] & 0xC0, 0, "mixed element tags stay plain")



# mixed arrays
func test_mixed_array_unknown_tag_all_prefix_kinds() -> void:
	var widths := {
		BinaryWriter.LENGTH_U8: 1,
		BinaryWriter.LENGTH_U16: 2,
		BinaryWriter.LENGTH_U32: 4,
		BinaryWriter.LENGTH_U64: 8,
	}
	for kind in widths:
		var writer = memory_writer(64)
		writer.write_array([1, "a"], kind)
		assert_no_error(writer)
		var expected := _bytes([
			_prefix(2, kind), [ARRAY_UNKNOWN_TYPE],
			[TAG_INT] + _le(1, 8),
			[TAG_STRING] + _prefix(1, kind) + _utf8("a"),
		])
		assert_bytes_eq(finalize(writer), expected, "mixed prefix kind %d" % kind)

func test_mixed_array_mid_error_keeps_unknown_tag_and_prior_elements() -> void:
	var writer = memory_writer(128)
	writer.write_array([1, "x", NAN], BinaryWriter.LENGTH_U32, BinaryWriter.DEFAULT_INT_FORMAT, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(writer, default_float_nan_error())
	var expected := _bytes([
		_prefix(3, BinaryWriter.LENGTH_U32), [ARRAY_UNKNOWN_TYPE],
		[TAG_INT] + _le(1, 8),
		[TAG_STRING] + _le(1, 4) + _utf8("x"),
		[TAG_FLOAT],
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_mixed_array_default_wire_bytes() -> void:
	var arr: Array = [null, true, 1.5, 42, "hi"]
	var expected := _bytes([
		_prefix(5, BinaryWriter.DEFAULT_LENGTH_KIND),
		[ARRAY_UNKNOWN_TYPE],
		[TAG_NIL],
		[TAG_BOOL, 0x01],
		[TAG_FLOAT] + _default_float(1.5),
		[TAG_INT] + _le(42, 8),
		[TAG_STRING] + _le(2, 8) + _utf8("hi"),
	])
	var writer = memory_writer(64)
	writer.write_array(arr)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_mixed_array_keeps_plain_element_tags() -> void:
	var writer = memory_writer(128)
	writer.write_array([null, true, 1.5, 42, "hi"], BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var data := finalize(writer)
	assert_eq(data[4], ARRAY_UNKNOWN_TYPE, "mixed arrays carry an unknown type tag")
	assert_eq(data[5] & 0xC0, 0, "nil element tag is a plain type id")
	assert_eq(data[6] & 0xC0, 0, "bool element tag is a plain type id")
	assert_eq(data[8] & 0xC0, 0, "float element tag is a plain type id")
	var int_tag := 8 + 1 + default_float_width()
	assert_eq(data[int_tag] & 0xC0, 0, "int element tag is a plain type id")
	var string_tag := int_tag + 1 + 8
	assert_eq(data[string_tag] & 0xC0, 0, "string element tag is a plain type id")

func test_mixed_array_with_geometry_elements() -> void:
	var basis := Basis(Vector3(1, 2, 3), Vector3(4, 5, 6), Vector3(7, 8, 9))
	var arr: Array = [1, "a", Vector2(1.5, -2.5), null, true, basis]
	var expected := _bytes([
		_prefix(6, BinaryWriter.LENGTH_U32),
		[ARRAY_UNKNOWN_TYPE],
		[TAG_INT] + _le(1, 8),
		[TAG_STRING] + _le(1, 4) + _utf8("a"),
		[TAG_VECTOR2] + _default_floats([1.5, -2.5]),
		[TAG_NIL],
		[TAG_BOOL, 0x01],
		[TAG_BASIS] + _default_floats([1, 4, 7, 2, 5, 8, 3, 6, 9]),
	])
	var writer = memory_writer(128)
	writer.write_array(arr, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_all_geometry_types_in_one_mixed_array() -> void:
	var cases: Array = _geometry_cases()
	var values: Array = []
	var payload: Array = []
	for case in cases:
		values.append(case[0])
		payload.append(case[1])
		payload.append_array(_geometry_default_payload(case))
	var expected := _bytes([
		_prefix(15, BinaryWriter.LENGTH_U32), [ARRAY_UNKNOWN_TYPE], payload,
	])
	var writer = memory_writer(1024)
	writer.write_array(values, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)



# homogeneous untyped arrays
func test_homogeneous_nil_array() -> void:
	var writer = memory_writer(64)
	writer.write_array([null, null, null], BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([_homogeneous_head(3, TAG_NIL)])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_homogeneous_bool_array() -> void:
	var writer = memory_writer(64)
	writer.write_array([true, false, true], BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([
		_homogeneous_head(3, TAG_BOOL),
		[0x01, 0x00, 0x01],
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_homogeneous_int_array() -> void:
	var writer = memory_writer(64)
	writer.write_array([1, -2, 3], BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([
		_homogeneous_head(3, TAG_INT),
		_i64([1, -2, 3]),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_homogeneous_float_array() -> void:
	var writer = memory_writer(64)
	writer.write_array([1.5, -2.5], BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([
		_homogeneous_head(2, TAG_FLOAT),
		_default_floats([1.5, -2.5]),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_homogeneous_string_array() -> void:
	var writer = memory_writer(64)
	writer.write_array(["a", "bc"], BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([
		_homogeneous_head(2, TAG_STRING),
		_string_payload(["a", "bc"], BinaryWriter.LENGTH_U32),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_homogeneous_string_unicode_byte_length() -> void:
	var text := "é😀"
	assert_eq(text.to_utf8_buffer().size(), 6)
	var writer = memory_writer(64)
	writer.write_array([text], BinaryWriter.LENGTH_U16)
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([
			_homogeneous_head(1, TAG_STRING, BinaryWriter.LENGTH_U16),
			_prefix(6, BinaryWriter.LENGTH_U16),
			_utf8(text),
		])
	)

func test_single_element_array_uses_homogeneous_path() -> void:
	var int_writer = memory_writer(64)
	int_writer.write_array([42], BinaryWriter.LENGTH_U32)
	assert_no_error(int_writer)
	assert_bytes_eq(
		finalize(int_writer),
		_bytes([_homogeneous_head(1, TAG_INT), _i64([42])])
	)

	var nil_writer = memory_writer(64)
	nil_writer.write_array([null], BinaryWriter.LENGTH_U32)
	assert_no_error(nil_writer)
	assert_bytes_eq(finalize(nil_writer), _bytes([_homogeneous_head(1, TAG_NIL)]))

func test_homogeneous_geometry_arrays_all_types() -> void:
	var cases: Array = _geometry_cases()
	assert_eq(cases.size(), 15)
	for case in cases:
		assert_eq(typeof(case[0]), case[1])
		var payload := _geometry_default_payload(case)
		var expected := _bytes([
			_homogeneous_head(2, case[1]),
			payload,
			payload,
		])
		var writer = memory_writer(512)
		writer.write_array([case[0], case[0]], BinaryWriter.LENGTH_U32)
		assert_no_error(writer, "geometry tag %d" % case[1])
		assert_eq(writer.get_total_bytes(), expected.size(), "geometry tag %d" % case[1])
		assert_bytes_eq(finalize(writer), expected, "geometry tag %d" % case[1])

func test_basis_writes_rows_not_columns() -> void:
	var basis := Basis(Vector3(1, 2, 3), Vector3(4, 5, 6), Vector3(7, 8, 9))
	# the axis constructor stores the vectors as columns
	assert_eq(basis.x, Vector3(1, 2, 3))
	assert_eq(basis.y, Vector3(4, 5, 6))
	assert_eq(basis.z, Vector3(7, 8, 9))
	var writer = memory_writer(128)
	writer.write_array([basis], BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([
		_homogeneous_head(1, TAG_BASIS),
		_default_floats([1, 4, 7, 2, 5, 8, 3, 6, 9]),
	])
	assert_bytes_eq(finalize(writer), expected, "basis is serialized row major")

func test_homogeneous_tag_uses_homogeneous_mask() -> void:
	var writer = memory_writer(64)
	writer.write_array([1, 2], BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var data := finalize(writer)
	assert_eq(data[4], TAG_INT | ARRAY_HOMOGENEOUS_MASK)
	assert_eq(data[4] & ARRAY_TYPED_MASK, 0, "homogeneous tags have no typed bit")

func test_u8_string_length_255_in_homogeneous_array() -> void:
	var body := "a".repeat(255)
	var writer = memory_writer(512)
	writer.write_array([body], BinaryWriter.LENGTH_U8)
	assert_no_error(writer)
	var expected := _bytes([
		_homogeneous_head(1, TAG_STRING, BinaryWriter.LENGTH_U8),
		_prefix(255, BinaryWriter.LENGTH_U8),
		_utf8(body),
	])
	assert_eq(expected.size(), 258)
	assert_bytes_eq(finalize(writer), expected)



# typed arrays
func test_typed_int_array() -> void:
	var typed: Array[int] = [1, 2, 3]
	assert_eq(typed.get_typed_builtin(), TYPE_INT)
	var writer = memory_writer(64)
	writer.write_array(typed, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([_typed_head(3, TAG_INT), _i64([1, 2, 3])])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_typed_float_array() -> void:
	var typed: Array[float] = [1.5, -2.5]
	assert_eq(typed.get_typed_builtin(), TYPE_FLOAT)
	var writer = memory_writer(64)
	writer.write_array(typed, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([
		_typed_head(2, TAG_FLOAT),
		_default_floats([1.5, -2.5]),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_typed_string_array() -> void:
	var typed: Array[String] = ["a", "bc"]
	assert_eq(typed.get_typed_builtin(), TYPE_STRING)
	var writer = memory_writer(64)
	writer.write_array(typed, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([
		_typed_head(2, TAG_STRING),
		_string_payload(["a", "bc"], BinaryWriter.LENGTH_U32),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_typed_bool_array() -> void:
	var typed: Array[bool] = [true, false]
	assert_eq(typed.get_typed_builtin(), TYPE_BOOL)
	var writer = memory_writer(64)
	writer.write_array(typed, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([_typed_head(2, TAG_BOOL), [0x01, 0x00]])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_typed_geometry_arrays() -> void:
	var vectors: Array[Vector2] = [Vector2(1.5, -2.5), Vector2(3.5, 4.5)]
	var vector_writer = memory_writer(128)
	vector_writer.write_array(vectors, BinaryWriter.LENGTH_U32)
	assert_no_error(vector_writer)
	assert_bytes_eq(
		finalize(vector_writer),
		_bytes([
			_typed_head(2, TAG_VECTOR2),
			_default_floats([1.5, -2.5]),
			_default_floats([3.5, 4.5]),
		])
	)

	var int_vectors: Array[Vector3i] = [Vector3i(1, -2, 3)]
	var int_writer = memory_writer(128)
	int_writer.write_array(int_vectors, BinaryWriter.LENGTH_U32)
	assert_no_error(int_writer)
	assert_bytes_eq(
		finalize(int_writer),
		_bytes([_typed_head(1, TAG_VECTOR3I), _i64([1, -2, 3])])
	)

	var bases: Array[Basis] = [Basis(Vector3(1, 2, 3), Vector3(4, 5, 6), Vector3(7, 8, 9))]
	var basis_writer = memory_writer(128)
	basis_writer.write_array(bases, BinaryWriter.LENGTH_U32)
	assert_no_error(basis_writer)
	assert_bytes_eq(
		finalize(basis_writer),
		_bytes([_typed_head(1, TAG_BASIS), _default_floats([1, 4, 7, 2, 5, 8, 3, 6, 9])])
	)

	var projections: Array[Projection] = [
		Projection(
			Vector4(1, 2, 3, 4), Vector4(5, 6, 7, 8),
			Vector4(9, 10, 11, 12), Vector4(13, 14, 15, 16)
		)
	]
	var projection_writer = memory_writer(256)
	projection_writer.write_array(projections, BinaryWriter.LENGTH_U32)
	assert_no_error(projection_writer)
	assert_bytes_eq(
		finalize(projection_writer),
		_bytes([
			_typed_head(1, TAG_PROJECTION),
			_default_floats([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]),
		])
	)

func test_typed_tag_uses_typed_mask() -> void:
	var typed: Array[int] = [1]
	var writer = memory_writer(64)
	writer.write_array(typed, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var data := finalize(writer)
	assert_eq(data[4], TAG_INT | ARRAY_TYPED_MASK)
	assert_eq(data[4] & ARRAY_HOMOGENEOUS_MASK, 0, "typed tags have no homogeneous bit")

func test_array_variant_is_not_typed() -> void:
	var homogeneous_variant: Array[Variant] = [1, 2]
	assert_false(homogeneous_variant.is_typed())
	var homogeneous_writer = memory_writer(64)
	homogeneous_writer.write_array(homogeneous_variant, BinaryWriter.LENGTH_U32)
	assert_no_error(homogeneous_writer)
	assert_bytes_eq(
		finalize(homogeneous_writer),
		_bytes([_homogeneous_head(2, TAG_INT), _i64([1, 2])])
	)

	var mixed_variant: Array[Variant] = [1, 2.5, "x"]
	assert_false(mixed_variant.is_typed())
	var mixed_writer = memory_writer(128)
	mixed_writer.write_array(mixed_variant, BinaryWriter.LENGTH_U32)
	assert_no_error(mixed_writer)
	assert_bytes_eq(
		finalize(mixed_writer),
		_bytes([
			_prefix(3, BinaryWriter.LENGTH_U32),
			[ARRAY_UNKNOWN_TYPE],
			[TAG_INT] + _le(1, 8),
			[TAG_FLOAT] + _default_float(2.5),
			[TAG_STRING] + _le(1, 4) + _utf8("x"),
		])
	)

func test_typed_int_array_differs_from_plain_array() -> void:
	var typed: Array[int] = [1, 2, 3]
	var plain: Array = [1, 2, 3]
	var typed_writer = memory_writer(64)
	var plain_writer = memory_writer(64)
	typed_writer.write_array(typed, BinaryWriter.LENGTH_U32)
	plain_writer.write_array(plain, BinaryWriter.LENGTH_U32)
	assert_no_error(typed_writer)
	assert_no_error(plain_writer)
	var typed_data := finalize(typed_writer)
	var plain_data := finalize(plain_writer)
	assert_eq(typed_data.size(), plain_data.size())
	assert_eq(typed_data[4], TAG_INT | ARRAY_TYPED_MASK)
	assert_eq(plain_data[4], TAG_INT | ARRAY_HOMOGENEOUS_MASK)
	assert_bytes_eq(typed_data.slice(5), plain_data.slice(5), "payloads stay identical")



# opt out of the homogeneous path
func test_allow_homogeneous_false_uses_element_tags() -> void:
	var writer = memory_writer(64)
	writer.write_array([1, 2], BinaryWriter.LENGTH_U32, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT, false)
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([
			_prefix(2, BinaryWriter.LENGTH_U32),
			[ARRAY_UNKNOWN_TYPE],
			[TAG_INT] + _le(1, 8),
			[TAG_INT] + _le(2, 8),
		])
	)

func test_typed_array_wins_over_allow_homogeneous_false() -> void:
	var typed: Array[int] = [1, 2]
	var writer = memory_writer(64)
	writer.write_array(typed, BinaryWriter.LENGTH_U32, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT, false)
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([_typed_head(2, TAG_INT), _i64([1, 2])])
	)

func test_allow_homogeneous_false_leaves_mixed_array_unchanged() -> void:
	var arr: Array = [1, "a"]
	var default_writer = memory_writer(64)
	default_writer.write_array(arr, BinaryWriter.LENGTH_U32)
	var opt_out_writer = memory_writer(64)
	opt_out_writer.write_array(arr, BinaryWriter.LENGTH_U32, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT, false)
	assert_no_error(default_writer)
	assert_no_error(opt_out_writer)
	assert_bytes_eq(finalize(default_writer), finalize(opt_out_writer))



# unsupported elements
func test_unsupported_string_name_element_writes_nothing() -> void:
	var writer = memory_writer(128)
	writer.write_array([1, StringName("name")], BinaryWriter.LENGTH_U32)
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])

func test_unsupported_dictionary_element_writes_nothing() -> void:
	var writer = memory_writer(128)
	writer.write_array([Dictionary()], BinaryWriter.LENGTH_U32)
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])

func test_typed_color_array_writes_typed_tag() -> void:
	var colors: Array[Color] = [Color(1, 0, 0, 1), Color(0, 1, 0, 1)]
	var writer = memory_writer(128)
	writer.write_array(colors, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(2, BinaryWriter.LENGTH_U32), [_typed_tag(TAG_COLOR)],
		[0x00, 0x00, 0x80, 0x3F], [0x00, 0x00, 0x00, 0x00],
		[0x00, 0x00, 0x00, 0x00], [0x00, 0x00, 0x80, 0x3F],
		[0x00, 0x00, 0x00, 0x00], [0x00, 0x00, 0x80, 0x3F],
		[0x00, 0x00, 0x00, 0x00], [0x00, 0x00, 0x80, 0x3F],
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_prescan_runs_before_count_overflow() -> void:
	var arr := _nulls(256)
	arr[255] = StringName("name")
	var writer = memory_writer(512)
	writer.write_array(arr, BinaryWriter.LENGTH_U8)
	assert_error(
		writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE,
		"prescan wins over the u8 count overflow"
	)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])

func test_unsupported_element_types_write_nothing() -> void:
	var rid: RID
	var signal_value: Signal
	var callable: Callable
	var values: Array = [
		StringName("name"),
		NodePath("a/b"),
		rid,
		RefCounted.new(),
		callable,
		signal_value,
		Dictionary(),
	]
	# the unsupported range is StringName 21 through Dictionary 27
	assert_eq(values.size(), 7)
	for value in values:
		assert_true(typeof(value) >= 21 and typeof(value) <= 27, "type id %d" % typeof(value))
		var writer = memory_writer(128)
		writer.write_array([value], BinaryWriter.LENGTH_U32)
		assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE, "type id %d" % typeof(value))
		assert_eq(writer.get_total_bytes(), 0)



# nested arrays
func test_nested_homogeneous_arrays_bytes() -> void:
	var writer = memory_writer(256)
	writer.write_array([[1, 2], [3]], BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(2, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(2, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_INT)], _i64([1, 2]),
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_INT)], _i64([3]),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_nested_mixed_array_bytes() -> void:
	var writer = memory_writer(256)
	writer.write_array([1, [2, 3]], BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(2, BinaryWriter.LENGTH_U32), [ARRAY_UNKNOWN_TYPE],
		[TAG_INT] + _i64([1]),
		[TAG_ARRAY], _prefix(2, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_INT)],
		_i64([2, 3]),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_nested_triple_array_bytes() -> void:
	var writer = memory_writer(256)
	writer.write_array([[[1]]], BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_INT)], _i64([1]),
	])
	assert_bytes_eq(finalize(writer), expected)

func test_nested_four_level_array_bytes() -> void:
	var writer = memory_writer(256)
	writer.write_array([[[[1]]]], BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_INT)], _i64([1]),
	])
	assert_bytes_eq(finalize(writer), expected)

func test_nested_empty_inner_arrays() -> void:
	var single = memory_writer(128)
	single.write_array([[]], BinaryWriter.LENGTH_U32)
	assert_no_error(single)
	var single_expected := _bytes([
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(0, BinaryWriter.LENGTH_U32), [ARRAY_UNKNOWN_TYPE],
	])
	assert_bytes_eq(finalize(single), single_expected)

	var multi = memory_writer(128)
	multi.write_array([[], []], BinaryWriter.LENGTH_U32)
	assert_no_error(multi)
	var multi_expected := _bytes([
		_prefix(2, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(0, BinaryWriter.LENGTH_U32), [ARRAY_UNKNOWN_TYPE],
		_prefix(0, BinaryWriter.LENGTH_U32), [ARRAY_UNKNOWN_TYPE],
	])
	assert_bytes_eq(finalize(multi), multi_expected)

func test_nested_outer_allow_homogeneous_false() -> void:
	var writer = memory_writer(256)
	writer.write_array([[1, 2], [3]], BinaryWriter.LENGTH_U32, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.DEFAULT_FLOAT_FORMAT, false)
	assert_no_error(writer)
	# opt out affects only the outer array, nested arrays keep the homogeneous path
	var expected := _bytes([
		_prefix(2, BinaryWriter.LENGTH_U32), [ARRAY_UNKNOWN_TYPE],
		[TAG_ARRAY], _prefix(2, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_INT)],
		_i64([1, 2]),
		[TAG_ARRAY], _prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_INT)],
		_i64([3]),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_typed_array_of_arrays_bytes() -> void:
	var typed: Array[Array] = [[1], [2, 3]]
	assert_true(typed.is_typed())
	assert_eq(typed.get_typed_builtin(), TAG_ARRAY)
	var writer = memory_writer(256)
	writer.write_array(typed, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(2, BinaryWriter.LENGTH_U32), [_typed_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_INT)], _i64([1]),
		_prefix(2, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_INT)], _i64([2, 3]),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_nested_unsupported_element_is_found_at_its_level() -> void:
	var writer = memory_writer(256)
	writer.write_array([[1, [StringName("x")]]], BinaryWriter.LENGTH_U32)
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	# prescan is per array level, so the outer heads are already written
	var expected := _bytes([
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(2, BinaryWriter.LENGTH_U32), [ARRAY_UNKNOWN_TYPE],
		[TAG_INT] + _i64([1]),
		[TAG_ARRAY],
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)



# color and packed elements
func test_homogeneous_color_array() -> void:
	var writer = memory_writer(128)
	writer.write_array([Color(1.0, 0.5, 0.25, 1.0), Color(0.0, 1.0, 0.0, 1.0)], BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(2, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_COLOR)],
		_f32s([1.0, 0.5, 0.25, 1.0]), _f32s([0.0, 1.0, 0.0, 1.0]),
	])
	assert_bytes_eq(finalize(writer), expected)

func test_homogeneous_packed_arrays_default() -> void:
	var cases := [
		[
			PackedByteArray([0, 1, 255]), TAG_PACKED_BYTE,
			[0, 1, 255], 3,
		],
		[
			PackedInt32Array([1, -2]), TAG_PACKED_INT32,
			Array(PackedInt32Array([1, -2]).to_byte_array()), 2,
		],
		[
			PackedInt64Array([1, -2]), TAG_PACKED_INT64,
			Array(PackedInt64Array([1, -2]).to_byte_array()), 2,
		],
		[
			PackedFloat32Array([1.5, -2.5]), TAG_PACKED_FLOAT32,
			Array(PackedFloat32Array([1.5, -2.5]).to_byte_array()), 2,
		],
		[
			PackedFloat64Array([1.5, -2.5]), TAG_PACKED_FLOAT64,
			Array(PackedFloat64Array([1.5, -2.5]).to_byte_array()), 2,
		],
		[
			PackedVector2Array([Vector2(1, 2)]), TAG_PACKED_VECTOR2,
			Array(PackedVector2Array([Vector2(1, 2)]).to_byte_array()), 1,
		],
		[
			PackedVector3Array([Vector3(1, 2, 3)]), TAG_PACKED_VECTOR3,
			Array(PackedVector3Array([Vector3(1, 2, 3)]).to_byte_array()), 1,
		],
		[
			PackedVector4Array([Vector4(1, 2, 3, 4)]), TAG_PACKED_VECTOR4,
			Array(PackedVector4Array([Vector4(1, 2, 3, 4)]).to_byte_array()), 1,
		],
		[
			PackedColorArray([Color(1, 0, 0, 1)]), TAG_PACKED_COLOR,
			Array(PackedColorArray([Color(1, 0, 0, 1)]).to_byte_array()), 1,
		],
	]
	for case in cases:
		var writer = memory_writer(256)
		writer.write_array([case[0]])
		assert_no_error(writer, "packed tag %d" % case[1])
		var expected := _bytes([
			_prefix(1, BinaryWriter.DEFAULT_LENGTH_KIND), [_homogeneous_tag(case[1])],
			_prefix(case[3], BinaryWriter.DEFAULT_LENGTH_KIND), case[2],
		])
		assert_bytes_eq(finalize(writer), expected, "packed tag %d" % case[1])

	var strings = memory_writer(256)
	strings.write_array([PackedStringArray(["a", "bc"])])
	assert_no_error(strings)
	assert_bytes_eq(
		finalize(strings),
		_bytes([
			_prefix(1, BinaryWriter.DEFAULT_LENGTH_KIND), [_homogeneous_tag(TAG_PACKED_STRING)],
			_prefix(2, BinaryWriter.DEFAULT_LENGTH_KIND),
			_string_payload(["a", "bc"], BinaryWriter.DEFAULT_LENGTH_KIND),
		])
	)

func test_typed_packed_array_writes_typed_tag() -> void:
	var typed: Array[PackedByteArray] = [PackedByteArray([1, 2])]
	assert_true(typed.is_typed())
	var writer = memory_writer(64)
	writer.write_array(typed, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([
			_prefix(1, BinaryWriter.LENGTH_U32), [_typed_tag(TAG_PACKED_BYTE)],
			_prefix(2, BinaryWriter.LENGTH_U32), [1, 2],
		])
	)

func test_mixed_array_with_color_and_packed_elements() -> void:
	var writer = memory_writer(256)
	writer.write_array(
		[1, Color(1.0, 0.5, 0.25, 1.0), PackedByteArray([9]),
			PackedInt64Array([-2])],
		BinaryWriter.LENGTH_U16
	)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(4, BinaryWriter.LENGTH_U16), [ARRAY_UNKNOWN_TYPE],
		[TAG_INT] + _le(1, 8),
		[TAG_COLOR] + _f32s([1.0, 0.5, 0.25, 1.0]),
		[TAG_PACKED_BYTE] + _prefix(1, BinaryWriter.LENGTH_U16) +
			[9],
		[TAG_PACKED_INT64] + _prefix(1, BinaryWriter.LENGTH_U16) +
			Array(PackedInt64Array([-2]).to_byte_array()),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_packed_array_length_kind_propagation() -> void:
	var writer = memory_writer(64)
	writer.write_array([PackedByteArray([1, 2])], BinaryWriter.LENGTH_U8)
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		[0x01, _homogeneous_tag(TAG_PACKED_BYTE), 0x02,
			0x01, 0x02]
	)

func test_packed_array_big_endian_prefix_only() -> void:
	var writer = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	writer.write_array([PackedInt32Array([1, -2])], BinaryWriter.LENGTH_U16)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(1, BinaryWriter.LENGTH_U16, true),
		[_homogeneous_tag(TAG_PACKED_INT32)],
		_prefix(2, BinaryWriter.LENGTH_U16, true),
		Array(PackedInt32Array([1, -2]).to_byte_array()),
	])
	assert_bytes_eq(finalize(writer), expected)



# formats and endianness
func test_homogeneous_int_format_propagation() -> void:
	var cases := [
		[BinaryWriter.I8, [1, -2], 1],
		[BinaryWriter.LENGTH_U8, [200, 1], 1],
		[(BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), [1, -2], 2],
		[BinaryWriter.LENGTH_U16, [60000, 1], 2],
		[(BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), [1, -2], 4],
		[BinaryWriter.LENGTH_U32, [3000000000, 1], 4],
		[(BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), [1, -2], 8],
		[BinaryWriter.LENGTH_U64, [-1, 1], 8],
	]
	for entry in cases:
		var payload: Array = []
		for value in entry[1]:
			payload.append_array(_le(value, entry[2]))
		var expected := _bytes([_homogeneous_head(2, TAG_INT), payload])
		var writer = memory_writer(64)
		writer.write_array(entry[1], BinaryWriter.LENGTH_U32, entry[0])
		assert_no_error(writer, "int format %d" % entry[0])
		assert_bytes_eq(finalize(writer), expected, "int format %d" % entry[0])

func test_homogeneous_float_format_propagation() -> void:
	var cases := [
		[BinaryWriter.F32, _f32(1.5)],
		[(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN), _f32(1.5)],
		[(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), _f32(1.5)],
		[BinaryWriter.F64, _f64(1.5)],
		[(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN), _f64(1.5)],
		[(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), _f64(1.5)],
	]
	for entry in cases:
		var expected := _bytes([_homogeneous_head(1, TAG_FLOAT), entry[1]])
		var writer = memory_writer(64)
		writer.write_array([1.5], BinaryWriter.LENGTH_U32, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), entry[0])
		assert_no_error(writer, "float format %d" % entry[0])
		assert_bytes_eq(finalize(writer), expected, "float format %d" % entry[0])

func test_geometry_float_width_propagation() -> void:
	var cases: Array = _geometry_cases()
	var checked := 0
	for case in cases:
		if case[2] != "f":
			continue
		var payload: Array = []
		for comp in case[3]:
			payload.append_array(_f64(comp))
		var expected := _bytes([_homogeneous_head(1, case[1]), payload])
		var writer = memory_writer(512)
		writer.write_array([case[0]], BinaryWriter.LENGTH_U32, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
		assert_no_error(writer, "geometry tag %d" % case[1])
		assert_eq(expected.size(), 5 + 8 * case[3].size(), "f64 width for tag %d" % case[1])
		assert_bytes_eq(finalize(writer), expected, "f64 geometry tag %d" % case[1])
		checked += 1
	assert_eq(checked, 11)

func test_geometry_int_format_propagation() -> void:
	var cases: Array = _geometry_cases()
	var checked := 0
	for case in cases:
		if case[2] != "i":
			continue
		var payload: Array = []
		for comp in case[3]:
			payload.append_array(_le(comp & 0xFF, 1))
		var expected := _bytes([_homogeneous_head(1, case[1]), payload])
		var writer = memory_writer(512)
		writer.write_array([case[0]], BinaryWriter.LENGTH_U32, BinaryWriter.LENGTH_U8)
		assert_no_error(writer, "geometry tag %d" % case[1])
		assert_bytes_eq(finalize(writer), expected, "u8 geometry tag %d" % case[1])
		checked += 1
	assert_eq(checked, 4)

	var wide = memory_writer(128)
	wide.write_array([Vector3i(1, -2, 3)], BinaryWriter.LENGTH_U32, (BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE))
	assert_no_error(wide)
	assert_bytes_eq(
		finalize(wide),
		_bytes([
			_homogeneous_head(1, TAG_VECTOR3I),
			_le(1, 2), _le(-2, 2), _le(3, 2),
		])
	)

func test_geometry_big_endian_components() -> void:
	var writer = BinaryWriter.create_to_memory(512, BinaryWriter.BIG)
	writer.write_array([
		Vector2(1.5, -2.5),
		Vector2i(3, -4),
		Plane(1.5, -2.5, 3.5, 4.5),
	], BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(3, BinaryWriter.LENGTH_U32, true),
		[ARRAY_UNKNOWN_TYPE],
		[TAG_VECTOR2], _be_float(1.5), _be_float(-2.5),
		[TAG_VECTOR2I], _be(3, 8), _be(-4, 8),
		[TAG_PLANE],
		_be_float(1.5), _be_float(-2.5), _be_float(3.5), _be_float(4.5),
	])
	assert_eq(expected.size(), 4 + 1 + 9 + 17 + 17)
	assert_bytes_eq(finalize(writer), expected)

func test_typed_int_format_and_truncate_propagation() -> void:
	var typed: Array[int] = [1, 300]
	var writer = memory_writer(64)
	writer.write_array(typed, BinaryWriter.LENGTH_U32, BinaryWriter.U8)
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([_typed_head(2, TAG_INT), [0x01, 0x2C]])
	)

func test_string_length_kind_propagation() -> void:
	for kind in [BinaryWriter.LENGTH_U8, BinaryWriter.LENGTH_U16, BinaryWriter.LENGTH_U32, BinaryWriter.LENGTH_U64]:
		var homogeneous = memory_writer(128)
		homogeneous.write_array(["a", "bc"], kind)
		assert_no_error(homogeneous)
		assert_bytes_eq(
			finalize(homogeneous),
			_bytes([
				_homogeneous_head(2, TAG_STRING, kind),
				_string_payload(["a", "bc"], kind),
			]),
			"homogeneous length kind %d" % kind
		)

		var typed: Array[String] = ["a", "bc"]
		var typed_writer = memory_writer(128)
		typed_writer.write_array(typed, kind)
		assert_no_error(typed_writer)
		assert_bytes_eq(
			finalize(typed_writer),
			_bytes([
				_typed_head(2, TAG_STRING, kind),
				_string_payload(["a", "bc"], kind),
			]),
			"typed length kind %d" % kind
		)

func test_homogeneous_big_endian_payloads() -> void:
	var int_writer = BinaryWriter.create_to_memory(128, BinaryWriter.BIG)
	int_writer.write_array([1, -2], BinaryWriter.LENGTH_U32)
	assert_no_error(int_writer)
	assert_bytes_eq(
		finalize(int_writer),
		_bytes([_homogeneous_head(2, TAG_INT, BinaryWriter.LENGTH_U32, true), _be(1, 8), _be(-2, 8)])
	)

	var float_writer = BinaryWriter.create_to_memory(128, BinaryWriter.BIG)
	float_writer.write_array([1.5], BinaryWriter.LENGTH_U32)
	assert_no_error(float_writer)
	assert_bytes_eq(
		finalize(float_writer),
		_bytes([_homogeneous_head(1, TAG_FLOAT, BinaryWriter.LENGTH_U32, true), _be_float(1.5)])
	)

	var string_writer = BinaryWriter.create_to_memory(128, BinaryWriter.BIG)
	string_writer.write_array(["ab"], BinaryWriter.LENGTH_U16)
	assert_no_error(string_writer)
	assert_bytes_eq(
		finalize(string_writer),
		_bytes([
			_homogeneous_head(1, TAG_STRING, BinaryWriter.LENGTH_U16, true),
			_prefix(2, BinaryWriter.LENGTH_U16, true),
			_utf8("ab"),
		])
	)

func test_typed_array_big_endian_payloads() -> void:
	var typed: Array[int] = [1, 2]
	var writer = BinaryWriter.create_to_memory(128, BinaryWriter.BIG)
	writer.write_array(typed, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var data := finalize(writer)
	assert_eq(data[4], TAG_INT | ARRAY_TYPED_MASK, "the type tag stays one untouched byte")
	assert_bytes_eq(
		data,
		_bytes([_typed_head(2, TAG_INT, BinaryWriter.LENGTH_U32, true), _be(1, 8), _be(2, 8)])
	)

func test_native_endian_matches_little_for_optimized_paths() -> void:
	var arrays: Array = [
		[1, -2],
		[1.5, -2.5],
		["a", "bc"],
	]
	for arr in arrays:
		var native = BinaryWriter.create_to_memory(128, BinaryWriter.NATIVE)
		var little = BinaryWriter.create_to_memory(128, BinaryWriter.LITTLE)
		native.write_array(arr, BinaryWriter.LENGTH_U32)
		little.write_array(arr, BinaryWriter.LENGTH_U32)
		assert_no_error(native)
		assert_no_error(little)
		assert_bytes_eq(finalize(native), finalize(little))

	var typed: Array[int] = [1, 2]
	var native_typed = BinaryWriter.create_to_memory(128, BinaryWriter.NATIVE)
	var little_typed = BinaryWriter.create_to_memory(128, BinaryWriter.LITTLE)
	native_typed.write_array(typed, BinaryWriter.LENGTH_U32)
	little_typed.write_array(typed, BinaryWriter.LENGTH_U32)
	assert_bytes_eq(finalize(native_typed), finalize(little_typed))



# invalid formats
func test_invalid_length_kind_zero_bytes() -> void:
	for bad_kind in [4, 6, -1, 255]:
		var writer = memory_writer(64)
		writer.write_array([1], bad_kind)
		assert_error(writer, BinaryWriter.UNKNOWN_LENGTH_KIND, "kind %d" % bad_kind)
		assert_eq(writer.get_total_bytes(), 0)
		assert_bytes_eq(finalize(writer), [])

	# format validation runs before the element prescan
	var prescan = memory_writer(64)
	prescan.write_array([StringName()], 9)
	assert_error(prescan, BinaryWriter.UNKNOWN_LENGTH_KIND)
	assert_eq(prescan.get_total_bytes(), 0)

func test_invalid_int_format_zero_bytes() -> void:
	for bad_format in [16, 17, -1, 255]:
		var writer = memory_writer(64)
		writer.write_array([1], BinaryWriter.LENGTH_U32, bad_format)
		assert_error(writer, BinaryWriter.UNKNOWN_INT_FORMAT, "format %d" % bad_format)
		assert_eq(writer.get_total_bytes(), 0)
		assert_bytes_eq(finalize(writer), [])

	var prescan = memory_writer(64)
	prescan.write_array([StringName()], BinaryWriter.LENGTH_U32, 16)
	assert_error(prescan, BinaryWriter.UNKNOWN_INT_FORMAT)
	assert_eq(prescan.get_total_bytes(), 0)

func test_invalid_float_format_zero_bytes() -> void:
	for bad_format in [8, 9, -1, 255]:
		var writer = memory_writer(64)
		writer.write_array([1.0], BinaryWriter.LENGTH_U32, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), bad_format)
		assert_error(writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT, "format %d" % bad_format)
		assert_eq(writer.get_total_bytes(), 0)
		assert_bytes_eq(finalize(writer), [])

	var prescan = memory_writer(64)
	prescan.write_array([StringName()], BinaryWriter.LENGTH_U32, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), 8)
	assert_error(prescan, BinaryWriter.UNKNOWN_FLOAT_FORMAT)
	assert_eq(prescan.get_total_bytes(), 0)



# errors on the optimized paths
func test_homogeneous_mid_error_partial_bytes() -> void:
	var writer = memory_writer(64)
	writer.write_array([1, 300], BinaryWriter.LENGTH_U32, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE))
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	var expected := _bytes([
		_prefix(2, BinaryWriter.LENGTH_U32),
		[_homogeneous_tag(TAG_INT)],
		[0x01],
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_eq(writer.get_bytes_pending(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_homogeneous_float_mid_error_partial_bytes() -> void:
	var writer = memory_writer(64)
	writer.write_array([1.0, NAN], BinaryWriter.LENGTH_U32, BinaryWriter.DEFAULT_INT_FORMAT, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(writer, default_float_nan_error())
	var expected := _bytes([
		_homogeneous_head(2, TAG_FLOAT),
		_default_float(1.0),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_typed_mid_error_partial_bytes() -> void:
	var typed: Array[int] = [1, 300]
	var writer = memory_writer(64)
	writer.write_array(typed, BinaryWriter.LENGTH_U32, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE))
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	var expected := _bytes([
		_typed_head(2, TAG_INT),
		[0x01],
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_string_overflow_in_homogeneous_array() -> void:
	var writer = memory_writer(1024)
	writer.write_array(["a".repeat(256)], BinaryWriter.LENGTH_U8)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	var expected := _bytes([
		_prefix(1, BinaryWriter.LENGTH_U8),
		[_homogeneous_tag(TAG_STRING)],
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_mid_error_is_sticky_on_optimized_path() -> void:
	var writer = memory_writer(64)
	writer.write_array([1, 300], BinaryWriter.LENGTH_U32, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE))
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	var total := writer.get_total_bytes()
	assert_eq(total, 6)

	writer.write_array([2, 3], BinaryWriter.LENGTH_U32)
	writer.write_u8(0xFF)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_total_bytes(), total)

func test_array_after_prior_error_is_ignored() -> void:
	var writer = memory_writer(64)
	writer.write_u8(256, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	writer.write_array([1, 2], BinaryWriter.LENGTH_U32)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])



# count boundaries
func test_u8_count_255_null_array_succeeds() -> void:
	var writer = memory_writer(512)
	writer.write_array(_nulls(255), BinaryWriter.LENGTH_U8)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 2)
	assert_bytes_eq(
		finalize(writer),
		_bytes([_prefix(255, BinaryWriter.LENGTH_U8), [_homogeneous_tag(TAG_NIL)]])
	)

func test_u8_count_256_null_array_fails() -> void:
	var writer = memory_writer(512)
	writer.write_array(_nulls(256), BinaryWriter.LENGTH_U8)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])

func test_u16_count_65535_null_array_succeeds() -> void:
	var writer = memory_writer(1024)
	writer.write_array(_nulls(65535), BinaryWriter.LENGTH_U16)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 3)
	assert_bytes_eq(
		finalize(writer),
		_bytes([_prefix(65535, BinaryWriter.LENGTH_U16), [_homogeneous_tag(TAG_NIL)]])
	)

func test_u16_count_65536_null_array_fails() -> void:
	var writer = memory_writer(1024)
	writer.write_array(_nulls(65536), BinaryWriter.LENGTH_U16)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U16)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])

func test_typed_u8_count_255_succeeds() -> void:
	var typed := _int_sequence(255)
	assert_true(typed.is_typed())
	assert_eq(typed.size(), 255)
	var writer = memory_writer(1024)
	writer.write_array(typed, BinaryWriter.LENGTH_U8, BinaryWriter.LENGTH_U8)
	assert_no_error(writer)
	var expected := _bytes([_typed_head(255, TAG_INT, BinaryWriter.LENGTH_U8)])
	for i in 255:
		expected.append(i & 0xFF)
	assert_eq(writer.get_total_bytes(), 257)
	assert_bytes_eq(finalize(writer), expected)

func test_typed_u8_count_256_fails() -> void:
	var typed := _int_sequence(256)
	var writer = memory_writer(1024)
	writer.write_array(typed, BinaryWriter.LENGTH_U8, BinaryWriter.LENGTH_U8)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])



# conversions and accounting
func test_packed_int32_array_becomes_homogeneous() -> void:
	var packed := PackedInt32Array([1, 2, 3])
	var writer = memory_writer(64)
	writer.write_array(packed, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([_homogeneous_head(3, TAG_INT), _i64([1, 2, 3])])
	)

func test_small_buffer_optimized_array_accounting() -> void:
	var arr: Array = [1, 2]
	var writer = memory_writer(1)
	writer.write_array(arr, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var reference = memory_writer(4096)
	reference.write_array(arr, BinaryWriter.LENGTH_U32)
	var expected := finalize(reference)
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_eq(writer.get_bytes_written(), expected.size())
	assert_eq(writer.get_bytes_pending(), 0)
	assert_bytes_eq(finalize(writer), expected)

func test_optimized_array_pending_flush_and_close() -> void:
	var arr: Array = [1, 2]
	var writer = memory_writer(1024)
	writer.write_array(arr, BinaryWriter.LENGTH_U32)
	var expected := _bytes([_homogeneous_head(2, TAG_INT), _i64([1, 2])])
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_eq(writer.get_bytes_pending(), expected.size())
	assert_eq(writer.get_bytes_written(), 0)
	writer.flush()
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), expected.size())
	assert_bytes_eq(writer.get_sink().get_data(), expected)

func test_zero_buffer_direct_writes_for_optimized_array() -> void:
	var typed: Array[int] = [1, 2]
	var expected := _bytes([_typed_head(2, TAG_INT), _i64([1, 2])])
	var writer = BinaryWriter.create_to_memory()
	assert_eq(writer.get_buffer_size(), 0)
	writer.write_array(typed, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_written(), expected.size())
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), expected.size())
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), expected)



# exhaustive typed arrays
func test_typed_arrays_every_supported_builtin() -> void:
	var cases: Array = [
		[TAG_BOOL, [true, false], [0x01, 0x00]],
		[TAG_INT, [1, -2], _i64([1, -2])],
		[TAG_FLOAT, [1.5, -2.5], _default_floats([1.5, -2.5])],
		[TAG_STRING, ["a", "bc"], _string_payload(["a", "bc"], BinaryWriter.LENGTH_U32)],
	]
	for geometry_case in _geometry_cases():
		cases.append([
			geometry_case[1],
			[geometry_case[0], geometry_case[0]],
			_geometry_default_payload(geometry_case) +
				_geometry_default_payload(geometry_case),
		])
	cases.append([
		TAG_COLOR,
		[Color(1.0, 0.5, 0.25, 1.0), Color(0.0, 1.0, 0.0, 1.0)],
		_f32s([1.0, 0.5, 0.25, 1.0]) + _f32s([0.0, 1.0, 0.0, 1.0]),
	])
	cases.append([
		TAG_PACKED_BYTE,
		[PackedByteArray([1, 2]), PackedByteArray([3])],
		_prefix(2, BinaryWriter.LENGTH_U32) + [1, 2] +
			_prefix(1, BinaryWriter.LENGTH_U32) + [3],
	])
	cases.append([
		TAG_PACKED_INT32,
		[PackedInt32Array([1, -2])],
		_prefix(2, BinaryWriter.LENGTH_U32) +
			Array(PackedInt32Array([1, -2]).to_byte_array()),
	])
	cases.append([
		TAG_PACKED_INT64,
		[PackedInt64Array([1, -2])],
		_prefix(2, BinaryWriter.LENGTH_U32) +
			Array(PackedInt64Array([1, -2]).to_byte_array()),
	])
	cases.append([
		TAG_PACKED_FLOAT32,
		[PackedFloat32Array([1.5, -2.5])],
		_prefix(2, BinaryWriter.LENGTH_U32) +
			Array(PackedFloat32Array([1.5, -2.5]).to_byte_array()),
	])
	cases.append([
		TAG_PACKED_FLOAT64,
		[PackedFloat64Array([1.5, -2.5])],
		_prefix(2, BinaryWriter.LENGTH_U32) +
			Array(PackedFloat64Array([1.5, -2.5]).to_byte_array()),
	])
	cases.append([
		TAG_PACKED_STRING,
		[PackedStringArray(["a", "bc"])],
		_prefix(2, BinaryWriter.LENGTH_U32) +
			_string_payload(["a", "bc"], BinaryWriter.LENGTH_U32),
	])
	cases.append([
		TAG_PACKED_VECTOR2,
		[PackedVector2Array([Vector2(1.5, -2.5)])],
		_prefix(1, BinaryWriter.LENGTH_U32) +
			Array(PackedVector2Array([Vector2(1.5, -2.5)]).to_byte_array()),
	])
	cases.append([
		TAG_PACKED_VECTOR3,
		[PackedVector3Array([Vector3(1.0, 2.0, 3.0)])],
		_prefix(1, BinaryWriter.LENGTH_U32) +
			Array(PackedVector3Array([Vector3(1.0, 2.0, 3.0)]).to_byte_array()),
	])
	cases.append([
		TAG_PACKED_COLOR,
		[PackedColorArray([Color(1.0, 0.5, 0.25, 1.0)])],
		_prefix(1, BinaryWriter.LENGTH_U32) +
			Array(PackedColorArray([Color(1.0, 0.5, 0.25, 1.0)]).to_byte_array()),
	])
	cases.append([
		TAG_PACKED_VECTOR4,
		[PackedVector4Array([Vector4(1.0, 2.0, 3.0, 4.0)])],
		_prefix(1, BinaryWriter.LENGTH_U32) +
			Array(PackedVector4Array([Vector4(1.0, 2.0, 3.0, 4.0)]).to_byte_array()),
	])
	cases.append([
		TAG_ARRAY,
		[[1, 2], [3]],
		_prefix(2, BinaryWriter.LENGTH_U32) + [_homogeneous_tag(TAG_INT)] + _i64([1, 2]) +
			_prefix(1, BinaryWriter.LENGTH_U32) + [_homogeneous_tag(TAG_INT)] + _i64([3]),
	])
	assert_eq(cases.size(), 31)
	for case in cases:
		var typed = Array(case[1], case[0], &"", null)
		assert_true(typed.is_typed(), "builtin %d is typed" % case[0])
		assert_eq(typed.get_typed_builtin(), case[0])
		var expected := _bytes([_typed_head(typed.size(), case[0]), case[2]])
		var writer = memory_writer(1024)
		writer.write_array(typed, BinaryWriter.LENGTH_U32)
		assert_no_error(writer, "builtin %d" % case[0])
		assert_eq(writer.get_total_bytes(), expected.size(), "builtin %d size" % case[0])
		assert_bytes_eq(finalize(writer), expected, "builtin %d bytes" % case[0])

func test_typed_array_of_typed_and_mixed_inner_arrays() -> void:
	var inner_ints: Array[int] = [1, 2]
	var inner_strings: Array[String] = ["a"]
	var inner_mixed: Array = [1, "x"]
	var outer: Array[Array] = [inner_ints, inner_strings, inner_mixed]
	assert_true(outer.is_typed())
	assert_eq(outer.get_typed_builtin(), TAG_ARRAY)
	var expected := _bytes([
		_typed_head(3, TAG_ARRAY),
		_prefix(2, BinaryWriter.LENGTH_U32), [_typed_tag(TAG_INT)], _i64([1, 2]),
		_prefix(1, BinaryWriter.LENGTH_U32), [_typed_tag(TAG_STRING)],
			_string_payload(["a"], BinaryWriter.LENGTH_U32),
		_prefix(2, BinaryWriter.LENGTH_U32), [ARRAY_UNKNOWN_TYPE],
			[TAG_INT] + _le(1, 8),
			[TAG_STRING] + _prefix(1, BinaryWriter.LENGTH_U32) + _utf8("x"),
	])
	var writer = memory_writer(1024)
	writer.write_array(outer, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

	var typed_only: Array[Array] = [inner_ints, inner_ints]
	var typed_expected := _bytes([
		_typed_head(2, TAG_ARRAY),
		_prefix(2, BinaryWriter.LENGTH_U32), [_typed_tag(TAG_INT)], _i64([1, 2]),
		_prefix(2, BinaryWriter.LENGTH_U32), [_typed_tag(TAG_INT)], _i64([1, 2]),
	])
	var typed_writer = memory_writer(1024)
	typed_writer.write_array(typed_only, BinaryWriter.LENGTH_U32)
	assert_no_error(typed_writer)
	assert_bytes_eq(finalize(typed_writer), typed_expected)



# deep and empty typed nesting
func test_nesting_depth_five_and_twenty() -> void:
	for depth in [5, 20]:
		var value: Variant = 1
		for level in depth:
			value = [value]
		var parts: Array = []
		for level in depth - 1:
			parts.append(_prefix(1, BinaryWriter.LENGTH_U32))
			parts.append([_homogeneous_tag(TAG_ARRAY)])
		parts.append(_prefix(1, BinaryWriter.LENGTH_U32))
		parts.append([_homogeneous_tag(TAG_INT)])
		parts.append(_i64([1]))
		var expected := _bytes(parts)
		var writer = memory_writer(4096)
		writer.write_array(value, BinaryWriter.LENGTH_U32)
		assert_no_error(writer, "depth %d" % depth)
		var data := finalize(writer)
		assert_eq(data.size(), depth * 5 + 8, "depth %d size" % depth)
		assert_eq(data.size(), expected.size())
		assert_bytes_eq(data, expected, "depth %d bytes" % depth)

	# the variant form adds the array tag and uses the U64 count prefix
	var deep: Variant = 1
	for level in 20:
		deep = [deep]
	var variant_expected: Array = [TAG_ARRAY]
	for level in 19:
		variant_expected.append_array(_prefix(1, BinaryWriter.LENGTH_U64))
		variant_expected.append(_homogeneous_tag(TAG_ARRAY))
	variant_expected.append_array(_prefix(1, BinaryWriter.LENGTH_U64))
	variant_expected.append(_homogeneous_tag(TAG_INT))
	variant_expected.append_array(_i64([1]))
	var variant_writer = memory_writer(4096)
	variant_writer.write_variant(deep)
	assert_no_error(variant_writer)
	var variant_data := finalize(variant_writer)
	assert_eq(variant_data.size(), 189)
	assert_bytes_eq(variant_data, variant_expected)

func test_array_of_31_empty_typed_arrays() -> void:
	var builtins := [
		TAG_BOOL, TAG_INT, TAG_FLOAT, TAG_STRING,
		TAG_VECTOR2, TAG_VECTOR2I, TAG_RECT2, TAG_RECT2I,
		TAG_VECTOR3, TAG_VECTOR3I, TAG_TRANSFORM2D, TAG_VECTOR4,
		TAG_VECTOR4I, TAG_PLANE, TAG_QUATERNION, TAG_AABB,
		TAG_BASIS, TAG_TRANSFORM3D, TAG_PROJECTION, TAG_COLOR,
		TAG_PACKED_BYTE, TAG_PACKED_INT32, TAG_PACKED_INT64,
		TAG_PACKED_FLOAT32, TAG_PACKED_FLOAT64, TAG_PACKED_STRING,
		TAG_PACKED_VECTOR2, TAG_PACKED_VECTOR3, TAG_PACKED_COLOR,
		TAG_PACKED_VECTOR4, TAG_ARRAY,
	]
	assert_eq(builtins.size(), 31)
	var values: Array = []
	var payload: Array = []
	for builtin in builtins:
		var empty = Array([], builtin, &"", null)
		assert_true(empty.is_typed(), "builtin %d is typed" % builtin)
		assert_eq(empty.get_typed_builtin(), builtin)
		values.append(empty)
		payload.append_array(_prefix(0, BinaryWriter.LENGTH_U32))
		payload.append(_typed_tag(builtin))
	var expected := _bytes([
		_prefix(31, BinaryWriter.LENGTH_U32),
		[_homogeneous_tag(TAG_ARRAY)],
		payload,
	])
	var writer = memory_writer(4096)
	writer.write_array(values, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	var data := finalize(writer)
	assert_eq(data.size(), 160)
	assert_eq(data.size(), expected.size())
	assert_eq(data[4], _homogeneous_tag(TAG_ARRAY))
	assert_bytes_eq(data, expected)



# nested propagation
func test_nested_three_level_format_and_length_propagation() -> void:
	# truncation applies to int geometry components at every level
	var int_value: Variant = Vector2i(300, -2)
	for level in 3:
		int_value = [int_value]
	var int_expected := _bytes([
		_prefix(1, BinaryWriter.LENGTH_U16), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U16), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U16), [_homogeneous_tag(TAG_VECTOR2I)],
		[0x2C, 0xFE],
	])
	var int_writer = memory_writer(1024)
	int_writer.write_array(int_value, BinaryWriter.LENGTH_U16, BinaryWriter.U8)
	assert_no_error(int_writer)
	assert_bytes_eq(finalize(int_writer), int_expected)

	# explicit f64 changes float component widths inside nested arrays
	var float_value: Variant = Vector2(1.5, -2.5)
	for level in 3:
		float_value = [float_value]
	var float_expected := _bytes([
		_prefix(1, BinaryWriter.LENGTH_U8), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U8), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U8), [_homogeneous_tag(TAG_VECTOR2)],
		_f64(1.5), _f64(-2.5),
	])
	var float_writer = memory_writer(1024)
	float_writer.write_array(float_value, BinaryWriter.LENGTH_U8, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_no_error(float_writer)
	assert_bytes_eq(finalize(float_writer), float_expected)

	# string inner prefixes use the propagated length kind at depth 3
	var string_value: Variant = "é"
	for level in 3:
		string_value = [string_value]
	var string_expected := _bytes([
		_prefix(1, BinaryWriter.LENGTH_U16), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U16), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U16), [_homogeneous_tag(TAG_STRING)],
		_prefix(2, BinaryWriter.LENGTH_U16), _utf8("é"),
	])
	var string_writer = memory_writer(1024)
	string_writer.write_array(string_value, BinaryWriter.LENGTH_U16)
	assert_no_error(string_writer)
	assert_bytes_eq(finalize(string_writer), string_expected)

	# packed inner count prefixes use the propagated length kind too
	var packed_value: Variant = PackedInt64Array([1, -2])
	for level in 3:
		packed_value = [packed_value]
	var packed_expected := _bytes([
		_prefix(1, BinaryWriter.LENGTH_U8), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U8), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U8), [_homogeneous_tag(TAG_PACKED_INT64)],
		_prefix(2, BinaryWriter.LENGTH_U8),
		Array(PackedInt64Array([1, -2]).to_byte_array()),
	])
	var packed_writer = memory_writer(1024)
	packed_writer.write_array(packed_value, BinaryWriter.LENGTH_U8)
	assert_no_error(packed_writer)
	assert_bytes_eq(finalize(packed_writer), packed_expected)

func test_nested_three_level_big_endian_propagation() -> void:
	var value: Variant = Vector2(1.5, -2.5)
	for level in 3:
		value = [value]
	var expected := _bytes([
		_prefix(1, BinaryWriter.LENGTH_U16, true), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U16, true), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U16, true), [_homogeneous_tag(TAG_VECTOR2)],
		_be_float(1.5), _be_float(-2.5),
	])
	var writer = BinaryWriter.create_to_memory(1024, BinaryWriter.BIG)
	writer.write_array(value, BinaryWriter.LENGTH_U16)
	assert_no_error(writer)
	assert_bytes_eq(finalize(writer), expected)

	var string_value: Variant = "ab"
	for level in 3:
		string_value = [string_value]
	var string_expected := _bytes([
		_prefix(1, BinaryWriter.LENGTH_U16, true), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U16, true), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U16, true), [_homogeneous_tag(TAG_STRING)],
		_prefix(2, BinaryWriter.LENGTH_U16, true), _utf8("ab"),
	])
	var string_writer = BinaryWriter.create_to_memory(1024, BinaryWriter.BIG)
	string_writer.write_array(string_value, BinaryWriter.LENGTH_U16)
	assert_no_error(string_writer)
	assert_bytes_eq(finalize(string_writer), string_expected)

	# packed payloads stay raw host order, only prefixes swap
	var packed_value: Variant = PackedByteArray([1, 2])
	for level in 3:
		packed_value = [packed_value]
	var packed_expected := _bytes([
		_prefix(1, BinaryWriter.LENGTH_U16, true), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U16, true), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U16, true), [_homogeneous_tag(TAG_PACKED_BYTE)],
		_prefix(2, BinaryWriter.LENGTH_U16, true), [1, 2],
	])
	var packed_writer = BinaryWriter.create_to_memory(1024, BinaryWriter.BIG)
	packed_writer.write_array(packed_value, BinaryWriter.LENGTH_U16)
	assert_no_error(packed_writer)
	assert_bytes_eq(finalize(packed_writer), packed_expected)



# nested errors
func test_nested_error_partial_bytes_at_depth_three() -> void:
	var value: Variant = [[[StringName("x")]]]
	var writer = memory_writer(1024)
	writer.write_array(value, BinaryWriter.LENGTH_U32)
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	var expected := _bytes([
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

	var deeper: Variant = [[[[StringName("x")]]]]
	var deeper_writer = memory_writer(1024)
	deeper_writer.write_array(deeper, BinaryWriter.LENGTH_U32)
	assert_error(deeper_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	var deeper_expected := _bytes([
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
	])
	assert_eq(deeper_writer.get_total_bytes(), deeper_expected.size())
	assert_bytes_eq(finalize(deeper_writer), deeper_expected)

	var mixed: Variant = [1, [2, [StringName("x")]]]
	var mixed_writer = memory_writer(1024)
	mixed_writer.write_array(mixed, BinaryWriter.LENGTH_U32)
	assert_error(mixed_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	var mixed_expected := _bytes([
		_prefix(2, BinaryWriter.LENGTH_U32), [ARRAY_UNKNOWN_TYPE],
		[TAG_INT] + _le(1, 8),
		[TAG_ARRAY],
		_prefix(2, BinaryWriter.LENGTH_U32), [ARRAY_UNKNOWN_TYPE],
		[TAG_INT] + _le(2, 8),
		[TAG_ARRAY],
	])
	assert_eq(mixed_writer.get_total_bytes(), mixed_expected.size())
	assert_bytes_eq(finalize(mixed_writer), mixed_expected)

	var total := mixed_writer.get_total_bytes()
	mixed_writer.write_array([1], BinaryWriter.LENGTH_U32)
	mixed_writer.write_u8(0xFF)
	assert_error(mixed_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(mixed_writer.get_total_bytes(), total)



# nested packed, color and geometry elements
func test_nested_arrays_with_packed_color_geometry() -> void:
	var value: Array = [
		[PackedByteArray([1, 2])],
		[Color(1.0, 0.5, 0.25, 1.0)],
		[Vector2(1.5, -2.5)],
		[Vector3i(1, -2, 3)],
	]
	var expected := _bytes([
		_prefix(4, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_PACKED_BYTE)],
			_prefix(2, BinaryWriter.LENGTH_U32), [1, 2],
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_COLOR)],
			_f32s([1.0, 0.5, 0.25, 1.0]),
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_VECTOR2)],
			_default_floats([1.5, -2.5]),
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_VECTOR3I)],
			_le(1, 8), _le(-2, 8), _le(3, 8),
	])
	var writer = memory_writer(4096)
	writer.write_array(value, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

	var deep: Array = [
		[[PackedInt64Array([-2])]],
		[[Color(0.0, 1.0, 0.0, 1.0)]],
	]
	var deep_expected := _bytes([
		_prefix(2, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
			_prefix(1, BinaryWriter.LENGTH_U32),
				[_homogeneous_tag(TAG_PACKED_INT64)],
				_prefix(1, BinaryWriter.LENGTH_U32),
				Array(PackedInt64Array([-2]).to_byte_array()),
		_prefix(1, BinaryWriter.LENGTH_U32), [_homogeneous_tag(TAG_ARRAY)],
			_prefix(1, BinaryWriter.LENGTH_U32),
				[_homogeneous_tag(TAG_COLOR)],
				_f32s([0.0, 1.0, 0.0, 1.0]),
	])
	var deep_writer = memory_writer(4096)
	deep_writer.write_array(deep, BinaryWriter.LENGTH_U32)
	assert_no_error(deep_writer)
	assert_eq(deep_writer.get_total_bytes(), deep_expected.size())
	assert_bytes_eq(finalize(deep_writer), deep_expected)
