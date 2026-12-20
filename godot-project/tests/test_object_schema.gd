extends "res://tests/framework.gd"

# ObjectSchema field kind ids (matches ObjectSchema::FieldKind order)


class OneValue:
	var v


class NamedValues:
	var ok
	var bad
	var after
	var a
	var s
	var small


func _direct(callable: Callable, endian: int = 0) -> PackedByteArray:
	var writer = memory_writer(1024, endian)
	callable.call(writer)
	return finalize(writer)

func _schema_value(schema: ObjectSchema, value, endian: int = 0) -> PackedByteArray:
	var object := OneValue.new()
	object.v = value
	var writer = memory_writer(1024, endian)
	writer.write_object(object, schema)
	return finalize(writer)

func _schema_object_bytes(schema: ObjectSchema, object, endian: int = 0) -> PackedByteArray:
	var writer = memory_writer(1024, endian)
	writer.write_object(object, schema)
	return finalize(writer)


func test_class_is_concrete_and_empty_schema_writes_nothing() -> void:
	assert_true(ClassDB.class_exists("ObjectSchema"))
	assert_true(ClassDB.can_instantiate("ObjectSchema"))
	var schema := ObjectSchema.new()
	assert_eq(schema.get_field_count(), 0)
	var object := OneValue.new()
	object.v = 1
	assert_bytes_eq(_schema_value(schema, 1), PackedByteArray())

func test_add_field_increments_count_and_keeps_duplicates() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("a", ObjectSchema.I8)
	schema.add_field("b", ObjectSchema.U8)
	schema.add_field("a", ObjectSchema.I16)
	assert_eq(schema.get_field_count(), 3)

func test_integer_kind_mapping_and_default_formats() -> void:
	var cases := [
		[ObjectSchema.I8, -7, func(w): w.write_i8(-7)],
		[ObjectSchema.U8, 7, func(w): w.write_u8(7)],
		[ObjectSchema.I16, -7, func(w): w.write_i16(-7)],
		[ObjectSchema.U16, 7, func(w): w.write_u16(7)],
		[ObjectSchema.I32, -7, func(w): w.write_i32(-7)],
		[ObjectSchema.U32, 7, func(w): w.write_u32(7)],
		[ObjectSchema.I64, -7, func(w): w.write_i64(-7)],
		[ObjectSchema.U64, 7, func(w): w.write_u64(7)],
	]
	for case in cases:
		var schema := ObjectSchema.new()
		schema.add_field("v", case[0])
		assert_bytes_eq(
			_schema_value(schema, case[1]), _direct(case[2]),
			"integer kind %d" % case[0]
		)

func test_integer_truncate_and_int_format_options() -> void:
	var truncating := ObjectSchema.new()
	truncating.add_field("v", ObjectSchema.U8)
	assert_bytes_eq(
		_schema_value(truncating, 300),
		_direct(func(w): w.write_int(300, BinaryWriter.LENGTH_U8))
	)
	var checked := ObjectSchema.new()
	checked.add_field("v", ObjectSchema.U8, {"int_format": BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE})
	var object := OneValue.new()
	object.v = 300
	var writer = memory_writer(64)
	writer.write_object(object, checked)
	var bytes := finalize(writer)
	assert_eq(writer.get_error(), BinaryWriter.OUT_OF_RANGE_U8)
	assert_bytes_eq(bytes, [])

	var overridden := ObjectSchema.new()
	overridden.add_field("v", ObjectSchema.U32, {"int_format": BinaryWriter.LENGTH_U8})
	assert_bytes_eq(
		_schema_value(overridden, 9),
		_direct(func(w): w.write_int(9, (BinaryWriter.LENGTH_U8) | BinaryWriter.INT_NO_TRUNCATE))
	)

func test_float_kinds_and_float_format_options() -> void:
	var f32_schema := ObjectSchema.new()
	f32_schema.add_field("v", ObjectSchema.F32)
	assert_bytes_eq(
		_schema_value(f32_schema, 1.5),
		_direct(func(w): w.write_float(1.5, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)))
	)
	var f64_schema := ObjectSchema.new()
	f64_schema.add_field("v", ObjectSchema.F64)
	assert_bytes_eq(
		_schema_value(f64_schema, 1.5),
		_direct(func(w): w.write_float(1.5, (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)))
	)
	var override := ObjectSchema.new()
	override.add_field("v", ObjectSchema.F32, {"float_format": (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)})
	assert_bytes_eq(
		_schema_value(override, 1.5),
		_direct(func(w): w.write_float(1.5, (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)))
	)

