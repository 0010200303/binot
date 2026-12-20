extends "res://tests/framework.gd"

const READ_BYTES := [
	0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07,
	0x08, 0x09,
]

func _reader(data: Array = READ_BYTES, buffer_size: int = 0, endian: int = BinaryWriter.LITTLE):
	return BinaryReader.create_to_memory(PackedByteArray(data), buffer_size, endian)

func _assert_reader_error(reader, expected: int, message: String = "") -> void:
	assert_eq(reader.get_error(), expected, message)
	assert_true(reader.has_error(), message)

func test_reader_factories_and_defaults() -> void:
	var reader = _reader()
	assert_no_error(reader)
	assert_eq(reader.get_buffer_size(), 0)
	assert_eq(reader.get_position(), 0)
	assert_eq(reader.get_remaining(), READ_BYTES.size())
	assert_false(reader.is_eof())
	assert_not_null(reader.get_source())

	var addressed := BinaryReader.create_to_memory(PackedByteArray(READ_BYTES), 4)
	assert_no_error(addressed)
	assert_eq(addressed.get_buffer_size(), 4)

	var source := MemorySource.create(PackedByteArray(READ_BYTES))
	var from_source := BinaryReader.create_with_source(3, BinaryWriter.BIG, source)
	assert_no_error(from_source)
	assert_eq(from_source.get_source(), source)
	assert_eq(from_source.get_buffer_size(), 3)

func test_reader_invalid_factory_arguments() -> void:
	var bad_buffer = BinaryReader.create_to_memory(PackedByteArray([1]), -1, BinaryWriter.LITTLE)
	_assert_reader_error(bad_buffer, BinaryReader.INVALID_BUFFER_SIZE)

	var bad_endian = BinaryReader.create_to_memory(PackedByteArray([1]), 0, 99)
	_assert_reader_error(bad_endian, BinaryReader.INVALID_ENDIAN)

	var bad_source_endian = BinaryReader.create_with_source(0, 99, MemorySource.create(PackedByteArray()))
	_assert_reader_error(bad_source_endian, BinaryReader.INVALID_ENDIAN)

	var missing = BinaryReader.create_to_file("user://binot_reader_missing_ file.bin")
	_assert_reader_error(missing, BinaryReader.SOURCE_INVALID)

func test_reader_file_and_access_factories() -> void:
	var path := "user://binot_reader_factory.bin"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(PackedByteArray([0x78, 0x56, 0x34, 0x12]))
	file.close()

	var from_file = BinaryReader.create_to_file(path, 2)
	assert_no_error(from_file)
	assert_eq(from_file.read_u32(), 0x12345678)

	var access := FileAccess.open(path, FileAccess.READ)
	var from_access = BinaryReader.create(access, 2)
	assert_no_error(from_access)
	assert_eq(from_access.read_u16(), 0x5678)
	from_access.close()

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func test_reader_integer_and_bool_primitives() -> void:
	var reader = _reader([0xFF, 0xFE, 0xFF, 0x34, 0x12, 0x78, 0x56, 0x34, 0x12,
		0x08, 0x07, 0x06, 0x05, 0x04, 0x03, 0x02, 0x01,
		0x01, 0x00])
	assert_eq(reader.read_i8(), -1)
	assert_eq(reader.read_i16(), -2)
	assert_eq(reader.read_u16(), 0x1234)
	assert_eq(reader.read_u32(), 0x12345678)
	assert_eq(reader.read_i64(), 0x0102030405060708)
	assert_true(reader.read_bool())
	assert_false(reader.read_bool())
	assert_no_error(reader)
	assert_true(reader.is_eof())
	assert_eq(reader.get_remaining(), 0)

func test_reader_big_endian_primitives() -> void:
	var reader = _reader([0x12, 0x34, 0x3F, 0xC0, 0x00, 0x00, 0x3F, 0xF8, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00], 4, BinaryWriter.BIG)
	assert_eq(reader.read_u16(), 0x1234)
	assert_almost_eq(reader.read_f32(), 1.5)
	assert_almost_eq(reader.read_f64(), 1.5)
	assert_no_error(reader)

func test_reader_native_endian_matches_host() -> void:
	var little = _reader([0x78, 0x56, 0x34, 0x12], 0, BinaryWriter.LITTLE)
	assert_eq(little.read_u32(), 0x12345678)
	assert_no_error(little)

func test_reader_float_primitives() -> void:
	var reader = _reader([
		0x00, 0x00, 0xC0, 0x3F,
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF8, 0x3F,
		0x00, 0x00, 0xC0, 0x7F,
	])
	assert_almost_eq(reader.read_f32(), 1.5)
	assert_almost_eq(reader.read_f64(), 1.5)
	assert_true(is_nan(reader.read_f32()))
	assert_no_error(reader)

func test_reader_buffer_sizes_produce_same_values() -> void:
	for buffer_size in [0, 1, 2, 4, 64]:
		var reader = _reader([0x78, 0x56, 0x34, 0x12, 0xAA], buffer_size)
		assert_eq(reader.read_u16(), 0x5678, "buffer size %d" % buffer_size)
		assert_eq(reader.read_u16(), 0x1234, "buffer size %d" % buffer_size)
		assert_eq(reader.get_remaining(), 1, "buffer size %d" % buffer_size)
		assert_eq(reader.read_u8(), 0xAA, "buffer size %d" % buffer_size)
		assert_no_error(reader)
		assert_true(reader.is_eof(), "buffer size %d" % buffer_size)
		assert_eq(reader.get_remaining(), 0, "buffer size %d" % buffer_size)

