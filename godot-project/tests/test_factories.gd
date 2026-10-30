extends "res://tests/framework.gd"

const FACTORY_DIR := "user://binot_tests/factories"

# helpers
func _factory_path(name: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FACTORY_DIR))
	var path := "%s/%s" % [FACTORY_DIR, name]
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return path

func _read_bytes(path: String) -> PackedByteArray:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return PackedByteArray()
	var data := file.get_buffer(file.get_length())
	file.close()
	return data

func _remove_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _write_seed(path: String, data: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_buffer(data)
		file.close()



# default constructor
func test_new_uses_little_endian_memory_sink() -> void:
	var writer = BinaryWriter.new()
	assert_eq(writer.get_buffer_size(), 8 * 1024 * 1024)
	assert_eq(writer.get_endian(), BinaryWriter.LITTLE)
	assert_eq(writer.get_error(), BinaryWriter.NONE)
	assert_false(writer.has_error())
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 0)

	var sink = writer.get_sink()
	assert_not_null(sink)
	assert_true(sink is MemorySink, "new() must default to a MemorySink")
	assert_eq(sink.get_size(), 0)
	assert_bytes_eq(sink.get_data(), [])

func test_new_buffers_until_flush_then_reaches_sink() -> void:
	var writer = BinaryWriter.new()
	var sink = writer.get_sink()
	writer.write_u8(0x11)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 1)
	assert_eq(sink.get_size(), 0)
	writer.flush()
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 1)
	assert_bytes_eq(sink.get_data(), [0x11])
	writer.close()
	assert_bytes_eq(sink.get_data(), [0x11])



# create_to_memory
func test_create_to_memory_defaults() -> void:
	var writer = BinaryWriter.create_to_memory()
	assert_eq(writer.get_buffer_size(), 0)
	assert_no_error(writer)
	assert_eq(writer.get_endian(), BinaryWriter.LITTLE)
	var sink = writer.get_sink()
	assert_not_null(sink)
	assert_true(sink is MemorySink)

	# buffer_size 0: small writes go straight to the sink
	writer.write_u16(0x0102)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 2)
	writer.close()
	assert_bytes_eq(sink.get_data(), [0x02, 0x01])

func test_create_to_memory_explicit_buffer_buffers_until_close() -> void:
	var writer = BinaryWriter.create_to_memory(16, BinaryWriter.LITTLE)
	assert_eq(writer.get_buffer_size(), 16)
	assert_eq(writer.get_endian(), BinaryWriter.LITTLE)
	var sink = writer.get_sink()
	assert_true(sink is MemorySink)
	writer.write_u8(0xAB)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(sink.get_size(), 0)
	assert_bytes_eq(sink.get_data(), [])
	writer.close()
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 1)
	assert_bytes_eq(sink.get_data(), [0xAB])

func test_create_to_memory_big_endian() -> void:
	var writer = BinaryWriter.create_to_memory(16, BinaryWriter.BIG)
	assert_eq(writer.get_endian(), BinaryWriter.BIG)
	var sink = writer.get_sink()
	writer.write_u16(0x0102)
	writer.write_u32(0x03040506)
	writer.close()
	assert_no_error(writer)
	assert_bytes_eq(sink.get_data(), [0x01, 0x02, 0x03, 0x04, 0x05, 0x06])

func test_create_to_memory_native_endian_matches_host() -> void:
	var native_writer = BinaryWriter.create_to_memory(16, BinaryWriter.NATIVE)
	assert_eq(native_writer.get_endian(), BinaryWriter.NATIVE)
	var native_sink = native_writer.get_sink()
	native_writer.write_u16(0x0102)
	native_writer.close()

	var little_writer = BinaryWriter.create_to_memory(16, BinaryWriter.LITTLE)
	var little_sink = little_writer.get_sink()
	little_writer.write_u16(0x0102)
	little_writer.close()

	assert_eq(native_sink.get_data().size(), 2)
	# native is little endian on the supported hosts
	assert_bytes_eq(native_sink.get_data(), [0x02, 0x01])
	assert_bytes_eq(native_sink.get_data(), little_sink.get_data())