func test_string_kind_and_length_options() -> void:
	var cases := [
		[BinaryWriter.LENGTH_U8, func(w): w.write_string_utf8("hé", BinaryWriter.LENGTH_U8)],
		[BinaryWriter.LENGTH_U16, func(w): w.write_string_utf8("hé", BinaryWriter.LENGTH_U16)],
		[BinaryWriter.LENGTH_U32, func(w): w.write_string_utf8("hé", BinaryWriter.LENGTH_U32)],
		[BinaryWriter.LENGTH_U64, func(w): w.write_string_utf8("hé", BinaryWriter.LENGTH_U64)],
	]
	for case in cases:
		var schema := ObjectSchema.new()
		schema.add_field("v", ObjectSchema.STRING, {"length_kind": case[0]})
		assert_bytes_eq(_schema_value(schema, "hé"), _direct(case[1]))
	var default_schema := ObjectSchema.new()
	default_schema.add_field("v", ObjectSchema.STRING)
	assert_bytes_eq(
		_schema_value(default_schema, "hé"),
		_direct(func(w): w.write_string_utf8("hé", BinaryWriter.LENGTH_U64))
	)

func test_geometry_and_color_kind_mapping() -> void:
	var cases := [
		[ObjectSchema.VECTOR2, Vector2(1.5, -2.5), func(w): w.write_vector2(Vector2(1.5, -2.5))],
		[ObjectSchema.VECTOR2I, Vector2i(1, -2), func(w): w.write_vector2i(Vector2i(1, -2))],
		[ObjectSchema.VECTOR3, Vector3(1.5, 2.5, 3.5), func(w): w.write_vector3(Vector3(1.5, 2.5, 3.5))],
		[ObjectSchema.VECTOR3I, Vector3i(1, -2, 3), func(w): w.write_vector3i(Vector3i(1, -2, 3))],
		[ObjectSchema.VECTOR4, Vector4(1.5, 2.5, 3.5, 4.5), func(w): w.write_vector4(Vector4(1.5, 2.5, 3.5, 4.5))],
		[ObjectSchema.VECTOR4I, Vector4i(1, -2, 3, -4), func(w): w.write_vector4i(Vector4i(1, -2, 3, -4))],
		[ObjectSchema.RECT2, Rect2(1.5, 2.5, 3.5, 4.5), func(w): w.write_rect2(Rect2(1.5, 2.5, 3.5, 4.5))],
		[ObjectSchema.RECT2I, Rect2i(1, 2, 3, 4), func(w): w.write_rect2i(Rect2i(1, 2, 3, 4))],
		[ObjectSchema.BASIS, Basis(), func(w): w.write_basis(Basis())],
		[ObjectSchema.TRANSFORM2D, Transform2D(), func(w): w.write_transform2d(Transform2D())],
		[ObjectSchema.TRANSFORM3D, Transform3D(), func(w): w.write_transform3d(Transform3D())],
		[ObjectSchema.PLANE, Plane(Vector3(1, 2, 3), 4), func(w): w.write_plane(Plane(Vector3(1, 2, 3), 4))],
		[ObjectSchema.QUATERNION, Quaternion(1, 2, 3, 4), func(w): w.write_quaternion(Quaternion(1, 2, 3, 4))],
		[ObjectSchema.AABB, AABB(Vector3(1, 2, 3), Vector3(4, 5, 6)), func(w): w.write_aabb(AABB(Vector3(1, 2, 3), Vector3(4, 5, 6)))],
		[ObjectSchema.PROJECTION, Projection(), func(w): w.write_projection(Projection())],
		[ObjectSchema.COLOR, Color(0.25, 0.5, 0.75, 1.0), func(w): w.write_color(Color(0.25, 0.5, 0.75, 1.0))],
	]
	for case in cases:
		var schema := ObjectSchema.new()
		schema.add_field("v", case[0])
		assert_bytes_eq(
			_schema_value(schema, case[1]), _direct(case[2]),
			"geometry kind %d" % case[0]
		)