func test_reader_seek_and_skip() -> void:
	var reader = _reader(READ_BYTES, 4)
	assert_eq(reader.read_u8(), 0)
	assert_eq(reader.read_u8(), 1)
	assert_true(reader.seek(7))
	assert_eq(reader.read_u8(), 7)
	assert_true(reader.skip(1))
	assert_bytes_eq(reader.read_bytes(1), [9])
	assert_eq(reader.get_position(), 10)
	assert_eq(reader.get_remaining(), 0)
	assert_true(reader.is_eof())
	assert_false(reader.seek(-1))
	assert_no_error(reader)

func test_reader_skip_works_without_seek_support() -> void:
	var peer := StreamPeerBuffer.new()
	peer.data_array = PackedByteArray(READ_BYTES)
	var source = StreamPeerSource.create(peer)
	var reader = BinaryReader.create_with_source(3, BinaryWriter.LITTLE, source)
	assert_true(reader.skip(4))
	assert_eq(reader.read_u8(), 4)
	assert_no_error(reader)

func test_reader_unexpected_end_is_sticky() -> void:
	var reader = _reader([1, 2])
	assert_eq(reader.read_u32(), 0)
	_assert_reader_error(reader, BinaryReader.UNEXPECTED_END)
	assert_eq(reader.get_position(), 2)
	assert_eq(reader.read_u8(), 0)
	_assert_reader_error(reader, BinaryReader.UNEXPECTED_END)
	assert_false(reader.is_eof())

func test_reader_read_bytes_and_empty_reads() -> void:
	var reader = _reader([1, 2, 3, 4], 2)
	assert_bytes_eq(reader.read_bytes(2), [1, 2])
	assert_bytes_eq(reader.read_bytes(2), [3, 4])
	assert_bytes_eq(reader.read_bytes(0), [])
	assert_bytes_eq(reader.read_bytes(1), [])
	_assert_reader_error(reader, BinaryReader.UNEXPECTED_END)
	assert_bytes_eq(reader.read_bytes(1), [])

func test_reader_strings() -> void:
	var reader = _reader([
		0x03, 0x68, 0xC3, 0xA9,
		0x00,
		0x02, 0x00, 0x61, 0x62,
		0x03, 0x00, 0x00, 0x00, 0x78, 0x79, 0x7A,
	], 2)
	assert_eq(reader.read_string_utf8(BinaryWriter.LENGTH_U8), "hé")
	assert_eq(reader.read_string_utf8(BinaryWriter.LENGTH_U8), "")
	assert_eq(reader.read_string_utf8(BinaryWriter.LENGTH_U16), "ab")
	assert_eq(reader.read_string_utf8(BinaryWriter.LENGTH_U32), "xyz")
	assert_no_error(reader)
	assert_true(reader.is_eof())

func test_reader_string_invalid_length_kind() -> void:
	var reader = _reader([0, 0])
	assert_eq(reader.read_string_utf8(99), "")
	_assert_reader_error(reader, BinaryReader.UNKNOWN_LENGTH_KIND)
	assert_eq(reader.read_string_utf8(BinaryWriter.LENGTH_U8), "")
	_assert_reader_error(reader, BinaryReader.UNKNOWN_LENGTH_KIND)

func test_reader_string_truncated_payload() -> void:
	var reader = _reader([5, 0x61])
	assert_eq(reader.read_string_utf8(BinaryWriter.LENGTH_U8), "")
	_assert_reader_error(reader, BinaryReader.UNEXPECTED_END)

func test_reader_invalid_source() -> void:
	var reader = _reader([1])
	reader.set_source(null)
	_assert_reader_error(reader, BinaryReader.SOURCE_INVALID)
	assert_eq(reader.read_u8(), 0)
	_assert_reader_error(reader, BinaryReader.SOURCE_INVALID)

func test_reader_source_failure_is_sticky() -> void:
	var peer := StreamPeerBuffer.new()
	peer.data_array = PackedByteArray([1, 2, 3])
	var source = StreamPeerSource.create(peer)
	var reader = BinaryReader.create_with_source(0, BinaryWriter.LITTLE, source)
	source.set_peer(null)
	assert_eq(reader.read_u8(), 0)
	_assert_reader_error(reader, BinaryReader.SOURCE_READ_FAILED)
	assert_eq(reader.read_u8(), 0)
	_assert_reader_error(reader, BinaryReader.SOURCE_READ_FAILED)

func test_reader_error_constants() -> void:
	assert_eq(BinaryReader.NONE, 0)
	assert_eq(BinaryReader.OUT_OF_RANGE_I8, 1)
	assert_eq(BinaryReader.OUT_OF_RANGE_U8, 2)
	assert_eq(BinaryReader.OUT_OF_RANGE_I16, 3)
	assert_eq(BinaryReader.OUT_OF_RANGE_U16, 4)
	assert_eq(BinaryReader.OUT_OF_RANGE_I32, 5)
	assert_eq(BinaryReader.OUT_OF_RANGE_U32, 6)
	assert_eq(BinaryReader.OUT_OF_RANGE, 7)
	assert_eq(BinaryReader.F32_NAN, 8)
	assert_eq(BinaryReader.F32_INF, 9)
	assert_eq(BinaryReader.F64_NAN, 10)
	assert_eq(BinaryReader.F64_INF, 11)
	assert_eq(BinaryReader.SINK_INVALID, 15)
	assert_eq(BinaryReader.SINK_WRITE_FAILED, 16)
	assert_eq(BinaryReader.INVALID_ENDIAN, 17)
	assert_eq(BinaryReader.INVALID_BUFFER_SIZE, 18)
	assert_eq(BinaryReader.UNSUPPORTED_VARIANT_TYPE, 19)
	assert_eq(BinaryReader.SCHEMA_IS_NULL, 20)
	assert_eq(BinaryReader.SCHEMA_UNKNOWN_FIELD_KIND, 21)
	assert_eq(BinaryReader.OBJECT_IS_NULL, 22)
	assert_eq(BinaryReader.INVALID_OBJECT, 23)
	assert_eq(BinaryReader.UNEXPECTED_END, 24)
	assert_eq(BinaryReader.SOURCE_INVALID, 25)
	assert_eq(BinaryReader.SOURCE_READ_FAILED, 26)
	assert_eq(BinaryReader.OUT_OF_MEMORY, 27)
	assert_eq(BinaryReader.SCRIPT_IS_NULL, 28)
	assert_eq(BinaryReader.SCRIPT_INSTANTIATION_FAILED, 29)
	assert_eq(BinaryReader.UNKNOWN, 255)