# create_with_sink
func test_create_with_sink_uses_given_sink_identity() -> void:
	var sink = MemorySink.new()
	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	assert_eq(writer.get_sink(), sink)
	assert_eq(writer.get_endian(), BinaryWriter.LITTLE)
	assert_no_error(writer)

	writer.write_u8(7)
	assert_eq(sink.get_size(), 0)
	writer.close()
	assert_eq(sink.get_size(), 1)
	assert_bytes_eq(sink.get_data(), [7])

func test_create_with_sink_null_installs_memory_sink() -> void:
	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, null)
	assert_no_error(writer)
	var sink = writer.get_sink()
	assert_not_null(sink)
	assert_true(sink is MemorySink, "a null sink must fall back to MemorySink")
	writer.write_u8(0x42)
	writer.close()
	assert_bytes_eq(sink.get_data(), [0x42])

func test_create_with_sink_invalid_file_sink() -> void:
	var sink = FileAccessSink.new()
	assert_false(sink.is_open())
	var writer = BinaryWriter.create_with_sink(16, BinaryWriter.BIG, sink)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_eq(writer.get_sink(), sink)
	assert_eq(writer.get_endian(), BinaryWriter.BIG)
	assert_eq(writer.get_total_bytes(), 0)

	writer.write_u8(1)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_eq(writer.get_total_bytes(), 0)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 0)

func test_create_with_sink_invalid_stream_peer_sink() -> void:
	var sink = StreamPeerSink.new()
	assert_false(sink.is_valid())
	var writer = BinaryWriter.create_with_sink(16, BinaryWriter.LITTLE, sink)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_eq(writer.get_sink(), sink)
	writer.write_u8(1)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_eq(writer.get_total_bytes(), 0)



# create(file_access)
func test_create_from_file_access_writes_bytes() -> void:
	var path := _factory_path("create_file.bin")
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	var writer = BinaryWriter.create(file, 16, BinaryWriter.LITTLE)
	assert_eq(writer.get_endian(), BinaryWriter.LITTLE)
	assert_no_error(writer)
	var sink = writer.get_sink()
	assert_true(sink is FileAccessSink)
	assert_eq(sink.get_file(), file)

	writer.write_u32(0x12345678)
	writer.write_u8(0xAB)
	writer.close()
	assert_false(file.is_open(), "writer.close() must close the FileAccess")
	assert_bytes_eq(_read_bytes(path), [0x78, 0x56, 0x34, 0x12, 0xAB])
	_remove_file(path)

func test_create_from_file_access_uses_default_arguments() -> void:
	var path := _factory_path("create_file_defaults.bin")
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	var writer = BinaryWriter.create(file)
	assert_eq(writer.get_buffer_size(), 8 * 1024 * 1024)
	assert_eq(writer.get_endian(), BinaryWriter.LITTLE)
	assert_no_error(writer)
	writer.write_u8(0x5A)
	writer.close()
	assert_bytes_eq(_read_bytes(path), [0x5A])
	_remove_file(path)

func test_create_from_closed_file_access_is_sink_invalid() -> void:
	var path := _factory_path("create_closed.bin")
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	file.close()

	var writer = BinaryWriter.create(file, 16, BinaryWriter.LITTLE)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_true(writer.has_error())
	var sink = writer.get_sink()
	assert_true(sink is FileAccessSink)
	assert_eq(sink.get_file(), file)
	assert_eq(writer.get_endian(), BinaryWriter.LITTLE)
	assert_eq(writer.get_total_bytes(), 0)

	writer.write_u8(1)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_eq(writer.get_total_bytes(), 0)
	_remove_file(path)



# create_to_file
func test_create_to_file_fresh_defaults() -> void:
	var path := _factory_path("to_file_defaults.bin")
	# default append=false truncates existing content
	_write_seed(path, PackedByteArray([9, 9, 9, 9, 9]))
	var writer = BinaryWriter.create_to_file(path)
	assert_eq(writer.get_buffer_size(), 8 * 1024 * 1024)
	assert_no_error(writer)
	assert_eq(writer.get_endian(), BinaryWriter.LITTLE)
	writer.write_u8(1)
	writer.write_u8(2)
	writer.close()
	assert_bytes_eq(_read_bytes(path), [1, 2])
	_remove_file(path)

