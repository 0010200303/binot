extends "res://tests/framework.gd"



class Player extends BinaryBase:
	static var _schema: ObjectSchema

	static func _binot_schema() -> ObjectSchema:
		if _schema == null:
			_schema = ObjectSchema.new()
			_schema.add_field("id", ObjectSchema.U64)
			_schema.add_field("position", ObjectSchema.VECTOR3)
			_schema.add_field("name", ObjectSchema.STRING)
		return _schema


func _direct(callable: Callable) -> PackedByteArray:
	var writer = memory_writer(1024)
	callable.call(writer)
	return finalize(writer)

func _base_with(schema: ObjectSchema) -> BinaryBase:
	var base := BinaryBase.new()
	base.set_schema(schema)
	return base

func _base_bytes(base: BinaryBase, buffer_size: int = 1024, endian: int = 0) -> PackedByteArray:
	var writer = memory_writer(buffer_size, endian)
	writer.write_object(base, ObjectSchema.new())
	return finalize(writer)


func test_class_registered_and_empty_base_writes_nothing() -> void:
	assert_true(ClassDB.class_exists("BinaryBase"))
	assert_true(ClassDB.can_instantiate("BinaryBase"))
	var base := BinaryBase.new()
	assert_eq(base.get_field_count(), 0)
	var writer = memory_writer(64)
	writer.write_object(base, ObjectSchema.new())
	writer.close()
	assert_eq(writer.get_sink().get_data(), PackedByteArray())
	assert_no_error(writer)

func test_schema_fields_track_count_and_duplicates() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("a", ObjectSchema.U8)
	schema.add_field("b", ObjectSchema.I32)
	schema.add_field("a", ObjectSchema.STRING)
	var base := _base_with(schema)
	assert_eq(base.get_field_count(), 3)

func test_field_storage_roundtrip_and_missing_fields() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("int", ObjectSchema.I64)
	schema.add_field("float", ObjectSchema.F64)
	schema.add_field("text", ObjectSchema.STRING)
	schema.add_field("vector", ObjectSchema.VECTOR3)
	schema.add_field("packed", ObjectSchema.PACKED_INT32_ARRAY)
	var base := _base_with(schema)

	base.set_field("int", -42)
	base.set_field("float", 1.5)
	base.set_field("text", "hé😀")
	base.set_field("vector", Vector3(1.5, -2.5, 3.5))
	base.set_field("packed", PackedInt32Array([1, -2, 3]))

	assert_eq(base.get_field("int"), -42)
	assert_eq(base.get_field("float"), 1.5)
	assert_eq(base.get_field("text"), "hé😀")
	assert_eq(base.get_field("vector"), Vector3(1.5, -2.5, 3.5))
	assert_eq(base.get_field("packed"), PackedInt32Array([1, -2, 3]))

	assert_is_null(base.get_field("missing"))
	assert_is_null(base.get_field("Int"), "field names are case sensitive")
	var before := base.get_field_count()
	base.set_field("missing", 1)
	assert_eq(base.get_field_count(), before)
	assert_is_null(base.get_field("missing"))

func test_set_field_overwrites_and_uses_first_duplicate() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("v", ObjectSchema.U8)
	schema.add_field("v", ObjectSchema.U8)
	var base := _base_with(schema)
	base.set_field("v", 1)
	base.set_field("v", 2)
	assert_eq(base.get_field("v"), 2)
	base.set_field("v", 300)
	assert_eq(base.get_field("v"), 300, "storage does not range check")

func test_write_serializes_fields_in_order() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("a", ObjectSchema.U8)
	schema.add_field("b", ObjectSchema.I32)
	schema.add_field("c", ObjectSchema.STRING)
	var base := _base_with(schema)
	base.set_field("a", 7)
	base.set_field("b", -9)
	base.set_field("c", "xy")
	assert_bytes_eq(
		_base_bytes(base),
		_direct(func(w): w.write_u8(7); w.write_i32(-9); w.write_string_utf8("xy", BinaryWriter.LENGTH_U64))
	)

func test_write_honours_field_options() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("small", ObjectSchema.U8, {"int_format": BinaryWriter.U8})
	schema.add_field("as_u8", ObjectSchema.U32, {"int_format": BinaryWriter.LENGTH_U8})
	schema.add_field("text", ObjectSchema.STRING, {"length_kind": BinaryWriter.LENGTH_U8})
	var base := _base_with(schema)
	base.set_field("small", 300)
	base.set_field("as_u8", 12)
	base.set_field("text", "a")
	assert_bytes_eq(
		_base_bytes(base),
		_direct(func(w): w.write_int(300, BinaryWriter.LENGTH_U8); w.write_int(12, (BinaryWriter.LENGTH_U8) | BinaryWriter.INT_NO_TRUNCATE); w.write_string_utf8("a", BinaryWriter.LENGTH_U8))
	)

