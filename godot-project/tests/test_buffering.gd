extends "res://tests/framework.gd"

const TEST_DIR := "user://binot_tests"

var _paths: Array[String] = []

# helpers
func _memory_sink():
	return MemorySink.new()

func _tmp_path(tag: String) -> String:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var path := "%s/int_buffer_%s_%d.bin" % [TEST_DIR, tag, Time.get_ticks_usec()]
	_paths.append(path)
	DirAccess.remove_absolute(path)
	return path

func _open_file_sink(path: String):
	var sink = FileAccessSink.open(path, FileAccess.WRITE)
	assert_not_null(sink, "FileAccessSink.open must succeed for %s" % path)
	return sink

func _read_bytes(path: String) -> PackedByteArray:
	if FileAccess.file_exists(path) == false:
		return PackedByteArray()
	return FileAccess.get_file_as_bytes(path)

func after_each() -> void:
	# keep suite rerunnable
	for path in _paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	_paths.clear()

func test_initial_accounting_is_zero() -> void:
	var writer = memory_writer(8)
	assert_false(writer.has_error())
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 0)
	assert_eq(writer.get_sink().get_size(), 0)

func test_default_writer_has_large_buffer_and_memory_sink() -> void:
	var writer = BinaryWriter.new()
	assert_not_null(writer)
	assert_false(writer.has_error())
	assert_eq(int(writer.get_endian()), BinaryWriter.LITTLE)
	assert_eq(writer.get_buffer_size(), 8 * 1024 * 1024)
	assert_true(writer.get_sink() is MemorySink)
	writer.write_u8(0x42)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 1)
	assert_eq(writer.get_sink().get_size(), 0, "small writes stay buffered")
	assert_bytes_eq(finalize(writer), [0x42])
	assert_eq(writer.get_bytes_written(), 1)
	assert_eq(writer.get_bytes_pending(), 0)

func test_pending_written_total_accounting() -> void:
	var writer = memory_writer(8)
	writer.write_u8(0x01)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 1)
	assert_eq(writer.get_sink().get_size(), 0)

	writer.write_u32(0x11223344)
	assert_eq(writer.get_bytes_pending(), 5)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 5)
	assert_eq(writer.get_sink().get_size(), 0)

	writer.flush()
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 5)
	assert_eq(writer.get_total_bytes(), 5)
	assert_eq(writer.get_sink().get_size(), 5)
	assert_bytes_eq(writer.get_sink().get_data(), [0x01, 0x44, 0x33, 0x22, 0x11])

	writer.write_u16(0x5566)
	assert_eq(writer.get_bytes_pending(), 2)
	assert_eq(writer.get_bytes_written(), 5)
	assert_eq(writer.get_total_bytes(), 7)
	assert_bytes_eq(finalize(writer), [0x01, 0x44, 0x33, 0x22, 0x11, 0x66, 0x55])
	assert_eq(writer.get_bytes_written(), 7)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 7)

func test_flush_without_pending_is_noop() -> void:
	var writer = memory_writer(8)
	writer.flush()
	assert_no_error(writer)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_sink().get_size(), 0)

	writer.write_u8(0xAA)
	writer.flush()
	assert_eq(writer.get_bytes_written(), 1)
	assert_eq(writer.get_sink().get_size(), 1)
	writer.flush() # nothing pending: must not double-write or fail
	assert_no_error(writer)
	assert_eq(writer.get_bytes_written(), 1)
	assert_eq(writer.get_sink().get_size(), 1)
	assert_bytes_eq(writer.get_sink().get_data(), [0xAA])

func test_close_flushes_pending_bytes() -> void:
	var writer = memory_writer(8)
	writer.write_u8(0x11)
	writer.write_u8(0x22)
	assert_eq(writer.get_sink().get_size(), 0)
	writer.close()
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 2)
	assert_eq(writer.get_total_bytes(), 2)
	assert_bytes_eq(writer.get_sink().get_data(), [0x11, 0x22])