func test_reader_read_float_default_allows_special_values() -> void:
	var reader = _reader([0x00, 0x00, 0xC0, 0x7F, 0x00, 0x00, 0x80, 0x7F], 0)
	assert_true(is_nan(reader.read_float()))
	assert_true(is_inf(reader.read_float()))
	assert_no_error(reader)

func test_reader_read_float_f32_nan_flag() -> void:
	var nan_reader = _reader([0x00, 0x00, 0xC0, 0x7F])
	assert_eq(nan_reader.read_float(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN), 0.0)
	_assert_reader_error(nan_reader, BinaryReader.F32_NAN)

	var inf_reader = _reader([0x00, 0x00, 0x80, 0x7F])
	assert_true(is_inf(inf_reader.read_float(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN)))
	assert_no_error(inf_reader)

func test_reader_read_float_f32_inf_flag() -> void:
	var inf_reader = _reader([0x00, 0x00, 0x80, 0x7F])
	assert_eq(inf_reader.read_float(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_INF), 0.0)
	_assert_reader_error(inf_reader, BinaryReader.F32_INF)

	var nan_reader = _reader([0x00, 0x00, 0xC0, 0x7F])
	assert_true(is_nan(nan_reader.read_float(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_INF)))
	assert_no_error(nan_reader)

func test_reader_read_float_f32_both_flags() -> void:
	var nan_reader = _reader([0x00, 0x00, 0xC0, 0x7F])
	assert_eq(nan_reader.read_float(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), 0.0)
	_assert_reader_error(nan_reader, BinaryReader.F32_NAN)

	var inf_reader = _reader([0x00, 0x00, 0x80, 0x7F])
	assert_eq(inf_reader.read_float(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), 0.0)
	_assert_reader_error(inf_reader, BinaryReader.F32_INF)

func test_reader_read_float_f64_flags() -> void:
	var nan_reader = _reader([0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF8, 0x7F])
	assert_eq(nan_reader.read_float(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN), 0.0)
	_assert_reader_error(nan_reader, BinaryReader.F64_NAN)

	var inf_reader = _reader([0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x7F])
	assert_eq(inf_reader.read_float(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_INF), 0.0)
	_assert_reader_error(inf_reader, BinaryReader.F64_INF)

	var ok_reader = _reader([0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x3F])
	assert_eq(ok_reader.read_float(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF), 1.0)
	assert_no_error(ok_reader)

func test_reader_read_float_invalid_format() -> void:
	for bad_format in [-1, 8, 9, 255]:
		var reader = _reader([0x00, 0x00, 0xC0, 0x7F])
		assert_eq(reader.read_float(bad_format), 0.0, "format %d" % bad_format)
		_assert_reader_error(reader, BinaryReader.UNKNOWN_FLOAT_FORMAT, "format %d" % bad_format)
		assert_eq(reader.get_position(), 0, "invalid format must not consume bytes")

func test_reader_read_float_format_error_is_sticky() -> void:
	var reader = _reader([0x00, 0x00, 0xC0, 0x7F])
	assert_eq(reader.read_float(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN), 0.0)
	_assert_reader_error(reader, BinaryReader.F32_NAN)
	assert_eq(reader.read_float(BinaryWriter.F32), 0.0)
	_assert_reader_error(reader, BinaryReader.F32_NAN)

func test_reader_read_int_all_widths() -> void:
	assert_eq(_reader([0xFF]).read_int(BinaryWriter.I8), -1)
	assert_eq(_reader([0xFF]).read_int(BinaryWriter.U8), 255)
	assert_eq(_reader([0xFE, 0xFF]).read_int(BinaryWriter.I16), -2)
	assert_eq(_reader([0x34, 0x12]).read_int(BinaryWriter.U16), 0x1234)
	assert_eq(_reader([0x78, 0x56, 0x34, 0x12]).read_int(BinaryWriter.U32), 0x12345678)
	assert_eq(_reader([0x08, 0x07, 0x06, 0x05, 0x04, 0x03, 0x02, 0x01]).read_int(BinaryWriter.I64), 0x0102030405060708)
	assert_eq(_reader([0xFF]).read_int(BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), -1)
	assert_eq(_reader([0xFF]).read_int(BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE), 255)

func test_reader_read_int_default_is_i64() -> void:
	var reader = _reader([0x08, 0x07, 0x06, 0x05, 0x04, 0x03, 0x02, 0x01])
	assert_eq(reader.read_int(), 0x0102030405060708)
	assert_no_error(reader)
	assert_eq(reader.get_remaining(), 0)

func test_reader_read_int_invalid_format() -> void:
	for bad_format in [-1, 16, 17, 255]:
		var reader = _reader([0x01])
		assert_eq(reader.read_int(bad_format), 0, "format %d" % bad_format)
		_assert_reader_error(reader, BinaryReader.UNKNOWN_INT_FORMAT, "format %d" % bad_format)
		assert_eq(reader.get_position(), 0, "invalid format must not consume bytes")