func test_write_into_zero_and_tiny_buffers() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("a", ObjectSchema.U8)
	schema.add_field("b", ObjectSchema.STRING)
	var base := _base_with(schema)
	base.set_field("a", 3)
	base.set_field("b", "abc")
	var expected := _direct(func(w):
		w.write_u8(3)
		w.write_string_utf8("abc", BinaryWriter.LENGTH_U64)
	)
	assert_bytes_eq(_base_bytes(base, 0), expected)
	assert_bytes_eq(_base_bytes(base, 1), expected)

func test_subclass_is_a_binary_base() -> void:
	var player := Player.new()
	player.set_field("id", 12)
	player.set_field("position", Vector3(1, 2, 3))
	player.set_field("name", "hero")
	assert_true(player is BinaryBase)
	assert_eq(player.get_field_count(), 3)
	assert_bytes_eq(
		_base_bytes(player),
		_direct(func(w): w.write_u64(12); w.write_vector3(Vector3(1, 2, 3)); w.write_string_utf8("hero", BinaryWriter.LENGTH_U64))
	)

func test_static_schema_is_shared_between_instances() -> void:
	var first := Player.new()
	var second := Player.new()
	assert_not_null(first.get_schema())
	assert_eq(first.get_schema(), second.get_schema())

func test_unknown_kind_reports_schema_error() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("ok", ObjectSchema.U8)
	schema.add_field("bad", ObjectSchema.UNKNOWN)
	schema.add_field("after", ObjectSchema.U8)
	var base := _base_with(schema)
	base.set_field("ok", 1)
	base.set_field("bad", 2)
	base.set_field("after", 3)
	var writer = memory_writer(64)
	writer.write_object(base, ObjectSchema.new())
	var bytes := finalize(writer)
	assert_eq(writer.get_error(), BinaryWriter.SCHEMA_UNKNOWN_FIELD_KIND)
	assert_bytes_eq(bytes, _direct(func(w): w.write_u8(1)))

func test_writer_errors_are_sticky() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("small", ObjectSchema.U8, {"int_format": BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE})
	schema.add_field("after", ObjectSchema.U8)
	var base := _base_with(schema)
	base.set_field("small", 300)
	base.set_field("after", 1)
	var writer = memory_writer(64)
	writer.write_object(base, ObjectSchema.new())
	assert_eq(writer.get_error(), BinaryWriter.OUT_OF_RANGE_U8)
	assert_bytes_eq(finalize(writer), [])

func test_big_endian_base_write() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("a", ObjectSchema.U16)
	schema.add_field("s", ObjectSchema.STRING, {"length_kind": BinaryWriter.LENGTH_U16})
	var base := _base_with(schema)
	base.set_field("a", 0x1234)
	base.set_field("s", "ab")
	var writer = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	writer.write_object(base, ObjectSchema.new())
	var bytes := finalize(writer)
	assert_no_error(writer)
	var expected = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	expected.write_u16(0x1234)
	expected.write_string_utf8("ab", BinaryWriter.LENGTH_U16)
	assert_bytes_eq(bytes, finalize(expected))


func test_writer_write_uses_binary_base_fast_path() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("x", ObjectSchema.U8)
	var base := _base_with(schema)
	base.set_field("x", 7)
	# the schema is not consulted for a BinaryBase object
	var foreign_schema := ObjectSchema.new()
	foreign_schema.add_field("other", ObjectSchema.I32)
	assert_bytes_eq(
		_base_bytes(base),
		_direct(func(w): w.write_u8(7))
	)

func test_write_many_with_binary_base_objects() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("x", ObjectSchema.U8)
	var first := _base_with(schema)
	first.set_field("x", 1)
	var second := _base_with(schema)
	second.set_field("x", 2)
	var writer = memory_writer(64)
	writer.write_objects([first, second], ObjectSchema.new())
	var bytes := finalize(writer)
	assert_no_error(writer)
	assert_bytes_eq(bytes, _direct(func(w): w.write_u8(1); w.write_u8(2)))

func test_null_schema_is_rejected_for_binary_base() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("x", ObjectSchema.U8)
	var base := _base_with(schema)
	base.set_field("x", 1)
	var writer = memory_writer(64)
	writer.write_object(base, null)
	assert_eq(writer.get_error(), BinaryWriter.SCHEMA_IS_NULL)
	assert_bytes_eq(finalize(writer), [])



func test_dot_property_access_routes_to_fields() -> void:
	var schema := ObjectSchema.new()
	schema.add_field("id", ObjectSchema.U8)
	schema.add_field("name", ObjectSchema.STRING)
	var base := _base_with(schema)
	base.id = 7
	base.name = "hero"
	assert_eq(base.get_field("id"), 7)
	assert_eq(base.get_field("name"), "hero")
	base.set_field("id", 9)
	assert_eq(base.id, 9)
	assert_bytes_eq(
		_base_bytes(base),
		_direct(func(w): w.write_u8(9); w.write_string_utf8("hero", BinaryWriter.LENGTH_U64))
	)
	var names: Array[String] = []
	for property in base.get_property_list():
		if property.name == "id" or property.name == "name":
			names.append(property.name)
	assert_eq(names, ["id", "name"])