# testing buffer size edge cases
func test_zero_buffer_writes_directly_to_sink() -> void:
	var writer = memory_writer(0)
	writer.write_u8(0x11)
	assert_eq(writer.get_bytes_pending(), 0, "buffer_size=0 never buffers")
	assert_eq(writer.get_bytes_written(), 1)
	assert_eq(writer.get_total_bytes(), 1)
	assert_eq(writer.get_sink().get_size(), 1, "direct writes reach the sink immediately")

	writer.write_i32(0x01020304)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 5)
	assert_bytes_eq(writer.get_sink().get_data(), [0x11, 0x04, 0x03, 0x02, 0x01])
	assert_bytes_eq(finalize(writer), [0x11, 0x04, 0x03, 0x02, 0x01])
	assert_no_error(writer)

func test_exact_buffer_fill_stays_pending() -> void:
	var writer = memory_writer(4)
	writer.write_i32(0x11223344)
	assert_eq(writer.get_bytes_pending(), 4, "a write exactly filling the buffer stays pending")
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_sink().get_size(), 0)

	writer.write_u8(0xAA) # overflows -> flush the exact fill first
	assert_eq(writer.get_bytes_written(), 4)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_total_bytes(), 5)
	assert_eq(writer.get_sink().get_size(), 4)
	assert_bytes_eq(finalize(writer), [0x44, 0x33, 0x22, 0x11, 0xAA])

func test_one_byte_buffer_direct_write_then_buffered_write() -> void:
	var writer = memory_writer(1)
	writer.write_u16(0x1234) # 2 bytes > 1 -> direct write, no split
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 2)
	assert_bytes_eq(writer.get_sink().get_data(), [0x34, 0x12])

	writer.write_u8(0xAA) # fills the 1-byte buffer exactly
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_bytes_written(), 2)
	assert_eq(writer.get_sink().get_size(), 2)

	writer.write_u8(0xBB) # overflow -> flush, then buffer
	assert_eq(writer.get_bytes_written(), 3)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_sink().get_data().size(), 3)
	assert_bytes_eq(finalize(writer), [0x34, 0x12, 0xAA, 0xBB])

func test_oversized_write_flushes_pending_then_writes_directly() -> void:
	var writer = memory_writer(4)
	writer.write_u16(0x1122)
	assert_eq(writer.get_bytes_pending(), 2)

	writer.write_i64(0x0102030405060708) # 8 bytes > 4 -> flush 2, then direct write
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 10)
	assert_eq(writer.get_bytes_pending() + writer.get_bytes_written(), writer.get_total_bytes())
	assert_bytes_eq(
		writer.get_sink().get_data(),
		[0x22, 0x11, 0x08, 0x07, 0x06, 0x05, 0x04, 0x03, 0x02, 0x01],
		"pending bytes are flushed before the oversized write's bytes"
	)
	assert_no_error(writer)
	assert_eq(finalize(writer).size(), 10)

func test_buffer_size_does_not_change_wire_bytes() -> void:
	var small = memory_writer(1)
	var large = memory_writer(1024)
	for writer in [small, large]:
		writer.write_i16(0x1234)
		writer.write_u32(0x89ABCDEF)
		writer.write_u64(-1)
		assert_no_error(writer)
	assert_bytes_eq(
		finalize(small),
		[0x34, 0x12, 0xEF, 0xCD, 0xAB, 0x89, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]
	)
	assert_bytes_eq(finalize(small), finalize(large), "buffering must not alter the byte order")



# FileAccessSink tests
func test_file_sink_roundtrip_and_close() -> void:
	var path := _tmp_path("roundtrip")
	var sink = _open_file_sink(path)
	assert_true(sink.is_open())
	var writer = BinaryWriter.create_with_sink(4, BinaryWriter.LITTLE, sink)
	assert_no_error(writer)

	writer.write_u8(0x11)
	writer.write_u8(0x22)
	writer.write_i32(0x11223344) # pending+4 > 4 -> flush 2, buffer 4
	assert_eq(writer.get_bytes_written(), 2)
	assert_eq(writer.get_bytes_pending(), 4)

	writer.close()
	assert_no_error(writer)
	assert_false(sink.is_open(), "close() closes the underlying FileAccess")
	assert_eq(writer.get_bytes_written(), 6)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_bytes_eq(
		FileAccess.get_file_as_bytes(path),
		[0x11, 0x22, 0x44, 0x33, 0x22, 0x11]
	)