func test_reader_read_int_format_error_is_sticky() -> void:
	var reader = _reader([0x01, 0x02])
	assert_eq(reader.read_int(16), 0)
	_assert_reader_error(reader, BinaryReader.UNKNOWN_INT_FORMAT)
	assert_eq(reader.read_int(BinaryWriter.U8), 0)
	_assert_reader_error(reader, BinaryReader.UNKNOWN_INT_FORMAT)

func _write_read_geometry(write: Callable, read: Callable, endian: int = BinaryWriter.LITTLE):
	var writer = BinaryWriter.create_to_memory(0, endian)
	write.call(writer)
	writer.close()
	var reader = BinaryReader.create_to_memory(writer.get_sink().get_data(), 0, endian)
	var value = read.call(reader)
	assert_no_error(reader)
	assert_true(reader.is_eof())
	return value

func test_reader_geometry_roundtrip() -> void:
	var v2 = _write_read_geometry(
		func(w): w.write_vector2(Vector2(1.5, -2.25)),
		func(r): return r.read_vector2()
	)
	assert_eq(v2, Vector2(1.5, -2.25))

	var v2i = _write_read_geometry(
		func(w): w.write_vector2i(Vector2i(-3, 4)),
		func(r): return r.read_vector2i()
	)
	assert_eq(v2i, Vector2i(-3, 4))

	var v3 = _write_read_geometry(
		func(w): w.write_vector3(Vector3(1.5, -2.25, 3.75)),
		func(r): return r.read_vector3()
	)
	assert_eq(v3, Vector3(1.5, -2.25, 3.75))

	var v3i = _write_read_geometry(
		func(w): w.write_vector3i(Vector3i(-3, 4, -5)),
		func(r): return r.read_vector3i()
	)
	assert_eq(v3i, Vector3i(-3, 4, -5))

	var v4 = _write_read_geometry(
		func(w): w.write_vector4(Vector4(1.5, -2.25, 3.75, -4.5)),
		func(r): return r.read_vector4()
	)
	assert_eq(v4, Vector4(1.5, -2.25, 3.75, -4.5))

	var v4i = _write_read_geometry(
		func(w): w.write_vector4i(Vector4i(-3, 4, -5, 6)),
		func(r): return r.read_vector4i()
	)
	assert_eq(v4i, Vector4i(-3, 4, -5, 6))

	var rect = _write_read_geometry(
		func(w): w.write_rect2(Rect2(1.5, -2.25, 3.75, 4.5)),
		func(r): return r.read_rect2()
	)
	assert_eq(rect, Rect2(1.5, -2.25, 3.75, 4.5))

	var recti = _write_read_geometry(
		func(w): w.write_rect2i(Rect2i(-3, 4, -5, 6)),
		func(r): return r.read_rect2i()
	)
	assert_eq(recti, Rect2i(-3, 4, -5, 6))

	var basis = _write_read_geometry(
		func(w): w.write_basis(Basis(Vector3(1, 2, 3), Vector3(4, 5, 6), Vector3(7, 8, 9))),
		func(r): return r.read_basis()
	)
	assert_eq(basis, Basis(Vector3(1, 2, 3), Vector3(4, 5, 6), Vector3(7, 8, 9)))

	var transform2d = _write_read_geometry(
		func(w): w.write_transform2d(Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5))),
		func(r): return r.read_transform2d()
	)
	assert_eq(transform2d, Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5)))

	var transform3d = _write_read_geometry(
		func(w): w.write_transform3d(Transform3D(
			Basis(Vector3(1, 2, 3), Vector3(4, 5, 6), Vector3(7, 8, 9)), Vector3(10, 11, 12)
		)),
		func(r): return r.read_transform3d()
	)
	assert_eq(transform3d, Transform3D(
		Basis(Vector3(1, 2, 3), Vector3(4, 5, 6), Vector3(7, 8, 9)), Vector3(10, 11, 12)
	))

	var plane = _write_read_geometry(
		func(w): w.write_plane(Plane(Vector3(1.5, -2.25, 3.75), -4.5)),
		func(r): return r.read_plane()
	)
	assert_eq(plane, Plane(Vector3(1.5, -2.25, 3.75), -4.5))

	var quat = _write_read_geometry(
		func(w): w.write_quaternion(Quaternion(1.5, -2.25, 3.75, -4.5)),
		func(r): return r.read_quaternion()
	)
	assert_eq(quat, Quaternion(1.5, -2.25, 3.75, -4.5))

	var aabb = _write_read_geometry(
		func(w): w.write_aabb(AABB(Vector3(1.5, -2.25, 3.75), Vector3(4.5, -5.25, 6.75))),
		func(r): return r.read_aabb()
	)
	assert_eq(aabb, AABB(Vector3(1.5, -2.25, 3.75), Vector3(4.5, -5.25, 6.75)))

	var projection = Projection(
		Vector4(1, 2, 3, 4), Vector4(5, 6, 7, 8),
		Vector4(9, 10, 11, 12), Vector4(13, 14, 15, 16)
	)
	var read_projection = _write_read_geometry(
		func(w): w.write_projection(projection),
		func(r): return r.read_projection()
	)
	assert_eq(read_projection, projection)

	var color = Color(0.25, 0.5, 0.75, 1.0)
	var read_color = _write_read_geometry(
		func(w): w.write_color(color),
		func(r): return r.read_color()
	)
	assert_eq(read_color, color)

