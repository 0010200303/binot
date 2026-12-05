extends "res://tests/framework.gd"

const HOMOGENEOUS_MASK := 0x40
const ARRAY_UNKNOWN_TYPE := 39

const FLOAT_METHODS := [
	"vector2", "vector3", "vector4", "rect2", "basis",
	"transform2d", "transform3d", "plane", "quaternion", "aabb", "projection",
]
const INT_METHODS := ["vector2i", "vector3i", "vector4i", "rect2i"]



# helpers
func _bytes(parts: Array) -> PackedByteArray:
	var out := PackedByteArray()
	for part in parts:
		out.append_array(PackedByteArray(part))
	return out

func _f32(value: float) -> Array:
	return Array(PackedFloat32Array([value]).to_byte_array())

func _f64(value: float) -> Array:
	return Array(PackedFloat64Array([value]).to_byte_array())

func _float_bytes(value: float, float_format: int) -> Array:
	if float_format <= (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF):
		return _f32(value)
	return _f64(value)

func _le(value: int, width: int) -> Array:
	var out: Array = []
	for i in width:
		out.append((value >> (8 * i)) & 0xFF)
	return out

func _be(value: int, width: int) -> Array:
	var out := _le(value, width)
	out.reverse()
	return out

func _float_components(method: String) -> Array:
	match method:
		"vector2": return [1.5, -2.5]
		"vector3": return [1.5, -2.5, 3.5]
		"vector4": return [1.5, -2.5, 3.5, -4.5]
		"rect2": return [1.5, -2.5, 3.5, -4.5]
		"basis": return [1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5, 8.5, 9.5]
		"transform2d": return [1.5, 2.5, 3.5, 4.5, 5.5, 6.5]
		"transform3d": return [1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5, 8.5, 9.5, 10.5, 11.5, 12.5]
		"plane": return [1.5, 2.5, 3.5, 4.5]
		"quaternion": return [1.5, 2.5, 3.5, 4.5]
		"aabb": return [1.5, 2.5, 3.5, 4.5, 5.5, 6.5]
		"projection": return [
			1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5, 8.5, 9.5, 10.5, 11.5, 12.5,
			13.5, 14.5, 15.5, 16.5,
		]
	return []

func _basis_from_rows(rows: Array) -> Basis:
	return Basis(
		Vector3(rows[0], rows[3], rows[6]),
		Vector3(rows[1], rows[4], rows[7]),
		Vector3(rows[2], rows[5], rows[8])
	)

func _float_object(method: String) -> Variant:
	var c := _float_components(method)
	match method:
		"vector2": return Vector2(c[0], c[1])
		"vector3": return Vector3(c[0], c[1], c[2])
		"vector4": return Vector4(c[0], c[1], c[2], c[3])
		"rect2": return Rect2(c[0], c[1], c[2], c[3])
		"basis": return _basis_from_rows(c)
		"transform2d": return Transform2D(
			Vector2(c[0], c[1]), Vector2(c[2], c[3]), Vector2(c[4], c[5])
		)
		"transform3d": return Transform3D(_basis_from_rows(c.slice(0, 9)), Vector3(c[9], c[10], c[11]))
		"plane": return Plane(Vector3(c[0], c[1], c[2]), c[3])
		"quaternion": return Quaternion(c[0], c[1], c[2], c[3])
		"aabb": return AABB(Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[5]))
		"projection": return Projection(
			Vector4(c[0], c[1], c[2], c[3]),
			Vector4(c[4], c[5], c[6], c[7]),
			Vector4(c[8], c[9], c[10], c[11]),
			Vector4(c[12], c[13], c[14], c[15])
		)
	return null

func _int_components(method: String) -> Array:
	match method:
		"vector2i": return [1, -2]
		"vector3i": return [1, -2, 3]
		"vector4i": return [1, -2, 3, -4]
		"rect2i": return [1, 2, 3, 4]
	return []