func test_create_from_file_access_factory() -> void:
	var path := _tmp_path("create_file")
	var file = FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	var writer = BinaryWriter.create(file, 4, BinaryWriter.LITTLE)
	assert_no_error(writer)
	writer.write_u8(0x01)
	writer.write_i16(0x1234) # pending 3
	writer.write_u16(0xBEEF) # pending+2 > 4 -> flush 3, buffer 2
	assert_eq(writer.get_bytes_written(), 3)
	writer.close()
	assert_no_error(writer)
	assert_eq(writer.get_bytes_written(), 5)
	assert_bytes_eq(FileAccess.get_file_as_bytes(path), [0x01, 0x34, 0x12, 0xEF, 0xBE])

func test_file_sink_failure_after_underlying_file_closed() -> void:
	var path := _tmp_path("fail_flush")
	var sink = _open_file_sink(path)
	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)

	# close FileAccess while keeping writer alive
	sink.get_file().close()
	assert_false(sink.is_open())

	writer.flush()
	assert_no_error(writer, "flush with no pending bytes must not touch the sink")
	assert_eq(writer.get_bytes_written(), 0)

	# buffered write + flush fails and retains pending bytes
	writer.write_u8(0xAA)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.flush()
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_pending(), 1, "failed flush must keep the pending bytes")
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 1)

	# writer stays failed, flush fails again without losing bytes
	writer.flush()
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_bytes_eq(FileAccess.get_file_as_bytes(path), [])

func test_direct_write_failure_path() -> void:
	var path := _tmp_path("direct_pending")
	var sink = _open_file_sink(path)
	var writer = BinaryWriter.create_with_sink(4, BinaryWriter.LITTLE, sink)
	writer.write_u16(0x1122)
	assert_eq(writer.get_bytes_pending(), 2)
	sink.get_file().close()
	writer.write_i64(0x0102030405060708) # 8 > 4 -> flush pending -> fails
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_pending(), 2, "pending bytes survive the failed flush")
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 2)

	var path2 := _tmp_path("direct_empty")
	var sink2 = _open_file_sink(path2)
	var writer2 = BinaryWriter.create_with_sink(2, BinaryWriter.LITTLE, sink2)
	sink2.get_file().close()
	writer2.write_i32(0x11223344) # 4 > 2 -> direct write fails
	assert_error(writer2, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer2.get_bytes_written(), 0)
	assert_eq(writer2.get_bytes_pending(), 0)
	assert_eq(writer2.get_total_bytes(), 0)

func test_writing_after_close_to_memory_sink() -> void:
	# MemorySink.close() is a no-op and BinaryWriter has no closed flag
	# writer keeps accepting bytes even after closing
	var writer = memory_writer(8)
	writer.write_u8(0x01)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0x01])
	assert_no_error(writer)

	writer.write_u8(0x02)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.flush()
	assert_eq(writer.get_bytes_written(), 2)
	assert_bytes_eq(writer.get_sink().get_data(), [0x01, 0x02])

	writer.close() # double close is safe
	writer.write_u8(0x03)
	writer.flush()
	assert_no_error(writer)
	assert_bytes_eq(writer.get_sink().get_data(), [0x01, 0x02, 0x03])

func test_double_close_file_sink_is_safe() -> void:
	var path := _tmp_path("double_close")
	var sink = _open_file_sink(path)
	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	writer.write_u8(0x5A)
	writer.close()
	assert_no_error(writer)
	assert_false(sink.is_open())
	writer.close() # second close must not raise an error
	assert_no_error(writer)
	assert_bytes_eq(FileAccess.get_file_as_bytes(path), [0x5A])



# set_sink()
func test_set_sink_same_sink_does_not_flush() -> void:
	var writer = memory_writer(8)
	writer.write_u8(0xAA)
	var sink = writer.get_sink()
	writer.set_sink(sink)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 1, "setting the same sink must not flush")
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(sink.get_size(), 0)
	assert_true(writer.get_sink() == sink)

func test_set_sink_different_sink_flushes_to_old_sink() -> void:
	var writer = memory_writer(8)
	var old_sink = writer.get_sink()
	writer.write_u8(0xAA)
	writer.write_u8(0xBB)
	var new_sink = _memory_sink()
	writer.set_sink(new_sink)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 2)
	assert_bytes_eq(old_sink.get_data(), [0xAA, 0xBB], "pending bytes go to the old sink")
	assert_eq(new_sink.get_size(), 0, "the new sink starts empty")
	assert_true(writer.get_sink() == new_sink)

	writer.write_u8(0xCC)
	writer.flush()
	assert_bytes_eq(new_sink.get_data(), [0xCC])
	assert_no_error(writer)

