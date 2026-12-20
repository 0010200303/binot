extends "res://tests/framework.gd"

class OneValue:
	var v

class PlainValues:
	var small: int
	var signed32: int
	var ratio: float
	var text: String
	var flag: bool
	var variant_value
	var array_value
	var vec: Vector3
	var color: Color
	var packed_ints: PackedInt32Array
	var packed_vecs: PackedVector3Array

class BaseValues extends BinaryBase:
	static var _schema: ObjectSchema

	static func _binot_schema() -> ObjectSchema:
		if _schema == null:
			_schema = ObjectSchema.new()
			_schema.add_field("a", ObjectSchema.U8)
			_schema.add_field("vec", ObjectSchema.VECTOR3)
			_schema.add_field("text", ObjectSchema.STRING)
		return _schema

func _write_object(object, schema) -> PackedByteArray:
	var writer = memory_writer(1024)
	writer.write_object(object, schema)
	assert_no_error(writer)
	return finalize(writer)

func _read_object(bytes: PackedByteArray, schema):
	var reader = BinaryReader.create_to_memory(bytes)
	var object = reader.read_object(schema)
	return [reader, object]

func _plain_schema() -> ObjectSchema:
	var schema := ObjectSchema.new()
	schema.add_field("small", ObjectSchema.U8)
	schema.add_field("signed32", ObjectSchema.I32)
	schema.add_field("ratio", ObjectSchema.F64)
	schema.add_field("text", ObjectSchema.STRING, {"length_kind": BinaryWriter.LENGTH_U8})
	schema.add_field("flag", ObjectSchema.BOOL)
	schema.add_field("variant_value", ObjectSchema.VARIANT, {
		"length_kind": BinaryWriter.LENGTH_U16,
		"int_format": BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE,
		"float_format": BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF,
	})
	schema.add_field("array_value", ObjectSchema.ARRAY, {"allow_homogeneous": false})
	schema.add_field("vec", ObjectSchema.VECTOR3)
	schema.add_field("color", ObjectSchema.COLOR)
	schema.add_field("packed_ints", ObjectSchema.PACKED_INT32_ARRAY)
	schema.add_field("packed_vecs", ObjectSchema.PACKED_VECTOR3_ARRAY)
	schema.set_object_script(PlainValues)
	return schema

func _plain_value() -> PlainValues:
	var value := PlainValues.new()
	value.small = 200
	value.signed32 = -123456
	value.ratio = 1.5
	value.text = "hé"
	value.flag = true
	value.variant_value = [1, "a"]
	value.array_value = [1, "x"]
	value.vec = Vector3(1.5, -2.5, 3.5)
	value.color = Color(0.25, 0.5, 0.75, 1.0)
	value.packed_ints = PackedInt32Array([1, -2, 3])
	value.packed_vecs = PackedVector3Array([Vector3(1, 2, 3), Vector3(4, 5, 6)])
	return value

func test_reader_object_schema_roundtrip() -> void:
	var schema := _plain_schema()
	var source := _plain_value()
	var bytes := _write_object(source, schema)

	var result = _read_object(bytes, schema)
	var reader = result[0]
	var target = result[1]
	assert_true(target is PlainValues)
	assert_no_error(reader)
	assert_true(reader.is_eof())
	assert_eq(target.small, source.small)
	assert_eq(target.signed32, source.signed32)
	assert_almost_eq(target.ratio, source.ratio)
	assert_eq(target.text, source.text)
	assert_eq(target.flag, source.flag)
	assert_eq(target.variant_value, source.variant_value)
	assert_eq(target.array_value, source.array_value)
	assert_eq(target.vec, source.vec)
	assert_eq(target.color, source.color)
	assert_eq(target.packed_ints, source.packed_ints)
	assert_eq(target.packed_vecs, source.packed_vecs)

func test_reader_binary_base_roundtrip() -> void:
	var source := BaseValues.new()
	source.set_field("a", 7)
	source.set_field("vec", Vector3(1.5, -2.5, 3.5))
	source.set_field("text", "hero")
	var writer = memory_writer(1024)
	writer.write_object(source, ObjectSchema.new())
	assert_no_error(writer)
	var bytes := finalize(writer)

	var reader = BinaryReader.create_to_memory(bytes)
	var target = reader.read_object(source.get_schema())
	assert_true(target is BaseValues)
	assert_no_error(reader)
	assert_true(reader.is_eof())
	assert_eq(target.get_field("a"), 7)
	assert_eq(target.get_field("vec"), Vector3(1.5, -2.5, 3.5))
	assert_eq(target.get_field("text"), "hero")

