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
	assert_eq(BinaryReader.UNEXPECTED_END, 1)
	assert_eq(BinaryReader.SOURCE_INVALID, 2)
	assert_eq(BinaryReader.SOURCE_READ_FAILED, 3)
	assert_eq(BinaryReader.INVALID_BUFFER_SIZE, 4)
	assert_eq(BinaryReader.INVALID_ENDIAN, 5)
	assert_eq(BinaryReader.UNKNOWN_LENGTH_KIND, 6)
	assert_eq(BinaryReader.UNKNOWN, 255)