func test_set_sink_null_installs_fresh_memory_sink() -> void:
	var writer = memory_writer(8)
	var old_sink = writer.get_sink()
	writer.write_u8(0xAA)
	writer.set_sink(null)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_bytes_eq(old_sink.get_data(), [0xAA], "pending bytes are flushed to the old sink first")
	var fresh = writer.get_sink()
	assert_not_null(fresh)
	assert_true(fresh is MemorySink)
	assert_eq(fresh.get_size(), 0)
	writer.write_u8(0xBB)
	writer.flush()
	assert_bytes_eq(fresh.get_data(), [0xBB])

func test_set_sink_invalid_is_rejected_without_moving_bytes() -> void:
	# reject invalid sink before any pending bytes are flushed
	var writer = memory_writer(8)
	var old_sink = writer.get_sink()
	writer.write_u8(0xAA)
	writer.write_u8(0xBB)

	var invalid = FileAccessSink.new() # no FileAccess attached -> invalid sink
	assert_false(invalid.is_open())
	assert_false(invalid.is_valid())
	writer.set_sink(invalid)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_true(writer.get_sink() == old_sink, "the current sink is kept")
	assert_eq(writer.get_bytes_pending(), 2, "pending bytes are not flushed")
	assert_eq(writer.get_bytes_written(), 0)
	assert_bytes_eq(old_sink.get_data(), [])

	# once SINK_INVALID is set, further writes are ignored
	writer.write_u8(0xCC)
	assert_eq(writer.get_total_bytes(), 2)
	assert_error(writer, BinaryWriter.SINK_INVALID)

func test_set_sink_aborts_when_flush_to_current_sink_fails() -> void:
	# pending bytes must never silently move to a new sink
	var path := _tmp_path("swap_failure")
	var old_sink = _open_file_sink(path)
	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, old_sink)
	writer.write_u16(0x1122)
	assert_eq(writer.get_bytes_pending(), 2)

	old_sink.get_file().close()
	var replacement = _memory_sink()
	writer.set_sink(replacement)
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_true(writer.get_sink() == old_sink, "the swap is aborted")
	assert_eq(writer.get_bytes_pending(), 2, "the pending bytes stay with the old sink")
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(replacement.get_size(), 0)

	# recovery
	var reopened := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(reopened)
	old_sink.set_file(reopened)
	writer.flush()
	reopened.flush() # FileAccess buffers until flushed/closed
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 2)
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)

	writer.set_sink(replacement)
	assert_true(writer.get_sink() == replacement, "a successful flush allows the swap")
	assert_eq(replacement.get_size(), 0, "no stale bytes migrate to the new sink")
	writer.close()
	reopened.close()
	assert_bytes_eq(_read_bytes(path), [0x22, 0x11])

func test_create_with_invalid_sink_is_sink_invalid() -> void:
	var invalid = FileAccessSink.new()
	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, invalid)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 0)
	writer.write_u8(0x01)
	assert_eq(writer.get_total_bytes(), 0, "SINK_INVALID blocks writes")
	assert_no_error(BinaryWriter.create_to_memory(8, BinaryWriter.LITTLE))



# buffer size
func test_get_buffer_size_reports_configured_size() -> void:
	assert_eq(memory_writer(0).get_buffer_size(), 0)
	assert_eq(memory_writer(1).get_buffer_size(), 1)
	assert_eq(memory_writer(1024).get_buffer_size(), 1024)

	var default_writer = BinaryWriter.new()
	assert_eq(default_writer.get_buffer_size(), 8 * 1024 * 1024)
	assert_eq(default_writer.get_endian(), BinaryWriter.LITTLE)

func test_default_buffer_size_is_eight_mib() -> void:
	var writer = BinaryWriter.new()
	assert_eq(writer.get_buffer_size(), 8 * 1024 * 1024)
	# small writes stay in the buffer instead of reaching the sink
	writer.write_u8(0x42)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_sink().get_size(), 0)
