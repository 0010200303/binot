extends "res://tests/framework.gd"

const K_I8 := 0
const K_U8 := 1
const K_I16 := 2
const K_U16 := 3
const K_I32 := 4
const K_U32 := 5
const K_I64 := 6
const K_U64 := 7
const K_F32 := 8
const K_F64 := 9
const K_STRING := 10
const K_VECTOR3 := 15
const K_PACKED_INT32 := 30
const K_UNKNOWN := 39


class Player extends BinaryBase:
	func _init() -> void:
		add_field("id", K_U64)
		add_field("position", K_VECTOR3)
		add_field("name", K_STRING)


func _direct(callable: Callable) -> PackedByteArray:
	var writer = memory_writer(1024)
	callable.call(writer)
	return finalize(writer)

func _base_bytes(base: BinaryBase, buffer_size: int = 1024, endian: int = 0) -> PackedByteArray:
	var writer = memory_writer(buffer_size, endian)
	writer.write(base, ObjectSchema.new())
	return finalize(writer)


func test_class_registered_and_empty_base_writes_nothing() -> void:
	assert_true(ClassDB.class_exists("BinaryBase"))
	assert_true(ClassDB.can_instantiate("BinaryBase"))
	var base := BinaryBase.new()
	assert_eq(base.get_field_count(), 0)
	var writer = memory_writer(64)
	writer.write(base, ObjectSchema.new())
	writer.close()
	assert_eq(writer.get_sink().get_data(), PackedByteArray())
	assert_no_error(writer)

func test_add_field_tracks_count_and_duplicates() -> void:
	var base := BinaryBase.new()
	base.add_field("a", K_U8)
	base.add_field("b", K_I32, {"truncate": true})
	base.add_field("a", K_STRING)
	assert_eq(base.get_field_count(), 3)

func test_field_storage_roundtrip_and_missing_fields() -> void:
	var base := BinaryBase.new()
	base.add_field("int", K_I64)
	base.add_field("float", K_F64)
	base.add_field("text", K_STRING)
	base.add_field("vector", K_VECTOR3)
	base.add_field("packed", K_PACKED_INT32)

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
	var base := BinaryBase.new()
	base.add_field("v", K_U8)
	base.add_field("v", K_U8)
	base.set_field("v", 1)
	base.set_field("v", 2)
	assert_eq(base.get_field("v"), 2)
	base.set_field("v", 300)
	assert_eq(base.get_field("v"), 300, "storage does not range check")

func test_write_serializes_fields_in_order() -> void:
	var base := BinaryBase.new()
	base.add_field("a", K_U8)
	base.add_field("b", K_I32)
	base.add_field("c", K_STRING)
	base.set_field("a", 7)
	base.set_field("b", -9)
	base.set_field("c", "xy")
	assert_bytes_eq(
		_base_bytes(base),
		_direct(func(w): w.write_u8(7); w.write_i32(-9); w.write_string_utf8("xy", BinaryWriter.LENGTH_U64))
	)

func test_write_honours_field_options() -> void:
	var base := BinaryBase.new()
	base.add_field("small", K_U8, {"truncate": true})
	base.add_field("as_u8", K_U32, {"int_format": BinaryWriter.LENGTH_U8})
	base.add_field("text", K_STRING, {"length_kind": BinaryWriter.LENGTH_U8})
	base.set_field("small", 300)
	base.set_field("as_u8", 12)
	base.set_field("text", "a")
	assert_bytes_eq(
		_base_bytes(base),
		_direct(func(w): w.write_int(300, true, BinaryWriter.LENGTH_U8); w.write_int(12, false, BinaryWriter.LENGTH_U8); w.write_string_utf8("a", BinaryWriter.LENGTH_U8))
	)

func test_write_into_zero_and_tiny_buffers() -> void:
	var base := BinaryBase.new()
	base.add_field("a", K_U8)
	base.add_field("b", K_STRING)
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

func test_unknown_kind_reports_schema_error() -> void:
	var base := BinaryBase.new()
	base.add_field("ok", K_U8)
	base.add_field("bad", K_UNKNOWN)
	base.add_field("after", K_U8)
	base.set_field("ok", 1)
	base.set_field("bad", 2)
	base.set_field("after", 3)
	var writer = memory_writer(64)
	writer.write(base, ObjectSchema.new())
	var bytes := finalize(writer)
	assert_eq(writer.get_error(), BinaryWriter.SCHEMA_UNKNOWN_FIELD_KIND)
	assert_bytes_eq(bytes, _direct(func(w): w.write_u8(1)))

func test_writer_errors_are_sticky() -> void:
	var base := BinaryBase.new()
	base.add_field("small", K_U8)
	base.add_field("after", K_U8)
	base.set_field("small", 300)
	base.set_field("after", 1)
	var writer = memory_writer(64)
	writer.write(base, ObjectSchema.new())
	assert_eq(writer.get_error(), BinaryWriter.OUT_OF_RANGE_U8)
	assert_bytes_eq(finalize(writer), [])

func test_big_endian_base_write() -> void:
	var base := BinaryBase.new()
	base.add_field("a", K_U16)
	base.add_field("s", K_STRING, {"length_kind": BinaryWriter.LENGTH_U16})
	base.set_field("a", 0x1234)
	base.set_field("s", "ab")
	var writer = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	writer.write(base, ObjectSchema.new())
	var bytes := finalize(writer)
	assert_no_error(writer)
	var expected = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	expected.write_u16(0x1234)
	expected.write_string_utf8("ab", BinaryWriter.LENGTH_U16)
	assert_bytes_eq(bytes, finalize(expected))


func test_writer_write_uses_binary_base_fast_path() -> void:
	var base := BinaryBase.new()
	base.add_field("x", K_U8)
	base.set_field("x", 7)
	# the schema is not consulted for a BinaryBase object
	var foreign_schema := ObjectSchema.new()
	foreign_schema.add_field("other", K_I32)
	assert_bytes_eq(
		_base_bytes(base),
		_direct(func(w): w.write_u8(7))
	)

func test_write_many_with_binary_base_objects() -> void:
	var first := BinaryBase.new()
	first.add_field("x", K_U8)
	first.set_field("x", 1)
	var second := BinaryBase.new()
	second.add_field("x", K_U8)
	second.set_field("x", 2)
	var writer = memory_writer(64)
	writer.write_many([first, second], ObjectSchema.new())
	var bytes := finalize(writer)
	assert_no_error(writer)
	assert_bytes_eq(bytes, _direct(func(w): w.write_u8(1); w.write_u8(2)))

func test_null_schema_is_rejected_for_binary_base() -> void:
	var base := BinaryBase.new()
	base.add_field("x", K_U8)
	base.set_field("x", 1)
	var writer = memory_writer(64)
	writer.write(base, null)
	assert_eq(writer.get_error(), BinaryWriter.SCHEMA_IS_NULL)
	assert_bytes_eq(finalize(writer), [])



func test_dot_property_access_routes_to_fields() -> void:
	var base := BinaryBase.new()
	base.add_field("id", K_U8)
	base.add_field("name", K_STRING)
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
