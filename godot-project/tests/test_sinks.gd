extends "res://tests/framework.gd"

const SINK_DIR := "user://binot_tests/sinks"
const ENCRYPT_PASSWORD := "binot-test-password"
const LARGE_SIZE := 10240

# helpers
func _sink_path(name: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SINK_DIR))
	var path := "%s/%s" % [SINK_DIR, name]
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

func _large_payload() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(LARGE_SIZE)
	for i in LARGE_SIZE:
		data[i] = i % 251
	return data

func _write_payload(writer, payload: PackedByteArray) -> void:
	for byte in payload:
		writer.write_u8(byte)



# memory sink
func test_memory_sink_new_is_empty() -> void:
	var sink = MemorySink.new()
	assert_eq(sink.get_size(), 0)
	assert_bytes_eq(sink.get_data(), [])
	sink.clear()
	assert_eq(sink.get_size(), 0)
	assert_bytes_eq(sink.get_data(), [])

func test_memory_sink_collects_written_bytes() -> void:
	var sink = MemorySink.new()
	var writer = BinaryWriter.create_with_sink(16, BinaryWriter.LITTLE, sink)
	assert_eq(writer.get_buffer_size(), 16)
	assert_eq(writer.get_sink(), sink)
	writer.write_u8(1)
	writer.write_u8(2)
	writer.write_u8(3)
	assert_eq(sink.get_size(), 0)
	assert_eq(writer.get_bytes_pending(), 3)
	writer.flush()
	assert_eq(writer.get_bytes_written(), 3)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(sink.get_size(), 3)
	assert_bytes_eq(sink.get_data(), [1, 2, 3])
	writer.close()
	assert_bytes_eq(sink.get_data(), [1, 2, 3])

func test_memory_sink_clear_resets_and_can_be_reused() -> void:
	var sink = MemorySink.new()
	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	writer.write_u16(0x0102)
	writer.close()
	assert_eq(sink.get_size(), 2)
	sink.clear()
	assert_eq(sink.get_size(), 0)
	assert_bytes_eq(sink.get_data(), [])
	writer.write_u8(0x99)
	writer.close()
	assert_eq(sink.get_size(), 1)
	assert_bytes_eq(sink.get_data(), [0x99])



# file sink
func test_file_access_sink_new_is_not_open() -> void:
	var sink = FileAccessSink.new()
	assert_false(sink.is_open())
	assert_is_null(sink.get_file())
	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_eq(writer.get_sink(), sink)

func test_file_access_sink_open_and_writer_close_semantics() -> void:
	var path := _sink_path("open_success.bin")
	var sink = FileAccessSink.open(path, FileAccess.WRITE)
	assert_not_null(sink)
	assert_true(sink.is_open())
	var file = sink.get_file()
	assert_not_null(file)
	assert_true(file.is_open())

	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	assert_no_error(writer)
	writer.write_u8(0xAA)
	writer.write_u8(0xBB)
	writer.close()
	assert_false(sink.is_open(), "writer.close() must close the sink's FileAccess")
	assert_bytes_eq(_read_bytes(path), [0xAA, 0xBB])
	_remove_file(path)

func test_file_access_sink_open_unopenable_path_returns_null() -> void:
	# parent dir is missing, so open fails
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SINK_DIR))
	var path := "user://binot_tests/sinks/definitely_absent_dir_xyz/output.bin"
	var sink = FileAccessSink.open(path, FileAccess.WRITE)
	assert_is_null(sink)

func test_file_access_sink_set_file_swaps_destination() -> void:
	var path_a := _sink_path("swap_a.bin")
	var path_b := _sink_path("swap_b.bin")
	var file_a := FileAccess.open(path_a, FileAccess.WRITE)
	var file_b := FileAccess.open(path_b, FileAccess.WRITE)
	assert_not_null(file_a)
	assert_not_null(file_b)

	var sink = FileAccessSink.new()
	sink.set_file(file_a)
	assert_true(sink.is_open())
	assert_eq(sink.get_file(), file_a)

	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	assert_no_error(writer)
	writer.write_u8(0x11)
	writer.flush()
	file_a.flush()
	assert_bytes_eq(_read_bytes(path_a), [0x11])

	sink.set_file(file_b)
	assert_true(sink.is_open())
	assert_eq(sink.get_file(), file_b)
	writer.write_u8(0x22)
	writer.close()
	assert_bytes_eq(_read_bytes(path_b), [0x22])
	assert_false(sink.is_open())

	if file_a.is_open():
		file_a.close()
	_remove_file(path_a)
	_remove_file(path_b)

func test_file_access_sink_set_file_null_makes_writes_fail() -> void:
	var path := _sink_path("set_file_null.bin")
	var sink = FileAccessSink.open(path, FileAccess.WRITE)
	assert_not_null(sink)
	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	assert_eq(writer.get_buffer_size(), 8)
	assert_no_error(writer)

	sink.set_file(null)
	assert_false(sink.is_open())
	assert_is_null(sink.get_file())

	writer.write_u8(0x33)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.flush()
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.close()
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	_remove_file(path)