func test_packed_kind_mapping() -> void:
	var cases := [
		[ObjectSchema.PACKED_BYTE_ARRAY, PackedByteArray([1, 2, 255]), func(w): w.write_packed_byte_array(PackedByteArray([1, 2, 255]))],
		[ObjectSchema.PACKED_INT32_ARRAY, PackedInt32Array([1, -2]), func(w): w.write_packed_int32_array(PackedInt32Array([1, -2]))],
		[ObjectSchema.PACKED_INT64_ARRAY, PackedInt64Array([1, -2]), func(w): w.write_packed_int64_array(PackedInt64Array([1, -2]))],
		[ObjectSchema.PACKED_FLOAT32_ARRAY, PackedFloat32Array([1.5, -2.5]), func(w): w.write_packed_float32_array(PackedFloat32Array([1.5, -2.5]))],
		[ObjectSchema.PACKED_FLOAT64_ARRAY, PackedFloat64Array([1.5, -2.5]), func(w): w.write_packed_float64_array(PackedFloat64Array([1.5, -2.5]))],
		[ObjectSchema.PACKED_STRING_ARRAY, PackedStringArray(["a", "é"]), func(w): w.write_packed_string_utf8_array(PackedStringArray(["a", "é"]))],
		[ObjectSchema.PACKED_VECTOR2_ARRAY, PackedVector2Array([Vector2(1, 2)]), func(w): w.write_packed_vector2_array(PackedVector2Array([Vector2(1, 2)]))],
		[ObjectSchema.PACKED_VECTOR3_ARRAY, PackedVector3Array([Vector3(1, 2, 3)]), func(w): w.write_packed_vector3_array(PackedVector3Array([Vector3(1, 2, 3)]))],
		[ObjectSchema.PACKED_VECTOR4_ARRAY, PackedVector4Array([Vector4(1, 2, 3, 4)]), func(w): w.write_packed_vector4_array(PackedVector4Array([Vector4(1, 2, 3, 4)]))],
		[ObjectSchema.PACKED_COLOR_ARRAY, PackedColorArray([Color(1, 0, 0, 1)]), func(w): w.write_packed_color_array(PackedColorArray([Color(1, 0, 0, 1)]))],
	]
	for case in cases:
		var schema := ObjectSchema.new()
		schema.add_field("v", case[0])
		assert_bytes_eq(
			_schema_value(schema, case[1]), _direct(case[2]),
			"packed kind %d" % case[0]
		)

func test_packed_length_kind_option() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("v", ObjectSchema.PACKED_BYTE_ARRAY, {"length_kind": BinaryWriter.LENGTH_U8})
	assert_bytes_eq(
		_schema_value(schema, PackedByteArray([1, 2])),
		_direct(func(w): w.write_packed_byte_array(PackedByteArray([1, 2]), BinaryWriter.LENGTH_U8))
	)

func test_variant_and_array_kinds_with_options() -> void:
	var variant_schema := ObjectSchema.new()
	variant_schema.add_field("v", ObjectSchema.VARIANT, {
		"length_kind": BinaryWriter.LENGTH_U8,
		"allow_homogeneous": false,
	})
	assert_bytes_eq(
		_schema_value(variant_schema, [1, 2]),
		_direct(func(w): w.write_variant([1, 2], BinaryWriter.LENGTH_U8, BinaryWriter.DEFAULT_INT_FORMAT, BinaryWriter.DEFAULT_FLOAT_FORMAT, false))
	)
	var array_schema := ObjectSchema.new()
	array_schema.add_field("v", ObjectSchema.ARRAY, {
		"length_kind": BinaryWriter.LENGTH_U16,
		"allow_homogeneous": false,
	})
	assert_bytes_eq(
		_schema_value(array_schema, [1, 2]),
		_direct(func(w): w.write_array([1, 2], BinaryWriter.LENGTH_U16, BinaryWriter.DEFAULT_INT_FORMAT, BinaryWriter.DEFAULT_FLOAT_FORMAT, false))
	)

func test_write_object_uses_property_names() -> void:
	var object := NamedValues.new()
	object.a = 7
	object.s = "hero"
	var schema := ObjectSchema.new()
	schema.add_field("a", ObjectSchema.I32)
	schema.add_field("s", ObjectSchema.STRING)
	assert_bytes_eq(
		_schema_object_bytes(schema, object),
		_direct(func(w): w.write_i32(7); w.write_string_utf8("hero", BinaryWriter.LENGTH_U64))
	)

func test_write_many_writes_each_object_in_order() -> void:
	var first := OneValue.new()
	first.v = 1
	var second := OneValue.new()
	second.v = 2
	var schema := ObjectSchema.new()
	schema.add_field("v", ObjectSchema.U8)
	var writer = memory_writer(64)
	writer.write_objects([first, second], schema)
	var bytes := finalize(writer)
	assert_no_error(writer)
	assert_bytes_eq(bytes, _direct(func(w): w.write_u8(1); w.write_u8(2)))