func _int_object(method: String) -> Variant:
	var c := _int_components(method)
	match method:
		"vector2i": return Vector2i(c[0], c[1])
		"vector3i": return Vector3i(c[0], c[1], c[2])
		"vector4i": return Vector4i(c[0], c[1], c[2], c[3])
		"rect2i": return Rect2i(c[0], c[1], c[2], c[3])
	return null

func _write_float(writer, method: String, float_format: int) -> void:
	var value = _float_object(method)
	match method:
		"vector2": writer.write_vector2(value, float_format)
		"vector3": writer.write_vector3(value, float_format)
		"vector4": writer.write_vector4(value, float_format)
		"rect2": writer.write_rect2(value, float_format)
		"basis": writer.write_basis(value, float_format)
		"transform2d": writer.write_transform2d(value, float_format)
		"transform3d": writer.write_transform3d(value, float_format)
		"plane": writer.write_plane(value, float_format)
		"quaternion": writer.write_quaternion(value, float_format)
		"aabb": writer.write_aabb(value, float_format)
		"projection": writer.write_projection(value, float_format)
		_: fail("unknown float method %s" % method)

func _write_float_default(writer, method: String) -> void:
	var value = _float_object(method)
	match method:
		"vector2": writer.write_vector2(value)
		"vector3": writer.write_vector3(value)
		"vector4": writer.write_vector4(value)
		"rect2": writer.write_rect2(value)
		"basis": writer.write_basis(value)
		"transform2d": writer.write_transform2d(value)
		"transform3d": writer.write_transform3d(value)
		"plane": writer.write_plane(value)
		"quaternion": writer.write_quaternion(value)
		"aabb": writer.write_aabb(value)
		"projection": writer.write_projection(value)
		_: fail("unknown float method %s" % method)

func _write_int(writer, method: String, truncate: bool, int_format: int) -> void:
	var value = _int_object(method)
	match method:
		"vector2i": writer.write_vector2i(value, int_format_with_truncate(int_format, truncate))
		"vector3i": writer.write_vector3i(value, int_format_with_truncate(int_format, truncate))
		"vector4i": writer.write_vector4i(value, int_format_with_truncate(int_format, truncate))
		"rect2i": writer.write_rect2i(value, int_format_with_truncate(int_format, truncate))
		_: fail("unknown int method %s" % method)

func _write_int_default(writer, method: String) -> void:
	var value = _int_object(method)
	match method:
		"vector2i": writer.write_vector2i(value)
		"vector3i": writer.write_vector3i(value)
		"vector4i": writer.write_vector4i(value)
		"rect2i": writer.write_rect2i(value)
		_: fail("unknown int method %s" % method)

func _float_payload(method: String, float_format: int) -> Array:
	var parts: Array = []
	for value in _float_components(method):
		parts.append_array(_float_bytes(value, float_format))
	return parts

func _int_payload(method: String, width: int) -> Array:
	var parts: Array = []
	for value in _int_components(method):
		parts.append_array(_le(value, width))
	return parts