func test_reader_geometry_big_endian_and_f64() -> void:
	var f64 = BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF
	var v3 = _write_read_geometry(
		func(w): w.write_vector3(Vector3(1.5, -2.25, 3.75), f64),
		func(r): return r.read_vector3(f64),
		BinaryWriter.BIG
	)
	assert_eq(v3, Vector3(1.5, -2.25, 3.75))

func test_reader_geometry_format_errors() -> void:
	var writer = BinaryWriter.create_to_memory(0)
	writer.write_vector3(Vector3(NAN, 0.0, 1.0))
	writer.close()
	var reader = BinaryReader.create_to_memory(writer.get_sink().get_data())
	assert_eq(
		reader.read_vector3(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN),
		Vector3.ZERO
	)
	_assert_reader_error(reader, BinaryReader.F32_NAN)

	var invalid = _reader([0, 0, 0, 0])
	assert_eq(invalid.read_vector2(8), Vector2.ZERO)
	_assert_reader_error(invalid, BinaryReader.UNKNOWN_FLOAT_FORMAT)
	assert_eq(invalid.get_position(), 0)

	var invalid_int = _reader([0])
	assert_eq(invalid_int.read_vector2i(16), Vector2i.ZERO)
	_assert_reader_error(invalid_int, BinaryReader.UNKNOWN_INT_FORMAT)
	assert_eq(invalid_int.get_position(), 0)

func test_reader_geometry_truncated_component_block() -> void:
	var reader = _reader([0, 0, 0xC0, 0x3F, 0, 0])
	assert_eq(reader.read_vector3(), Vector3.ZERO)
	_assert_reader_error(reader, BinaryReader.UNEXPECTED_END)

func test_reader_geometry_int_formats() -> void:
	var reader = _reader([0xFF, 0x01])
	assert_eq(reader.read_vector2i(BinaryWriter.U8), Vector2i(255, 1))
	assert_no_error(reader)

func test_reader_color_allows_special_components() -> void:
	var reader = _reader([0x00, 0x00, 0x80, 0x7F, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0x80, 0x3F])
	var color = reader.read_color()
	assert_true(is_inf(color.r))
	assert_eq(color.g, 0.0)
	assert_eq(color.b, 0.0)
	assert_eq(color.a, 1.0)
	assert_no_error(reader)

func _packed_roundtrip(write: Callable, read: Callable, length_kind: int = BinaryWriter.LENGTH_U64):
	var writer = BinaryWriter.create_to_memory(0)
	write.call(writer, length_kind)
	writer.close()
	var reader = BinaryReader.create_to_memory(writer.get_sink().get_data())
	var value = read.call(reader, length_kind)
	assert_no_error(reader)
	assert_true(reader.is_eof())
	return value

func test_reader_packed_arrays_roundtrip() -> void:
	for length_kind in [
		BinaryWriter.LENGTH_U8, BinaryWriter.LENGTH_U16,
		BinaryWriter.LENGTH_U32, BinaryWriter.LENGTH_U64,
	]:
		var bytes = PackedByteArray([1, 2, 3, 255])
		assert_eq(_packed_roundtrip(
			func(w, k): w.write_packed_byte_array(bytes, k),
			func(r, k): return r.read_packed_byte_array(k), length_kind
		), bytes)

		var ints32 = PackedInt32Array([-1, 0, 42, 2147483647])
		assert_eq(_packed_roundtrip(
			func(w, k): w.write_packed_int32_array(ints32, k),
			func(r, k): return r.read_packed_int32_array(k), length_kind
		), ints32)

		var ints64 = PackedInt64Array([-1, 0, 42, 9223372036854775807])
		assert_eq(_packed_roundtrip(
			func(w, k): w.write_packed_int64_array(ints64, k),
			func(r, k): return r.read_packed_int64_array(k), length_kind
		), ints64)

		var floats32 = PackedFloat32Array([1.5, -2.25, 0.0])
		assert_eq(_packed_roundtrip(
			func(w, k): w.write_packed_float32_array(floats32, k),
			func(r, k): return r.read_packed_float32_array(k), length_kind
		), floats32)

		var floats64 = PackedFloat64Array([1.5, -2.25, 0.0])
		assert_eq(_packed_roundtrip(
			func(w, k): w.write_packed_float64_array(floats64, k),
			func(r, k): return r.read_packed_float64_array(k), length_kind
		), floats64)

		var strings = PackedStringArray(["a", "hé", "", "longer"])
		assert_eq(_packed_roundtrip(
			func(w, k): w.write_packed_string_utf8_array(strings, k),
			func(r, k): return r.read_packed_string_utf8_array(k), length_kind
		), strings)

		var vectors2 = PackedVector2Array([Vector2(1.5, -2.25), Vector2.ZERO])
		assert_eq(_packed_roundtrip(
			func(w, k): w.write_packed_vector2_array(vectors2, k),
			func(r, k): return r.read_packed_vector2_array(k), length_kind
		), vectors2)

		var vectors3 = PackedVector3Array([Vector3(1.5, -2.25, 3.75), Vector3.ZERO])
		assert_eq(_packed_roundtrip(
			func(w, k): w.write_packed_vector3_array(vectors3, k),
			func(r, k): return r.read_packed_vector3_array(k), length_kind
		), vectors3)

		var vectors4 = PackedVector4Array([Vector4(1.5, -2.25, 3.75, -4.5)])
		assert_eq(_packed_roundtrip(
			func(w, k): w.write_packed_vector4_array(vectors4, k),
			func(r, k): return r.read_packed_vector4_array(k), length_kind
		), vectors4)

		var colors = PackedColorArray([Color(0.25, 0.5, 0.75, 1.0)])
		assert_eq(_packed_roundtrip(
			func(w, k): w.write_packed_color_array(colors, k),
			func(r, k): return r.read_packed_color_array(k), length_kind
		), colors)