func test_reader_read_many_objects() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("v", ObjectSchema.U8)
	schema.set_object_script(OneValue)
	var source_a := OneValue.new()
	source_a.v = 5
	var source_b := OneValue.new()
	source_b.v = 9
	var writer = memory_writer(64)
	writer.write_objects([source_a, source_b], schema)
	assert_no_error(writer)
	var bytes := finalize(writer)

	var reader = BinaryReader.create_to_memory(bytes)
	var targets = reader.read_objects(schema, 2)
	assert_no_error(reader)
	assert_true(reader.is_eof())
	assert_eq(targets.size(), 2)
	assert_true(targets[0] is OneValue)
	assert_true(targets[1] is OneValue)
	assert_eq(targets[0].v, 5)
	assert_eq(targets[1].v, 9)

func test_reader_read_many_binary_base_objects() -> void:
	var first := BaseValues.new()
	first.set_field("a", 1)
	first.set_field("vec", Vector3(1, 2, 3))
	first.set_field("text", "a")
	var second := BaseValues.new()
	second.set_field("a", 2)
	second.set_field("vec", Vector3(4, 5, 6))
	second.set_field("text", "b")
	var writer = memory_writer(1024)
	writer.write_objects([first, second], ObjectSchema.new())
	assert_no_error(writer)
	var bytes := finalize(writer)

	var reader = BinaryReader.create_to_memory(bytes)
	var targets = reader.read_objects(first.get_schema(), 2)
	assert_no_error(reader)
	assert_eq(targets.size(), 2)
	var target_first = targets[0]
	var target_second = targets[1]
	assert_true(target_first is BaseValues)
	assert_true(target_second is BaseValues)
	assert_eq(target_first.get_field("a"), 1)
	assert_eq(target_first.get_field("vec"), Vector3(1, 2, 3))
	assert_eq(target_first.get_field("text"), "a")
	assert_eq(target_second.get_field("a"), 2)
	assert_eq(target_second.get_field("vec"), Vector3(4, 5, 6))
	assert_eq(target_second.get_field("text"), "b")

func test_reader_schema_null_and_unknown_kind() -> void:
	var reader = BinaryReader.create_to_memory(PackedByteArray())
	assert_is_null(reader.read_object(null))
	assert_eq(reader.get_error(), BinaryReader.SCHEMA_IS_NULL)

	var many_reader = BinaryReader.create_to_memory(PackedByteArray())
	assert_eq(many_reader.read_objects(null, 1), [])
	assert_eq(many_reader.get_error(), BinaryReader.SCHEMA_IS_NULL)

	var empty_schema := ObjectSchema.new()
	var null_script_reader = BinaryReader.create_to_memory(PackedByteArray())
	assert_is_null(null_script_reader.read_object(empty_schema))
	assert_eq(null_script_reader.get_error(), BinaryReader.SCRIPT_IS_NULL)

	var null_object_reader = BinaryReader.create_to_memory(PackedByteArray())
	null_object_reader.read_object_into(null, empty_schema)
	assert_eq(null_object_reader.get_error(), BinaryReader.OBJECT_IS_NULL)

	var schema := ObjectSchema.new()
	schema.add_field("v", ObjectSchema.UNKNOWN)
	schema.set_object_script(OneValue)
	var unknown_reader = BinaryReader.create_to_memory(PackedByteArray())
	var unknown_target = unknown_reader.read_object(schema)
	assert_true(unknown_target is OneValue)
	assert_eq(unknown_reader.get_error(), BinaryReader.SCHEMA_UNKNOWN_FIELD_KIND)

func test_reader_object_truncated_read_error() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("v", ObjectSchema.U32)
	schema.set_object_script(OneValue)
	var value := OneValue.new()
	value.v = 42
	var bytes := _write_object(value, schema)
	var reader = BinaryReader.create_to_memory(bytes.slice(0, 2))
	var target = reader.read_object(schema)
	assert_true(target is OneValue)
	assert_eq(reader.get_error(), BinaryReader.UNEXPECTED_END)