# defaults
func test_default_formats_are_f32_and_i64() -> void:
	assert_eq(BinaryWriter.DEFAULT_FLOAT_FORMAT, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_eq(BinaryWriter.DEFAULT_INT_FORMAT, BinaryWriter.I64)
	assert_true(default_float_is_f32())
	assert_eq(default_float_width(), 4)

func test_float_methods_default_bytes() -> void:
	for method in FLOAT_METHODS:
		var writer = memory_writer(256)
		_write_float_default(writer, method)
		assert_no_error(writer, "method %s" % method)
		var expected_parts: Array = []
		for value in _float_components(method):
			expected_parts.append_array(_default_float(value))
		var expected := _bytes([expected_parts])
		assert_bytes_eq(finalize(writer), expected, "default bytes %s" % method)
		assert_eq(writer.get_total_bytes(), expected.size(), "default width %s" % method)
		assert_eq(
			expected.size(),
			_float_components(method).size() * default_float_width(),
			"component count %s" % method
		)

		var explicit = memory_writer(256)
		_write_float(explicit, method, BinaryWriter.DEFAULT_FLOAT_FORMAT)
		assert_no_error(explicit)
		assert_bytes_eq(
			finalize(explicit), expected,
			"explicit DEFAULT_FLOAT_FORMAT matches omitted %s" % method
		)

func test_int_methods_default_bytes() -> void:
	for method in INT_METHODS:
		var writer = memory_writer(256)
		_write_int_default(writer, method)
		assert_no_error(writer, "method %s" % method)
		var expected := _bytes([_int_payload(method, 8)])
		assert_bytes_eq(finalize(writer), expected, "default bytes %s" % method)
		assert_eq(writer.get_total_bytes(), expected.size(), "default width %s" % method)

		var explicit = memory_writer(256)
		_write_int(explicit, method, false, BinaryWriter.DEFAULT_INT_FORMAT)
		assert_no_error(explicit)
		assert_bytes_eq(
			finalize(explicit), expected,
			"explicit DEFAULT_INT_FORMAT matches omitted %s" % method
		)



# explicit formats
func test_float_methods_f64_explicit() -> void:
	for method in FLOAT_METHODS:
		var writer = memory_writer(256)
		_write_float(writer, method, (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
		assert_no_error(writer, "method %s" % method)
		var expected := _bytes([_float_payload(method, (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))])
		assert_bytes_eq(finalize(writer), expected, "f64 bytes %s" % method)
		assert_eq(
			writer.get_total_bytes(),
			_float_components(method).size() * 8,
			"f64 width %s" % method
		)

func test_basis_constructor_columns_are_written_as_rows() -> void:
	var basis := _basis_from_rows(_float_components("basis"))
	assert_eq(basis.x, Vector3(1.5, 4.5, 7.5))
	assert_eq(basis.y, Vector3(2.5, 5.5, 8.5))
	assert_eq(basis.z, Vector3(3.5, 6.5, 9.5))
	assert_eq(Vector3(basis.x.x, basis.y.x, basis.z.x), Vector3(1.5, 2.5, 3.5))
	assert_eq(Vector3(basis.x.y, basis.y.y, basis.z.y), Vector3(4.5, 5.5, 6.5))
	assert_eq(Vector3(basis.x.z, basis.y.z, basis.z.z), Vector3(7.5, 8.5, 9.5))
	var writer = memory_writer(256)
	writer.write_basis(basis, (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([_float_payload("basis", (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))])
	)

func test_int_methods_formats() -> void:
	var signed_formats := {
		(BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE): 1, (BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE): 2,
		(BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE): 4, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE): 8,
	}
	for method in INT_METHODS:
		for int_format in signed_formats:
			var writer = memory_writer(256)
			_write_int(writer, method, false, int_format)
			assert_no_error(writer, "%s format %d" % [method, int_format])
			var expected := _bytes([_int_payload(method, signed_formats[int_format])])
			assert_bytes_eq(finalize(writer), expected, "%s format %d" % [method, int_format])

	var positive := [1, 2, 3, 4]
	var unsigned_formats := {
		BinaryWriter.LENGTH_U8: 1, BinaryWriter.LENGTH_U16: 2,
		BinaryWriter.LENGTH_U32: 4, BinaryWriter.LENGTH_U64: 8,
	}
	for method in INT_METHODS:
		for int_format in unsigned_formats:
			var writer = memory_writer(256)
			var values: Array = positive.slice(0, _int_components(method).size())
			match method:
				"vector2i": writer.write_vector2i(Vector2i(values[0], values[1]), (int_format) | BinaryWriter.INT_NO_TRUNCATE)
				"vector3i": writer.write_vector3i(Vector3i(values[0], values[1], values[2]), (int_format) | BinaryWriter.INT_NO_TRUNCATE)
				"vector4i": writer.write_vector4i(Vector4i(values[0], values[1], values[2], values[3]), (int_format) | BinaryWriter.INT_NO_TRUNCATE)
				"rect2i": writer.write_rect2i(Rect2i(values[0], values[1], values[2], values[3]), (int_format) | BinaryWriter.INT_NO_TRUNCATE)
			assert_no_error(writer, "%s uformat %d" % [method, int_format])
			var expected := PackedByteArray()
			for value in values:
				expected.append_array(PackedByteArray(_le(value, unsigned_formats[int_format])))
			assert_bytes_eq(finalize(writer), expected, "%s uformat %d" % [method, int_format])

func test_int_methods_truncate() -> void:
	var truncated := {
		BinaryWriter.I8: 1, BinaryWriter.U8: 1,
	}
	var values := [300, -129, 511, -300]
	for method in INT_METHODS:
		for int_format in truncated:
			var writer = memory_writer(256)
			var c := _int_components(method)
			var low: Array = []
			for i in c.size():
				low.append(values[i % values.size()])
			match method:
				"vector2i": writer.write_vector2i(Vector2i(low[0], low[1]), int_format)
				"vector3i": writer.write_vector3i(Vector3i(low[0], low[1], low[2]), int_format)
				"vector4i": writer.write_vector4i(Vector4i(low[0], low[1], low[2], low[3]), int_format)
				"rect2i": writer.write_rect2i(Rect2i(low[0], low[1], low[2], low[3]), int_format)
			assert_no_error(writer, "%s truncate format %d" % [method, int_format])
			var expected := PackedByteArray()
			for value in low:
				expected.append_array(PackedByteArray(_le(value, 1)))
			assert_bytes_eq(finalize(writer), expected, "%s truncate format %d" % [method, int_format])



# endianness
func test_float_methods_big_endian_f64() -> void:
	for method in FLOAT_METHODS:
		var writer = BinaryWriter.create_to_memory(256, BinaryWriter.BIG)
		_write_float(writer, method, (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
		assert_no_error(writer, "method %s" % method)
		var expected := PackedByteArray()
		for value in _float_components(method):
			var component := _f64(value)
			component.reverse()
			expected.append_array(PackedByteArray(component))
		assert_bytes_eq(finalize(writer), expected, "big endian %s" % method)

func test_float_methods_big_endian_default() -> void:
	for method in FLOAT_METHODS:
		var writer = BinaryWriter.create_to_memory(256, BinaryWriter.BIG)
		_write_float_default(writer, method)
		assert_no_error(writer, "method %s" % method)
		var expected := PackedByteArray()
		for value in _float_components(method):
			var component := _default_float(value)
			component.reverse()
			expected.append_array(PackedByteArray(component))
		assert_bytes_eq(finalize(writer), expected, "big endian default %s" % method)

func test_int_methods_big_endian() -> void:
	for method in INT_METHODS:
		var writer = BinaryWriter.create_to_memory(256, BinaryWriter.BIG)
		_write_int_default(writer, method)
		assert_no_error(writer, "method %s" % method)
		var expected := PackedByteArray()
		for value in _int_components(method):
			expected.append_array(PackedByteArray(_be(value, 8)))
		assert_bytes_eq(finalize(writer), expected, "big endian %s" % method)

func test_native_endian_matches_little() -> void:
	var cases := [
		["vector3", (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)],
		["basis", (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)],
		["transform3d", BinaryWriter.DEFAULT_FLOAT_FORMAT],
		["projection", (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)],
	]
	for case in cases:
		var native = BinaryWriter.create_to_memory(256, BinaryWriter.NATIVE)
		var little = BinaryWriter.create_to_memory(256, BinaryWriter.LITTLE)
		_write_float(native, case[0], case[1])
		_write_float(little, case[0], case[1])
		assert_no_error(native)
		assert_no_error(little)
		assert_bytes_eq(finalize(native), finalize(little), "native %s" % case[0])

	var int_native = BinaryWriter.create_to_memory(256, BinaryWriter.NATIVE)
	var int_little = BinaryWriter.create_to_memory(256, BinaryWriter.LITTLE)
	int_native.write_vector3i(Vector3i(1, -2, 3))
	int_little.write_vector3i(Vector3i(1, -2, 3))
	assert_bytes_eq(finalize(int_native), finalize(int_little))
	assert_eq(finalize(int_native).size(), 24)



# component errors
func test_float_component_errors_partial() -> void:
	var nan_vector = memory_writer(128)
	nan_vector.write_vector2(Vector2(1.0, NAN))
	assert_error(nan_vector, default_float_nan_error())
	var expected_nan := _bytes([_default_float(1.0)])
	assert_eq(nan_vector.get_total_bytes(), expected_nan.size())
	assert_bytes_eq(finalize(nan_vector), expected_nan)

	var inf_vector = memory_writer(128)
	inf_vector.write_vector3(Vector3(1.0, INF, 0.0))
	assert_error(inf_vector, default_float_inf_error())
	var expected_inf := _bytes([_default_float(1.0)])
	assert_bytes_eq(finalize(inf_vector), expected_inf)

	var f64_vector = memory_writer(128)
	f64_vector.write_vector4(Vector4(1.0, 2.0, NAN, 4.0), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(f64_vector, BinaryWriter.F64_NAN)
	var expected_f64 := _bytes([_f64(1.0), _f64(2.0)])
	assert_bytes_eq(finalize(f64_vector), expected_f64)

	var plane_writer = memory_writer(128)
	plane_writer.write_plane(Plane(Vector3(1.0, 2.0, NAN), 4.5), (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(plane_writer, BinaryWriter.F32_NAN)
	assert_bytes_eq(finalize(plane_writer), _bytes([_f32(1.0), _f32(2.0)]))

	var transform = memory_writer(128)
	transform.write_transform2d(
		Transform2D(Vector2(1.0, 2.0), Vector2(3.0, 4.0), Vector2(5.0, NAN)),
		(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)
	)
	assert_error(transform, BinaryWriter.F32_NAN)
	assert_bytes_eq(
		finalize(transform),
		_bytes([_f32(1.0), _f32(2.0), _f32(3.0), _f32(4.0), _f32(5.0)])
	)

	var projection = memory_writer(128)
	projection.write_projection(
		Projection(
			Vector4(1.0, 2.0, 3.0, 4.0),
			Vector4(5.0, 6.0, 7.0, 8.0),
			Vector4(9.0, 10.0, 11.0, 12.0),
			Vector4(13.0, 14.0, 15.0, NAN)
		),
		(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)
	)
	assert_error(projection, BinaryWriter.F32_NAN)
	var expected_projection := PackedByteArray()
	for value in [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0]:
		expected_projection.append_array(PackedByteArray(_f32(value)))
	assert_bytes_eq(finalize(projection), expected_projection)
	assert_eq(projection.get_total_bytes(), 60)

func test_int_component_errors_partial() -> void:
	var vector = memory_writer(128)
	vector.write_vector2i(Vector2i(1, 300), (BinaryWriter.LENGTH_U8) | BinaryWriter.INT_NO_TRUNCATE)
	assert_error(vector, BinaryWriter.OUT_OF_RANGE_U8)
	assert_bytes_eq(finalize(vector), [0x01])

	var rect = memory_writer(128)
	rect.write_rect2i(Rect2i(1, 2, 300, 4), ((BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_error(rect, BinaryWriter.OUT_OF_RANGE_I8)
	assert_bytes_eq(finalize(rect), [0x01, 0x02])

func test_oversized_double_becomes_f32_inf() -> void:
	var writer = memory_writer(128)
	writer.write_vector2(Vector2(1e39, 0.0))
	assert_error(writer, default_float_inf_error())
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])

	var explicit = memory_writer(128)
	explicit.write_vector2(Vector2(1e39, 0.0), (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(explicit, BinaryWriter.F32_INF)
	assert_eq(explicit.get_total_bytes(), 0)

	var allowed = memory_writer(128)
	allowed.write_vector2(Vector2(1e39, 0.0), (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN))
	assert_no_error(allowed)
	assert_bytes_eq(finalize(allowed), _bytes([_f32(INF), _f32(0.0)]))

func test_inf_and_nan_variants() -> void:
	var inf_writer = memory_writer(128)
	inf_writer.write_vector2(Vector2(INF, -INF), (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN))
	assert_no_error(inf_writer)
	assert_bytes_eq(finalize(inf_writer), _bytes([_f32(INF), _f32(-INF)]))

	var nan_writer = memory_writer(128)
	nan_writer.write_vector2(Vector2(NAN, INF), BinaryWriter.F32)
	assert_no_error(nan_writer)
	assert_bytes_eq(finalize(nan_writer), _bytes([_f32(NAN), _f32(INF)]))

	var rejected = memory_writer(128)
	rejected.write_vector2(Vector2(1.0, NAN), (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN))
	assert_error(rejected, BinaryWriter.F32_NAN)
	assert_bytes_eq(finalize(rejected), _bytes([_f32(1.0)]))



# invalid formats
func test_invalid_float_formats_all_methods() -> void:
	for float_format in [8, 14, 255, -1]:
		for method in FLOAT_METHODS:
			var writer = memory_writer(128)
			_write_float(writer, method, float_format)
			assert_error(
				writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT,
				"%s format %d" % [method, float_format]
			)
			assert_eq(writer.get_total_bytes(), 0)
			assert_bytes_eq(finalize(writer), [])

	# format validation wins over a component payload error
	var nan_value = memory_writer(128)
	nan_value.write_vector2(Vector2(NAN, NAN), 14)
	assert_error(nan_value, BinaryWriter.UNKNOWN_FLOAT_FORMAT)
	assert_eq(nan_value.get_total_bytes(), 0)

func test_invalid_int_formats_all_methods() -> void:
	for int_format in [16, 17, 255, -1]:
		for method in INT_METHODS:
			var writer = memory_writer(128)
			_write_int(writer, method, false, int_format)
			assert_error(
				writer, BinaryWriter.UNKNOWN_INT_FORMAT,
				"%s format %d" % [method, int_format]
			)
			assert_eq(writer.get_total_bytes(), 0)
			assert_bytes_eq(finalize(writer), [])



# consistency
func test_vector2_matches_variant_and_array() -> void:
	var value := Vector2(1.5, -2.5)
	var direct = memory_writer(128)
	direct.write_vector2(value, (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	var variant = memory_writer(128)
	variant.write_variant(value, BinaryWriter.LENGTH_U32, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	var array = memory_writer(128)
	array.write_array([value], BinaryWriter.LENGTH_U32, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_no_error(direct)
	assert_no_error(variant)
	assert_no_error(array)
	var direct_bytes := finalize(direct)
	var variant_bytes := finalize(variant)
	var array_bytes := finalize(array)
	assert_eq(variant_bytes[0], TYPE_VECTOR2)
	assert_bytes_eq(variant_bytes.slice(1), direct_bytes)

	# homogeneous untyped array: one masked tag then untagged payload
	assert_eq(array_bytes[4], TYPE_VECTOR2 | HOMOGENEOUS_MASK)
	assert_bytes_eq(array_bytes.slice(5), direct_bytes)

	# opt-out keeps the per-element tag layout
	var legacy = memory_writer(128)
	legacy.write_array([value], BinaryWriter.LENGTH_U32, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), false)
	assert_no_error(legacy)
	var legacy_bytes := finalize(legacy)
	assert_eq(legacy_bytes[4], ARRAY_UNKNOWN_TYPE)
	assert_bytes_eq(legacy_bytes.slice(5), variant_bytes)
	assert_bytes_eq(legacy_bytes.slice(6), direct_bytes)
	assert_eq(legacy_bytes.size(), array_bytes.size() + 1)

	var explicit_homogeneous = memory_writer(128)
	explicit_homogeneous.write_array([value], BinaryWriter.LENGTH_U32, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), true)
	assert_no_error(explicit_homogeneous)
	assert_bytes_eq(finalize(explicit_homogeneous), array_bytes)

func test_vector2i_matches_variant_and_array() -> void:
	var value := Vector2i(1, 300)
	var direct = memory_writer(128)
	direct.write_vector2i(value, BinaryWriter.LENGTH_U8)
	var variant = memory_writer(128)
	variant.write_variant(value, BinaryWriter.LENGTH_U32, BinaryWriter.LENGTH_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT)
	var array = memory_writer(128)
	array.write_array([value], BinaryWriter.LENGTH_U32, BinaryWriter.LENGTH_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT)
	assert_no_error(direct)
	assert_no_error(variant)
	assert_no_error(array)
	var direct_bytes := finalize(direct)
	var variant_bytes := finalize(variant)
	var array_bytes := finalize(array)
	assert_eq(variant_bytes[0], TYPE_VECTOR2I)
	assert_bytes_eq(variant_bytes.slice(1), direct_bytes)

	assert_eq(array_bytes[4], TYPE_VECTOR2I | HOMOGENEOUS_MASK)
	assert_bytes_eq(array_bytes.slice(5), direct_bytes)

	var legacy = memory_writer(128)
	legacy.write_array([value], BinaryWriter.LENGTH_U32, BinaryWriter.LENGTH_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT, false)
	assert_no_error(legacy)
	var legacy_bytes := finalize(legacy)
	assert_eq(legacy_bytes[4], ARRAY_UNKNOWN_TYPE)
	assert_bytes_eq(legacy_bytes.slice(5), variant_bytes)
	assert_bytes_eq(legacy_bytes.slice(6), direct_bytes)
	assert_eq(legacy_bytes.size(), array_bytes.size() + 1)

	var explicit_homogeneous = memory_writer(128)
	explicit_homogeneous.write_array([value], BinaryWriter.LENGTH_U32, BinaryWriter.LENGTH_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT, true)
	assert_no_error(explicit_homogeneous)
	assert_bytes_eq(finalize(explicit_homogeneous), array_bytes)

func test_basis_matches_variant_and_array() -> void:
	var value := _basis_from_rows(_float_components("basis"))
	var direct = memory_writer(256)
	direct.write_basis(value, (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	var variant = memory_writer(256)
	variant.write_variant(value, BinaryWriter.LENGTH_U32, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	var array = memory_writer(256)
	array.write_array([value], BinaryWriter.LENGTH_U32, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_no_error(direct)
	assert_no_error(variant)
	assert_no_error(array)
	var direct_bytes := finalize(direct)
	var variant_bytes := finalize(variant)
	var array_bytes := finalize(array)
	assert_eq(variant_bytes[0], TYPE_BASIS)
	assert_bytes_eq(variant_bytes.slice(1), direct_bytes)
	assert_eq(array_bytes[4], TYPE_BASIS | HOMOGENEOUS_MASK)
	assert_bytes_eq(array_bytes.slice(5), direct_bytes)

func test_projection_is_max_math_type_and_color_is_supported() -> void:
	# projection is still the highest numeric math type
	assert_eq(TYPE_PROJECTION, 19)
	assert_eq(TYPE_COLOR, TYPE_PROJECTION + 1)

	var value = _float_object("projection")
	var direct = memory_writer(256)
	direct.write_projection(value)
	var variant = memory_writer(256)
	variant.write_variant(value)
	var array = memory_writer(256)
	array.write_array([value])
	assert_no_error(direct)
	assert_no_error(variant)
	assert_no_error(array)
	var direct_bytes := finalize(direct)
	var variant_bytes := finalize(variant)
	var array_bytes := finalize(array)
	assert_eq(variant_bytes[0], TYPE_PROJECTION)
	assert_bytes_eq(variant_bytes.slice(1), direct_bytes)
	assert_eq(array_bytes[4], TYPE_PROJECTION | HOMOGENEOUS_MASK)
	assert_bytes_eq(array_bytes.slice(5), direct_bytes)

	# color is supported now: tag 20 then four raw f32 components
	var color := Color(0.25, 0.5, 0.75, 1.0)
	var color_variant = memory_writer(128)
	color_variant.write_variant(color)
	assert_no_error(color_variant)
	var color_bytes := finalize(color_variant)
	assert_eq(color_bytes[0], TYPE_COLOR)
	assert_bytes_eq(
		color_bytes.slice(1),
		_bytes([_f32(0.25), _f32(0.5), _f32(0.75), _f32(1.0)])
	)

	# a homogeneous color array carries one masked tag and an untagged payload
	var color_array = memory_writer(128)
	color_array.write_array([color])
	assert_no_error(color_array)
	var color_array_bytes := finalize(color_array)
	assert_eq(color_array_bytes[4], TYPE_COLOR | HOMOGENEOUS_MASK)
	assert_bytes_eq(color_array_bytes.slice(5), color_bytes.slice(1))

	# true unsupported types still fail before writing anything
	assert_eq(TYPE_STRING_NAME, TYPE_COLOR + 1)
	for unsupported in [StringName("x"), NodePath("a/b"), {"k": 1}]:
		var unsupported_variant = memory_writer(128)
		unsupported_variant.write_variant(unsupported)
		assert_error(unsupported_variant, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
		assert_eq(unsupported_variant.get_total_bytes(), 0)
		assert_bytes_eq(finalize(unsupported_variant), [])

	var unsupported_array = memory_writer(128)
	unsupported_array.write_array([1, StringName("x")])
	assert_error(unsupported_array, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(unsupported_array.get_total_bytes(), 0)
	assert_bytes_eq(finalize(unsupported_array), [])



# buffering
func test_projection_tiny_buffer_accounting() -> void:
	var tiny = memory_writer(1)
	tiny.write_projection(_float_object("projection"))
	assert_no_error(tiny)
	var reference = memory_writer(1024)
	reference.write_projection(_float_object("projection"))
	var expected := finalize(reference)
	assert_eq(expected.size(), 16 * default_float_width())
	assert_eq(tiny.get_total_bytes(), expected.size())
	assert_eq(tiny.get_bytes_written(), expected.size())
	assert_eq(tiny.get_bytes_pending(), 0)
	assert_bytes_eq(finalize(tiny), expected)

	var zero = memory_writer(0)
	zero.write_basis(_float_object("basis"))
	assert_no_error(zero)
	var zero_reference = memory_writer(1024)
	zero_reference.write_basis(_float_object("basis"))
	assert_bytes_eq(finalize(zero), finalize(zero_reference))

func test_geometry_pending_flush() -> void:
	var writer = memory_writer(1024)
	writer.write_basis(_float_object("basis"), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_no_error(writer)
	var expected := _bytes([_float_payload("basis", (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))])
	assert_eq(writer.get_bytes_pending(), 72)
	assert_eq(writer.get_bytes_written(), 0)
	writer.flush()
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 72)
	assert_bytes_eq(writer.get_sink().get_data(), expected)

func test_geometry_error_is_sticky() -> void:
	var writer = memory_writer(1024)
	writer.write_vector2(Vector2(1.0, NAN))
	assert_error(writer, default_float_nan_error())
	var expected := _bytes([_default_float(1.0)])
	assert_eq(writer.get_total_bytes(), expected.size())

	writer.write_vector3(Vector3(1.0, 2.0, 3.0))
	writer.write_vector2i(Vector2i(1, 2))
	writer.write_quaternion(Quaternion(1.0, 2.0, 3.0, 4.0))
	assert_error(writer, default_float_nan_error())
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)