func test_reader_packed_empty_arrays() -> void:
	assert_eq(_reader([]).read_packed_byte_array(), PackedByteArray())
	var prefix = _reader([0, 0, 0, 0, 0, 0, 0, 0])
	assert_eq(prefix.read_packed_int32_array(), PackedInt32Array())
	assert_no_error(prefix)

func test_reader_packed_array_invalid_length_kind() -> void:
	for bad_kind in [-1, 0, 2, 4, 6, 8, 99]:
		var reader = _reader([0, 0, 0, 0, 0, 0, 0, 0])
		assert_eq(reader.read_packed_int32_array(bad_kind), PackedInt32Array())
		_assert_reader_error(reader, BinaryReader.UNKNOWN_LENGTH_KIND, "kind %d" % bad_kind)
		assert_eq(reader.get_position(), 0)
		assert_eq(reader.get_error(), BinaryReader.UNKNOWN_LENGTH_KIND)

func test_reader_packed_array_invalid_float_format() -> void:
	var reader = _reader([0, 0, 0, 0, 0, 0, 0, 0])
	assert_eq(reader.read_packed_vector2_array(BinaryWriter.LENGTH_U64, 8), PackedVector2Array())
	_assert_reader_error(reader, BinaryReader.UNKNOWN_FLOAT_FORMAT)
	assert_eq(reader.get_position(), 0)

func test_reader_packed_array_truncated_and_count_overflow() -> void:
	var truncated = _reader([2, 0, 0, 0, 0x01, 0x00, 0x00, 0x00])
	assert_eq(truncated.read_packed_int32_array(BinaryWriter.LENGTH_U8), PackedInt32Array())
	_assert_reader_error(truncated, BinaryReader.UNEXPECTED_END)

	var over_count = _reader([255])
	assert_eq(over_count.read_packed_int32_array(BinaryWriter.LENGTH_U8), PackedInt32Array())
	_assert_reader_error(over_count, BinaryReader.UNEXPECTED_END)

	var string_truncated = _reader([1, 5, 0x61])
	assert_eq(string_truncated.read_packed_string_utf8_array(BinaryWriter.LENGTH_U8), PackedStringArray())
	_assert_reader_error(string_truncated, BinaryReader.UNEXPECTED_END)

func test_packed_vector_float_format_validation() -> void:
	var nan_vectors := PackedVector3Array([Vector3(NAN, 0.0, 1.0)])

	var writer = BinaryWriter.create_to_memory(0)
	writer.write_packed_vector3_array(
		nan_vectors, BinaryWriter.LENGTH_U64,
		BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN
	)
	assert_eq(writer.get_error(), BinaryWriter.F32_NAN)
	assert_bytes_eq(writer.get_sink().get_data(), [])

	var allowed_writer = BinaryWriter.create_to_memory(0)
	allowed_writer.write_packed_vector3_array(nan_vectors, BinaryWriter.LENGTH_U64, BinaryWriter.F32)
	assert_no_error(allowed_writer)
	allowed_writer.close()

	var reader = BinaryReader.create_to_memory(allowed_writer.get_sink().get_data())
	assert_eq(
		reader.read_packed_vector3_array(
			BinaryWriter.LENGTH_U64, BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN
		),
		PackedVector3Array()
	)
	_assert_reader_error(reader, BinaryReader.F32_NAN)

	var inf_reader = _reader([1, 0x00, 0x00, 0x80, 0x7F, 0, 0, 0, 0])
	assert_eq(
		inf_reader.read_packed_vector2_array(
			BinaryWriter.LENGTH_U8, BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_INF
		),
		PackedVector2Array()
	)
	_assert_reader_error(inf_reader, BinaryReader.F32_INF)

func _variant_roundtrip(
	value: Variant,
	length_kind: int = BinaryWriter.LENGTH_U64,
	int_format: int = BinaryWriter.DEFAULT_INT_FORMAT,
	float_format: int = BinaryWriter.DEFAULT_FLOAT_FORMAT
) -> Variant:
	var writer = BinaryWriter.create_to_memory(0)
	writer.write_variant_untagged(value, length_kind, int_format, float_format)
	assert_no_error(writer)
	writer.close()
	var reader = BinaryReader.create_to_memory(writer.get_sink().get_data())
	var result = reader.read_variant_untagged(
		typeof(value), length_kind, int_format, float_format
	)
	assert_no_error(reader)
	assert_true(reader.is_eof())
	return result