# stream peer sink
func test_stream_peer_sink_new_is_invalid_without_peer() -> void:
	var sink = StreamPeerSink.new()
	assert_false(sink.is_valid())
	assert_is_null(sink.get_peer())

func test_stream_peer_sink_set_peer() -> void:
	var peer := StreamPeerBuffer.new()
	assert_not_null(peer)
	var sink = StreamPeerSink.new()
	sink.set_peer(peer)
	assert_true(sink.is_valid())
	assert_eq(sink.get_peer(), peer)

	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	assert_no_error(writer)
	writer.write_u8(0x7F)
	writer.close()
	assert_eq(peer.get_size(), 1)
	assert_bytes_eq(peer.get_data_array(), [0x7F])

func test_stream_peer_sink_writes_exact_bytes() -> void:
	var peer := StreamPeerBuffer.new()
	var sink = StreamPeerSink.new()
	sink.set_peer(peer)
	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)

	writer.write_u8(0x11)
	writer.write_u16(0x2233)
	writer.write_u32(0x44556677)
	assert_eq(peer.get_size(), 0)
	assert_eq(writer.get_bytes_pending(), 7)
	writer.flush()
	assert_eq(peer.get_size(), 7)
	assert_bytes_eq(peer.get_data_array(), [0x11, 0x33, 0x22, 0x77, 0x66, 0x55, 0x44])
	writer.close()
	assert_bytes_eq(peer.get_data_array(), [0x11, 0x33, 0x22, 0x77, 0x66, 0x55, 0x44])

func test_stream_peer_sink_oversized_direct_write() -> void:
	var peer := StreamPeerBuffer.new()
	var sink = StreamPeerSink.new()
	sink.set_peer(peer)
	# 8 byte write into a 4 byte buffer -> direct write
	var writer = BinaryWriter.create_with_sink(4, BinaryWriter.LITTLE, sink)
	writer.write_u64(0x0102030405060708)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_written(), 8)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(peer.get_size(), 8)
	assert_bytes_eq(peer.get_data_array(), [8, 7, 6, 5, 4, 3, 2, 1])

func test_stream_peer_sink_close_does_not_close_peer() -> void:
	var peer := StreamPeerBuffer.new()
	var sink = StreamPeerSink.new()
	sink.set_peer(peer)
	var writer = BinaryWriter.create_with_sink(4, BinaryWriter.LITTLE, sink)
	writer.write_u8(0x01)
	writer.close()

	assert_true(sink.is_valid())
	assert_eq(sink.get_peer(), peer)
	assert_eq(peer.get_size(), 1)
	# peer stays usable after writer.close()
	peer.put_u8(0x02)
	assert_eq(peer.get_size(), 2)
	assert_bytes_eq(peer.get_data_array(), [0x01, 0x02])

func test_stream_peer_sink_invalid_as_writer_sink() -> void:
	var sink = StreamPeerSink.new()
	assert_false(sink.is_valid())
	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_eq(writer.get_sink(), sink)
	writer.write_u8(1)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_eq(writer.get_total_bytes(), 0)



# large payloads
func test_large_payload_memory_sink() -> void:
	var payload := _large_payload()
	var sink = MemorySink.new()
	var writer = BinaryWriter.create_with_sink(1024, BinaryWriter.LITTLE, sink)
	assert_eq(writer.get_buffer_size(), 1024)
	assert_eq(payload.size(), LARGE_SIZE)
	_write_payload(writer, payload)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), LARGE_SIZE)
	writer.close()
	assert_eq(sink.get_size(), LARGE_SIZE)
	assert_bytes_eq(sink.get_data(), payload)

func test_large_payload_file_sink() -> void:
	var payload := _large_payload()
	var path := _sink_path("large_file.bin")
	var writer = BinaryWriter.create_to_file(path, 1024, BinaryWriter.LITTLE, false)
	assert_no_error(writer)
	_write_payload(writer, payload)
	assert_no_error(writer)
	writer.close()
	var read := _read_bytes(path)
	assert_eq(read.size(), LARGE_SIZE)
	assert_bytes_eq(read, payload)
	_remove_file(path)

func test_large_payload_stream_peer_sink() -> void:
	var payload := _large_payload()
	var peer := StreamPeerBuffer.new()
	var sink = StreamPeerSink.new()
	sink.set_peer(peer)
	var writer = BinaryWriter.create_with_sink(1024, BinaryWriter.LITTLE, sink)
	_write_payload(writer, payload)
	assert_no_error(writer)
	writer.close()
	assert_eq(peer.get_size(), LARGE_SIZE)
	assert_bytes_eq(peer.get_data_array(), payload)