func test_create_to_file_truncates_when_not_appending() -> void:
	var path := _factory_path("to_file_truncate.bin")
	_write_seed(path, PackedByteArray([1, 2, 3, 4, 5]))
	var writer = BinaryWriter.create_to_file(path, 16, BinaryWriter.LITTLE, false)
	assert_no_error(writer)
	writer.write_u8(0x77)
	writer.close()
	assert_bytes_eq(_read_bytes(path), [0x77])
	_remove_file(path)

func test_create_to_file_append() -> void:
	var path := _factory_path("to_file_append.bin")
	_write_seed(path, PackedByteArray([0xAA, 0xBB]))
	var writer = BinaryWriter.create_to_file(path, 16, BinaryWriter.LITTLE, true)
	assert_no_error(writer)
	writer.write_u8(0xCC)
	writer.close()
	assert_bytes_eq(_read_bytes(path), [0xAA, 0xBB, 0xCC])
	_remove_file(path)

	var missing := _factory_path("to_file_append_missing.bin")
	assert_false(FileAccess.file_exists(missing))
	var created = BinaryWriter.create_to_file(missing, 16, BinaryWriter.LITTLE, true)
	assert_no_error(created)
	assert_true(FileAccess.file_exists(missing), "append on a missing file must create it")
	created.write_u8(0x01)
	created.close()
	assert_bytes_eq(_read_bytes(missing), [0x01])
	_remove_file(missing)

func test_create_to_file_unopenable_path_is_sink_invalid() -> void:
	# parent dir is missing, so opening the file fails
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FACTORY_DIR))
	var missing_dir := "user://binot_tests/factories/definitely_absent_dir_xyz"
	assert_false(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(missing_dir)))
	var path := "%s/output.bin" % missing_dir

	var writer = BinaryWriter.create_to_file(path, 16, BinaryWriter.BIG)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_eq(writer.get_buffer_size(), 0)
	assert_true(writer.has_error())
	var sink = writer.get_sink()
	assert_not_null(sink)
	assert_true(sink is MemorySink, "failed factory must fall back to a MemorySink")
	assert_eq(writer.get_endian(), BinaryWriter.BIG, "failed factories keep the requested endian")
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 0)

	writer.write_u8(1)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_eq(writer.get_total_bytes(), 0)

func test_create_to_file_small_buffer_direct_write() -> void:
	var path := _factory_path("to_file_small_buffer.bin")
	var writer = BinaryWriter.create_to_file(path, 4, BinaryWriter.LITTLE, false)
	assert_no_error(writer)
	var payload := "0123456789"
	# 10 bytes > 4 byte buffer: direct write, then a buffered nul
	writer.write_string_utf8_null(payload)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_written(), 10)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.write_u8(0x21)
	assert_eq(writer.get_bytes_pending(), 2)
	writer.close()
	assert_eq(writer.get_bytes_pending(), 0)

	var expected := payload.to_utf8_buffer()
	expected.append(0x00)
	expected.append(0x21)
	assert_bytes_eq(_read_bytes(path), expected)
	_remove_file(path)



# endian and failed state
func test_all_factories_report_requested_endian() -> void:
	var memory_writer = BinaryWriter.create_to_memory(8, BinaryWriter.BIG)
	assert_eq(memory_writer.get_endian(), BinaryWriter.BIG)

	var sink_writer = BinaryWriter.create_with_sink(
		8, BinaryWriter.NATIVE, MemorySink.new()
	)
	assert_eq(sink_writer.get_endian(), BinaryWriter.NATIVE)

	var path := _factory_path("endian.bin")
	var file_writer = BinaryWriter.create_to_file(path, 8, BinaryWriter.BIG, false)
	assert_eq(file_writer.get_endian(), BinaryWriter.BIG)
	file_writer.close()

	var read_file := FileAccess.open(path, FileAccess.READ)
	assert_not_null(read_file)
	var access_writer = BinaryWriter.create(read_file, 8, BinaryWriter.BIG)
	assert_eq(access_writer.get_endian(), BinaryWriter.BIG)
	access_writer.close()

	var default_writer = BinaryWriter.new()
	assert_eq(default_writer.get_endian(), BinaryWriter.LITTLE)
	_remove_file(path)