func test_reader_variant_untagged_atomic_and_geometry() -> void:
	assert_eq(_variant_roundtrip(null), null)
	assert_eq(_variant_roundtrip(true), true)
	assert_eq(_variant_roundtrip(42), 42)
	assert_almost_eq(_variant_roundtrip(1.5), 1.5)
	assert_eq(_variant_roundtrip("hé"), "hé")
	assert_eq(_variant_roundtrip(Vector2(1.5, -2.5)), Vector2(1.5, -2.5))
	assert_eq(_variant_roundtrip(Vector2i(3, -4)), Vector2i(3, -4))
	assert_eq(_variant_roundtrip(Vector3(1.5, -2.5, 3.5)), Vector3(1.5, -2.5, 3.5))
	assert_eq(_variant_roundtrip(Vector3i(3, -4, 5)), Vector3i(3, -4, 5))
	assert_eq(_variant_roundtrip(Vector4(1.5, -2.5, 3.5, -4.5)), Vector4(1.5, -2.5, 3.5, -4.5))
	assert_eq(_variant_roundtrip(Vector4i(3, -4, 5, -6)), Vector4i(3, -4, 5, -6))
	assert_eq(_variant_roundtrip(Rect2(1.5, -2.5, 3.5, 4.5)), Rect2(1.5, -2.5, 3.5, 4.5))
	assert_eq(_variant_roundtrip(Rect2i(3, -4, 5, -6)), Rect2i(3, -4, 5, -6))
	assert_eq(_variant_roundtrip(Basis(Vector3(1, 2, 3), Vector3(4, 5, 6), Vector3(7, 8, 9))), Basis(Vector3(1, 2, 3), Vector3(4, 5, 6), Vector3(7, 8, 9)))
	assert_eq(_variant_roundtrip(Transform2D(Vector2(1, 2), Vector2(3, 4), Vector2(5, 6))), Transform2D(Vector2(1, 2), Vector2(3, 4), Vector2(5, 6)))
	assert_eq(_variant_roundtrip(Transform3D(Basis(Vector3(1, 2, 3), Vector3(4, 5, 6), Vector3(7, 8, 9)), Vector3(10, 11, 12))), Transform3D(Basis(Vector3(1, 2, 3), Vector3(4, 5, 6), Vector3(7, 8, 9)), Vector3(10, 11, 12)))
	assert_eq(_variant_roundtrip(Plane(Vector3(1.5, -2.5, 3.5), 4.5)), Plane(Vector3(1.5, -2.5, 3.5), 4.5))
	assert_eq(_variant_roundtrip(Quaternion(1.5, -2.5, 3.5, -4.5)), Quaternion(1.5, -2.5, 3.5, -4.5))
	assert_eq(_variant_roundtrip(AABB(Vector3(1.5, -2.5, 3.5), Vector3(4.5, -5.5, 6.5))), AABB(Vector3(1.5, -2.5, 3.5), Vector3(4.5, -5.5, 6.5)))
	assert_eq(_variant_roundtrip(Color(0.25, 0.5, 0.75, 1.0)), Color(0.25, 0.5, 0.75, 1.0))

func test_reader_variant_untagged_packed_and_array() -> void:
	assert_eq(_variant_roundtrip(PackedByteArray([1, 2, 3])), PackedByteArray([1, 2, 3]))
	assert_eq(_variant_roundtrip(PackedInt32Array([-1, 2])), PackedInt32Array([-1, 2]))
	assert_eq(_variant_roundtrip(PackedInt64Array([-1, 2])), PackedInt64Array([-1, 2]))
	assert_eq(_variant_roundtrip(PackedFloat32Array([1.5, -2.5])), PackedFloat32Array([1.5, -2.5]))
	assert_eq(_variant_roundtrip(PackedFloat64Array([1.5, -2.5])), PackedFloat64Array([1.5, -2.5]))
	assert_eq(_variant_roundtrip(PackedStringArray(["a", "hé"])), PackedStringArray(["a", "hé"]))
	assert_eq(_variant_roundtrip(PackedVector2Array([Vector2(1.5, -2.5)])), PackedVector2Array([Vector2(1.5, -2.5)]))
	assert_eq(_variant_roundtrip(PackedVector3Array([Vector3(1.5, -2.5, 3.5)])), PackedVector3Array([Vector3(1.5, -2.5, 3.5)]))
	assert_eq(_variant_roundtrip(PackedVector4Array([Vector4(1.5, -2.5, 3.5, -4.5)])), PackedVector4Array([Vector4(1.5, -2.5, 3.5, -4.5)]))
	assert_eq(_variant_roundtrip(PackedColorArray([Color(0.25, 0.5, 0.75, 1.0)])), PackedColorArray([Color(0.25, 0.5, 0.75, 1.0)]))

	assert_eq(_variant_roundtrip([]), [])
	assert_eq(_variant_roundtrip([1, 2, 3]), [1, 2, 3])
	assert_eq(_variant_roundtrip([1, "a", null]), [1, "a", null])
	assert_eq(_variant_roundtrip([[1, 2], [3]]), [[1, 2], [3]])

	var typed: Array[int] = [1, 2, 3]
	var read_typed = _variant_roundtrip(typed)
	assert_eq(read_typed, typed)
	assert_true(read_typed.is_typed())
	assert_eq(read_typed.get_typed_builtin(), TYPE_INT)

func test_reader_variant_untagged_formats() -> void:
	assert_eq(
		_variant_roundtrip(42, BinaryWriter.LENGTH_U16, BinaryWriter.U8),
		42
	)
	assert_eq(
		_variant_roundtrip(
			Vector3(1.5, -2.5, 3.5), BinaryWriter.LENGTH_U8,
			BinaryWriter.DEFAULT_INT_FORMAT,
			BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF
		),
		Vector3(1.5, -2.5, 3.5)
	)

	var writer = BinaryWriter.create_to_memory(0)
	writer.write_variant_untagged([1, 2], BinaryWriter.LENGTH_U16, BinaryWriter.U8, BinaryWriter.F32)
	writer.close()
	var reader = BinaryReader.create_to_memory(writer.get_sink().get_data())
	assert_eq(
		reader.read_variant_untagged(TYPE_ARRAY, BinaryWriter.LENGTH_U16, BinaryWriter.U8, BinaryWriter.F32),
		[1, 2]
	)
	assert_no_error(reader)