# encrypted file access
func test_encrypted_file_access_sink_round_trip() -> void:
	var path := _sink_path("encrypted.bin")
	var file := FileAccess.open_encrypted_with_pass(
		path, FileAccess.WRITE, ENCRYPT_PASSWORD
	)
	if file == null:
		# graceful fallback when unsupported
		assert_true(true, "open_encrypted_with_pass is unavailable in this build")
		return

	assert_not_null(file)
	var writer = BinaryWriter.create(file, 16, BinaryWriter.LITTLE)
	assert_no_error(writer)
	var sink = writer.get_sink()
	assert_true(sink is FileAccessSink)
	writer.write_u32(0xDEADBEEF)
	writer.write_string_utf8_null("binot")
	writer.close()
	assert_false(sink.is_open())

	var reader := FileAccess.open_encrypted_with_pass(
		path, FileAccess.READ, ENCRYPT_PASSWORD
	)
	assert_not_null(reader)
	var data := reader.get_buffer(reader.get_length())
	reader.close()
	assert_bytes_eq(data, [0xEF, 0xBE, 0xAD, 0xDE, 0x62, 0x69, 0x6E, 0x6F, 0x74, 0x00])
	_remove_file(path)



# bound sink api
func test_memory_sink_bound_base_methods() -> void:
	var sink = MemorySink.new()
	assert_true(sink.is_valid())
	assert_true(sink.flush())
	sink.close()
	assert_true(sink.is_valid(), "MemorySink.close() is a no-op")
	assert_bytes_eq(sink.get_data(), [])

func test_file_access_sink_bound_base_methods() -> void:
	var unopened_sink = FileAccessSink.new()
	assert_false(unopened_sink.is_valid())
	assert_false(unopened_sink.flush(), "a sink without a FileAccess cannot flush")

	var path := _sink_path("base_methods.bin")
	var sink = FileAccessSink.open(path, FileAccess.WRITE)
	assert_not_null(sink)
	assert_true(sink.is_valid())
	assert_true(sink.flush())

	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	writer.write_u8(0x42)
	writer.close()
	assert_false(sink.is_valid())
	assert_true(sink.flush(), "flushing an already closed FileAccess is a no-op success")
	_remove_file(path)

func test_stream_peer_sink_bound_base_methods() -> void:
	var unbound_sink = StreamPeerSink.new()
	assert_false(unbound_sink.is_valid())
	assert_false(unbound_sink.flush())

	var peer := StreamPeerBuffer.new()
	var sink = StreamPeerSink.create(peer)
	assert_not_null(sink)
	assert_true(sink.get_peer() == peer)
	assert_true(sink.is_valid())
	assert_true(sink.flush())
	sink.close() # does not disconnect the caller-owned peer
	assert_true(sink.is_valid())



# static sink factories
func test_file_access_sink_create_factory() -> void:
	var path := _sink_path("create_factory.bin")
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	var sink = FileAccessSink.create(file)
	assert_not_null(sink)
	assert_true(sink.is_open())
	assert_true(sink.get_file() == file)

	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	writer.write_u8(0x11)
	writer.write_u8(0x22)
	writer.close()
	assert_bytes_eq(_read_bytes(path), [0x11, 0x22])
	_remove_file(path)

func test_stream_peer_sink_create_factory() -> void:
	var peer := StreamPeerBuffer.new()
	var sink = StreamPeerSink.create(peer)
	assert_not_null(sink)
	assert_true(sink.is_valid())
	assert_true(sink.get_peer() == peer)

	var writer = BinaryWriter.create_with_sink(16, BinaryWriter.BIG, sink)
	writer.write_u16(0x1234)
	writer.close()
	peer.seek(0)
	assert_bytes_eq(peer.data_array, [0x12, 0x34])

func test_file_access_sink_open_uses_default_write_mode() -> void:
	# mode defaults to write
	var path := _sink_path("open_default_mode.bin")
	var sink = FileAccessSink.open(path)
	assert_not_null(sink)
	assert_true(sink.is_open())
	if sink == null:
		return

	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	writer.write_u32(0x01020304)
	writer.close()
	assert_bytes_eq(_read_bytes(path), [0x04, 0x03, 0x02, 0x01])
	_remove_file(path)



# close flush hook
func test_writer_close_invokes_sink_flush() -> void:
	# clearing the peer makes close() fail through the flush hook
	var peer := StreamPeerBuffer.new()
	var sink = StreamPeerSink.create(peer)
	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	assert_no_error(writer)
	assert_eq(sink.flush(), true)

	sink.set_peer(null)
	writer.close()
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_total_bytes(), 0)

func test_writer_close_succeeds_with_healthy_memory_sink() -> void:
	var writer = BinaryWriter.create_to_memory(8)
	writer.write_u8(0x01)
	writer.close()
	assert_no_error(writer)
	assert_true(writer.get_sink().is_valid())
	assert_bytes_eq(writer.get_sink().get_data(), [0x01])
	assert_true(writer.get_sink().flush())