func test_failed_factory_writer_state_is_queryable() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FACTORY_DIR))
	var path := "user://binot_tests/factories/state_missing_dir_xyz/output.bin"
	var writer = BinaryWriter.create_to_file(path, 16, BinaryWriter.BIG)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_eq(writer.get_buffer_size(), 0)
	assert_true(writer.has_error())
	assert_eq(writer.get_endian(), BinaryWriter.BIG)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 0)
	var sink = writer.get_sink()
	assert_not_null(sink)
	assert_true(sink is MemorySink)
	assert_eq(sink.get_size(), 0)
	writer.write_u8(0xFF)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_eq(writer.get_total_bytes(), 0)

func test_create_to_file_default_buffer_is_eight_mib() -> void:
	# tiny writes stay pending with the default 8 mib create_to_file buffer
	var path := _factory_path("default_buffer.bin")
	var writer = BinaryWriter.create_to_file(path)
	assert_no_error(writer)
	assert_eq(writer.get_endian(), BinaryWriter.LITTLE)
	assert_eq(writer.get_buffer_size(), 8 * 1024 * 1024)
	writer.write_u8(0x7F)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_bytes_written(), 0)
	writer.close()
	assert_bytes_eq(_read_bytes(path), [0x7F])
	_remove_file(path)

func test_create_to_access_alias_matches_create() -> void:
	var path := _factory_path("to_access_alias.bin")
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	var writer = BinaryWriter.create_to_access(file, 8, BinaryWriter.BIG)
	assert_no_error(writer)
	assert_eq(writer.get_endian(), BinaryWriter.BIG)
	writer.write_u16(0x0102)
	writer.close()
	assert_bytes_eq(_read_bytes(path), [0x01, 0x02])

	# create_to_access uses the same defaults as create
	var default_file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(default_file)
	var default_writer = BinaryWriter.create_to_access(default_file)
	assert_eq(default_writer.get_buffer_size(), 8 * 1024 * 1024)
	assert_no_error(default_writer)
	assert_eq(default_writer.get_endian(), BinaryWriter.LITTLE)
	default_writer.write_u8(0x7A)
	assert_eq(default_writer.get_bytes_pending(), 1, "the bound default buffer keeps writes pending")
	default_writer.close()
	assert_bytes_eq(_read_bytes(path), [0x7A])
	_remove_file(path)

func test_invalid_endian_does_not_touch_files() -> void:
	var path := _factory_path("invalid_endian_factory.bin")
	_write_seed(path, PackedByteArray([1, 2, 3]))

	# invalid endian is rejected before the file is opened
	var writer = BinaryWriter.create_to_file(path, 8, 12345, false)
	assert_error(writer, BinaryWriter.INVALID_ENDIAN)
	assert_bytes_eq(_read_bytes(path), [1, 2, 3], "existing content stays untouched")

	# the file access factory is rejected too
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	var access_writer = BinaryWriter.create(file, 8, 12345)
	assert_error(access_writer, BinaryWriter.INVALID_ENDIAN)
	access_writer.write_u8(0x01)
	assert_eq(access_writer.get_total_bytes(), 0)
	_remove_file(path)

func test_large_buffer_size_is_allocated_lazily() -> void:
	# huge buffer sizes are allocated lazily
	var huge := 1 << 40 # 1 tib
	var writer = BinaryWriter.create_to_memory(huge, BinaryWriter.LITTLE)
	assert_eq(writer.get_buffer_size(), huge)
	assert_no_error(writer)
	writer.write_u8(0xAB)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_bytes_written(), 0)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0xAB])

	var sink = MemorySink.new()
	var sink_writer = BinaryWriter.create_with_sink(huge, BinaryWriter.BIG, sink)
	assert_eq(sink_writer.get_buffer_size(), huge)
	assert_no_error(sink_writer)
	sink_writer.write_u16(0x1234)
	sink_writer.flush()
	assert_bytes_eq(sink.get_data(), [0x12, 0x34])

	var path := _factory_path("lazy_huge_buffer.bin")
	var file_writer = BinaryWriter.create_to_file(path, huge, BinaryWriter.LITTLE, false)
	assert_eq(file_writer.get_buffer_size(), huge)
	assert_no_error(file_writer)
	file_writer.write_u16(0x5678)
	file_writer.close()
	assert_bytes_eq(_read_bytes(path), [0x78, 0x56])
	_remove_file(path)