func test_write_many_errors_on_null_and_non_objects() -> void:
	var value := OneValue.new()
	value.v = 5
	var schema := ObjectSchema.new()
	schema.add_field("v", ObjectSchema.U8)

	var with_null = memory_writer(64)
	with_null.write_objects([value, null, value], schema)
	assert_error(with_null, BinaryWriter.OBJECT_IS_NULL)
	assert_bytes_eq(finalize(with_null), _direct(func(w): w.write_u8(5)))

	var with_non_object = memory_writer(64)
	with_non_object.write_objects([value, 42, value], schema)
	assert_error(with_non_object, BinaryWriter.INVALID_OBJECT)
	assert_bytes_eq(finalize(with_non_object), _direct(func(w): w.write_u8(5)))

func test_write_null_and_non_object_are_errors() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("v", ObjectSchema.U8)

	var null_writer = memory_writer(64)
	null_writer.write_object(null, schema)
	assert_error(null_writer, BinaryWriter.OBJECT_IS_NULL)

	var non_object_writer = memory_writer(64)
	non_object_writer.write_object(42, schema)
	assert_error(non_object_writer, BinaryWriter.INVALID_OBJECT)

func test_unknown_field_kind_is_an_error() -> void:
	var object := NamedValues.new()
	object.ok = 1
	object.bad = 2
	object.after = 3
	var schema := ObjectSchema.new()
	schema.add_field("ok", ObjectSchema.U8)
	schema.add_field("bad", ObjectSchema.UNKNOWN)
	schema.add_field("after", ObjectSchema.U8)
	var writer = memory_writer(64)
	writer.write_object(object, schema)
	var bytes := finalize(writer)
	assert_eq(writer.get_error(), BinaryWriter.SCHEMA_UNKNOWN_FIELD_KIND)
	assert_bytes_eq(bytes, _direct(func(w): w.write_u8(1)))

func test_null_schema_is_an_error() -> void:
	var object := OneValue.new()
	var writer = memory_writer(64)
	writer.write_object(object, null)
	assert_eq(writer.get_error(), BinaryWriter.SCHEMA_IS_NULL)
	var many_writer = memory_writer(64)
	many_writer.write_objects([object], null)
	assert_eq(many_writer.get_error(), BinaryWriter.SCHEMA_IS_NULL)

func test_writer_errors_propagate_and_stop() -> void:
	var object := NamedValues.new()
	object.small = 300
	var schema := ObjectSchema.new()
	schema.add_field("small", ObjectSchema.I8, {"int_format": BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE})
	var writer = memory_writer(64)
	writer.write_object(object, schema)
	assert_eq(writer.get_error(), BinaryWriter.OUT_OF_RANGE_I8)
	assert_bytes_eq(finalize(writer), [])

	var nan_object := OneValue.new()
	nan_object.v = NAN
	var nan_schema := ObjectSchema.new()
	nan_schema.add_field("v", ObjectSchema.F32, {"float_format": (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)})
	var nan_writer = memory_writer(64)
	nan_writer.write_object(nan_object, nan_schema)
	assert_eq(nan_writer.get_error(), BinaryWriter.F32_NAN)
	assert_bytes_eq(finalize(nan_writer), [])

func test_big_endian_writer() -> void:
	var object := NamedValues.new()
	object.a = 0x1234
	object.s = "ab"
	var schema := ObjectSchema.new()
	schema.add_field("a", ObjectSchema.U16)
	schema.add_field("s", ObjectSchema.STRING, {"length_kind": BinaryWriter.LENGTH_U16})
	assert_bytes_eq(
		_schema_object_bytes(schema, object, BinaryWriter.BIG),
		_direct(func(w): w.write_u16(0x1234); w.write_string_utf8("ab", BinaryWriter.LENGTH_U16), BinaryWriter.BIG)
	)


func test_bool_kind_writes_u8() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("v", ObjectSchema.BOOL)
	assert_bytes_eq(_schema_value(schema, true), [1])
	assert_bytes_eq(_schema_value(schema, false), [0])


func test_write_repeated_writes_object_count_times() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("v", ObjectSchema.U8)
	var object := OneValue.new()
	object.v = 7
	var writer = memory_writer(1024)
	for i in 3:
		writer.write_object(object, schema)
	assert_bytes_eq(finalize(writer), [7, 7, 7])


func test_write_many_repeated_object_fast_path() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("v", ObjectSchema.U8)
	var object := OneValue.new()
	object.v = 9
	var writer = memory_writer(1024)
	writer.write_objects([object, object, object], schema)
	assert_bytes_eq(finalize(writer), [9, 9, 9])