func test_reader_variant_untagged_errors() -> void:
	for bad_type in [-1, 39, 99]:
		var reader = _reader([0])
		assert_eq(reader.read_variant_untagged(bad_type), null)
		_assert_reader_error(reader, BinaryReader.UNSUPPORTED_VARIANT_TYPE)
		assert_eq(reader.get_position(), 0)

	var unsupported = _reader([0])
	assert_eq(unsupported.read_variant_untagged(TYPE_STRING_NAME), null)
	_assert_reader_error(unsupported, BinaryReader.UNSUPPORTED_VARIANT_TYPE)

	var bad_length = _reader([0])
	assert_eq(bad_length.read_variant_untagged(TYPE_INT, 0), null)
	_assert_reader_error(bad_length, BinaryReader.UNKNOWN_LENGTH_KIND)
	assert_eq(bad_length.get_position(), 0)

	var bad_int = _reader([0])
	assert_eq(bad_int.read_variant_untagged(TYPE_INT, BinaryWriter.LENGTH_U64, 16), null)
	_assert_reader_error(bad_int, BinaryReader.UNKNOWN_INT_FORMAT)
	assert_eq(bad_int.get_position(), 0)

	var bad_float = _reader([0])
	assert_eq(bad_float.read_variant_untagged(TYPE_FLOAT, BinaryWriter.LENGTH_U64, BinaryWriter.DEFAULT_INT_FORMAT, 8), null)
	_assert_reader_error(bad_float, BinaryReader.UNKNOWN_FLOAT_FORMAT)
	assert_eq(bad_float.get_position(), 0)

	var truncated = _reader([2])
	assert_eq(truncated.read_variant_untagged(TYPE_STRING, BinaryWriter.LENGTH_U8), "")
	_assert_reader_error(truncated, BinaryReader.UNEXPECTED_END)

func test_reader_variant_tagged_roundtrip() -> void:
	var cases := [
		null, true, 42, 1.5, "hé",
		Vector3(1.5, -2.5, 3.5), Color(0.25, 0.5, 0.75, 1.0),
		[1, "x"], PackedInt32Array([1, -2, 3]),
	]
	for value in cases:
		var writer = BinaryWriter.create_to_memory(0)
		writer.write_variant(
			value, BinaryWriter.LENGTH_U16, BinaryWriter.U8,
			BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF
		)
		assert_no_error(writer)
		writer.close()
		var reader = BinaryReader.create_to_memory(writer.get_sink().get_data())
		var result = reader.read_variant(
			BinaryWriter.LENGTH_U16, BinaryWriter.U8,
			BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF
		)
		assert_no_error(reader)
		assert_true(reader.is_eof())
		assert_eq(result, value)

func test_reader_variant_tagged_format_errors() -> void:
	var bad_length = _reader([0])
	assert_eq(bad_length.read_variant(0), null)
	_assert_reader_error(bad_length, BinaryReader.UNKNOWN_LENGTH_KIND)
	assert_eq(bad_length.get_position(), 0)

	var bad_int = _reader([0])
	assert_eq(bad_int.read_variant(BinaryWriter.LENGTH_U64, 16), null)
	_assert_reader_error(bad_int, BinaryReader.UNKNOWN_INT_FORMAT)
	assert_eq(bad_int.get_position(), 0)

	var bad_float = _reader([0])
	assert_eq(bad_float.read_variant(BinaryWriter.LENGTH_U64, BinaryWriter.DEFAULT_INT_FORMAT, 8), null)
	_assert_reader_error(bad_float, BinaryReader.UNKNOWN_FLOAT_FORMAT)
	assert_eq(bad_float.get_position(), 0)

	var bad_tag = _reader([39])
	assert_eq(bad_tag.read_variant(), null)
	_assert_reader_error(bad_tag, BinaryReader.UNSUPPORTED_VARIANT_TYPE)

func test_reader_read_string_utf8_null() -> void:
	var writer = BinaryWriter.create_to_memory(0)
	writer.write_string_utf8_null("hé")
	writer.close()
	var reader = BinaryReader.create_to_memory(writer.get_sink().get_data())
	assert_eq(reader.read_string_utf8_null(), "hé")
	assert_no_error(reader)
	assert_true(reader.is_eof())

	var empty_writer = BinaryWriter.create_to_memory(0)
	empty_writer.write_string_utf8_null("")
	empty_writer.close()
	var empty_reader = BinaryReader.create_to_memory(empty_writer.get_sink().get_data())
	assert_eq(empty_reader.read_string_utf8_null(), "")
	assert_no_error(empty_reader)

	var truncated = _reader([0x61])
	assert_eq(truncated.read_string_utf8_null(), "")
	_assert_reader_error(truncated, BinaryReader.UNEXPECTED_END)

func test_reader_get_endian() -> void:
	var writer = BinaryWriter.create_to_memory(0, BinaryWriter.BIG)
	writer.write_u16(0x1234)
	writer.close()
	var reader = BinaryReader.create_to_memory(writer.get_sink().get_data(), 0, BinaryWriter.BIG)
	assert_eq(reader.get_endian(), BinaryWriter.BIG)
	assert_eq(reader.read_u16(), 0x1234)

func test_reader_default_string_and_array_length_kinds() -> void:
	var writer = BinaryWriter.create_to_memory(0)
	writer.write_string_utf8("hi")
	writer.write_array([1, 2, 3])
	writer.close()
	var reader = BinaryReader.create_to_memory(writer.get_sink().get_data())
	assert_eq(reader.read_string_utf8(), "hi")
	assert_eq(reader.read_array(), [1, 2, 3])
	assert_no_error(reader)
	assert_true(reader.is_eof())

func test_reader_default_buffer_reads_short_file() -> void:
	var path := "user://binot_reader_short_file.bin"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(PackedByteArray([0x78, 0x56, 0x34, 0x12]))
	file.close()

	var reader = BinaryReader.create_to_file(path)
	assert_no_error(reader)
	assert_eq(reader.read_u32(), 0x12345678)
	assert_no_error(reader)
	assert_true(reader.is_eof())

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