func test_reader_object_explicit_script_override() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("v", ObjectSchema.U8)
	var writer = memory_writer(64)
	var source := OneValue.new()
	source.v = 7
	writer.write_object(source, schema)
	assert_no_error(writer)
	var reader = BinaryReader.create_to_memory(finalize(writer))
	var target = reader.read_object(schema, OneValue)
	assert_no_error(reader)
	assert_true(target is OneValue)
	assert_eq(target.v, 7)

func test_reader_read_into_and_read_many_into() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("v", ObjectSchema.U8)
	schema.set_object_script(OneValue)
	var source_a := OneValue.new()
	source_a.v = 5
	var source_b := OneValue.new()
	source_b.v = 9
	var writer = memory_writer(64)
	writer.write_objects([source_a, source_b], schema)
	assert_no_error(writer)
	var bytes := finalize(writer)

	var target_a := OneValue.new()
	var target_b := OneValue.new()
	var reader = BinaryReader.create_to_memory(bytes)
	reader.read_objects_into([target_a, target_b], schema)
	assert_no_error(reader)
	assert_eq(target_a.v, 5)
	assert_eq(target_b.v, 9)

	var single_writer = memory_writer(64)
	single_writer.write_object(source_a, schema)
	assert_no_error(single_writer)
	var target := OneValue.new()
	var single_reader = BinaryReader.create_to_memory(finalize(single_writer))
	single_reader.read_object_into(target, schema)
	assert_no_error(single_reader)
	assert_eq(target.v, 5)

func test_reader_read_many_into_null_object_error() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("v", ObjectSchema.U8)
	var source_a := OneValue.new()
	source_a.v = 5
	var writer = memory_writer(64)
	writer.write_objects([source_a], schema)
	assert_no_error(writer)
	var bytes := finalize(writer)

	var target := OneValue.new()
	var reader = BinaryReader.create_to_memory(bytes)
	reader.read_objects_into([target, null], schema)
	assert_eq(reader.get_error(), BinaryReader.OBJECT_IS_NULL)
	assert_eq(target.v, 5)

	var non_object_reader = BinaryReader.create_to_memory(bytes)
	var other := OneValue.new()
	non_object_reader.read_objects_into([other, 42], schema)
	assert_eq(non_object_reader.get_error(), BinaryReader.INVALID_OBJECT)
	assert_eq(other.v, 5)

func test_reader_read_into_native_classes() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("resource_local_to_scene", ObjectSchema.BOOL)
	var source := Resource.new()
	source.resource_local_to_scene = true
	var writer = memory_writer(64)
	writer.write_object(source, schema)
	assert_no_error(writer)
	var bytes := finalize(writer)

	var target := Resource.new()
	var reader = BinaryReader.create_to_memory(bytes)
	reader.read_object_into(target, schema)
	assert_no_error(reader)
	assert_true(target.resource_local_to_scene)

	var target_a := Resource.new()
	var target_b := Resource.new()
	var many_source := Resource.new()
	many_source.resource_local_to_scene = true
	var many_writer = memory_writer(64)
	many_writer.write_objects([many_source, many_source], schema)
	assert_no_error(many_writer)
	var many_reader = BinaryReader.create_to_memory(finalize(many_writer))
	many_reader.read_objects_into([target_a, target_b], schema)
	assert_no_error(many_reader)
	assert_true(target_a.resource_local_to_scene)
	assert_true(target_b.resource_local_to_scene)

func test_reader_object_error_constants() -> void:
	assert_eq(BinaryReader.SCHEMA_IS_NULL, 20)
	assert_eq(BinaryReader.SCHEMA_UNKNOWN_FIELD_KIND, 21)
	assert_eq(BinaryReader.SCRIPT_IS_NULL, 28)
	assert_eq(BinaryReader.SCRIPT_INSTANTIATION_FAILED, 29)
	assert_eq(BinaryReader.OBJECT_IS_NULL, 22)
	assert_eq(BinaryReader.INVALID_OBJECT, 23)
