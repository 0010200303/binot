extends "res://tests/framework.gd"

const EDGE_DIR := "user://binot_tests/edge"
const DEFAULT_BUFFER_BODY := 4096 # small payload

var _paths: Array[String] = []



# helpers
func _edge_path(name: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(EDGE_DIR))
	var path := "%s/%s" % [EDGE_DIR, name]
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_paths.append(path)
	return path

func _read_bytes(path: String) -> PackedByteArray:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return PackedByteArray()
	var data := file.get_buffer(file.get_length())
	file.close()
	return data

func after_each() -> void:
	# keep suite rerunnable if a test aborts
	for path in _paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_paths.clear()

func _open_file_sink(path: String):
	var sink := FileAccessSink.open(path, FileAccess.WRITE)
	assert_not_null(sink, "FileAccessSink.open must succeed for %s" % path)
	return sink



# error ordering
func test_set_sink_valid_does_not_clear_existing_error() -> void:
	var invalid := FileAccessSink.new()
	var writer := BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, invalid)
	assert_error(writer, BinaryWriter.SINK_INVALID)

	var replacement := MemorySink.new()
	writer.set_sink(replacement)
	assert_error(
		writer, BinaryWriter.SINK_INVALID,
		"installing a valid sink must not clear a stored error"
	)
	assert_true(writer.get_sink() == replacement, "the sink still changes identity")

	writer.write_u8(0x01)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_eq(writer.get_total_bytes(), 0)
	assert_eq(replacement.get_size(), 0, "the replacement sink stays empty")

func test_invalid_sink_swap_keeps_prior_error() -> void:
	var writer = memory_writer(8)
	var current := writer.get_sink()
	writer.write_u8(999, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)

	var invalid := FileAccessSink.new()
	writer.set_sink(invalid)
	assert_error(
		writer, BinaryWriter.OUT_OF_RANGE_U8,
		"the first error must not be replaced by SinkInvalid"
	)
	assert_true(writer.get_sink() == current, "the invalid sink is not installed")
	assert_eq(writer.get_total_bytes(), 0)

func test_invalid_length_kind_keeps_prior_error() -> void:
	var writer = memory_writer(8)
	writer.write_u8(999, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)

	writer.write_string_utf8("x", 9)
	assert_error(
		writer, BinaryWriter.OUT_OF_RANGE_U8,
		"the first error must not be replaced by UnknownLengthKind"
	)
	assert_eq(writer.get_total_bytes(), 0, "neither the prefix nor the body was written")

func test_sink_failure_keeps_prior_range_error_on_flush() -> void:
	var path := _edge_path("range_then_sink_failure.bin")
	var sink = _open_file_sink(path)
	var writer := BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	writer.write_u8(0xAA)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.write_u8(300, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)

	sink.get_file().close()
	writer.flush()
	assert_error(
		writer, BinaryWriter.OUT_OF_RANGE_U8,
		"the first error must not be replaced by SinkWriteFailed"
	)
	assert_eq(writer.get_bytes_pending(), 1, "the failed flush keeps the byte pending")
	assert_eq(writer.get_bytes_written(), 0)
	assert_bytes_eq(_read_bytes(path), [])



# sink failures
func test_failed_flush_aborts_sink_swap() -> void:
	var path := _edge_path("swap_after_failure.bin")
	var sink = _open_file_sink(path)
	var writer := BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	writer.write_u16(0x1122)
	assert_eq(writer.get_bytes_pending(), 2)

	sink.get_file().close()
	writer.flush()
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_pending(), 2)

	var replacement := MemorySink.new()
	writer.set_sink(replacement)
	assert_true(writer.get_sink() == sink, "the swap is aborted, the old sink is kept")
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_pending(), 2, "the failed flush keeps the bytes")
	assert_eq(replacement.get_size(), 0, "no pending byte migrates to the new sink")

	var reopened := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(reopened)
	sink.set_file(reopened)
	writer.flush()
	reopened.flush() # FileAccess buffers until flushed/closed
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 2)
	assert_bytes_eq(_read_bytes(path), [0x22, 0x11])
	assert_eq(replacement.get_size(), 0)
	reopened.close()

func test_overflow_flush_failure_does_not_buffer_new_bytes() -> void:
	var path := _edge_path("overflow_failure.bin")
	var sink = _open_file_sink(path)
	var writer := BinaryWriter.create_with_sink(4, BinaryWriter.LITTLE, sink)
	writer.write_u16(0x1122)
	assert_eq(writer.get_bytes_pending(), 2)

	sink.get_file().close()
	writer.write_u32(0x11223344) # 2 + 4 > 4 -> failed flush before buffering
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_pending(), 2, "the new 4-byte write is not buffered")
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 2)
	assert_bytes_eq(_read_bytes(path), [])

func test_string_prefix_flush_failure_aborts_payload() -> void:
	var path := _edge_path("string_prefix_failure.bin")
	var sink = _open_file_sink(path)
	var writer := BinaryWriter.create_with_sink(2, BinaryWriter.LITTLE, sink)
	writer.write_u8(0xAA)
	assert_eq(writer.get_bytes_pending(), 1)

	sink.get_file().close()
	writer.write_string_utf8("x", BinaryWriter.LENGTH_U16) # 1 + 2 > 2
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_pending(), 1, "the body must not be appended after a failed prefix")
	assert_eq(writer.get_total_bytes(), 1)
	assert_bytes_eq(_read_bytes(path), [])

func test_string_direct_body_failure_after_buffered_prefix() -> void:
	var path := _edge_path("string_body_failure.bin")
	var sink = _open_file_sink(path)
	var writer := BinaryWriter.create_with_sink(4, BinaryWriter.LITTLE, sink)
	writer.write_u16(0x1122)
	assert_eq(writer.get_bytes_pending(), 2)

	sink.get_file().close()
	writer.write_string_utf8("abcdef", BinaryWriter.LENGTH_U8) # prefix fits (3 pending), body 6 > 4
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_pending(), 3, "pending prefix bytes survive the failed flush")
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 3)
	assert_bytes_eq(_read_bytes(path), [])

func test_close_then_write_then_flush_fails_on_file_sink() -> void:
	var path := _edge_path("write_after_close.bin")
	var sink = _open_file_sink(path)
	var writer := BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	writer.write_u8(0x11)
	writer.close()
	assert_no_error(writer)
	assert_false(sink.is_open())

	writer.write_u8(0x22)
	assert_eq(writer.get_bytes_pending(), 1, "writes after close() are still buffered")
	writer.flush()
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_bytes_written(), 1)
	assert_bytes_eq(_read_bytes(path), [0x11])

func test_reopening_the_sink_file_recovers_pending_bytes() -> void:
	var path := _edge_path("recover_same_sink.bin")
	var sink = _open_file_sink(path)
	var writer := BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	writer.write_u8(0xAB)

	sink.get_file().close()
	writer.flush()
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_pending(), 1)

	var reopened := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(reopened)
	sink.set_file(reopened)
	writer.flush()
	assert_eq(writer.get_bytes_pending(), 0, "flush() retries the backlog against the sink's current file")
	assert_eq(writer.get_bytes_written(), 1)
	assert_error(
		writer, BinaryWriter.SINK_WRITE_FAILED,
		"recovering the bytes does not clear the stored error"
	)
	writer.close() # flushes and then closes the reopened FileAccess
	assert_bytes_eq(_read_bytes(path), [0xAB])

func test_stream_peer_cleared_after_creation_fails_flush() -> void:
	var peer := StreamPeerBuffer.new()
	assert_not_null(peer)
	var sink := StreamPeerSink.new()
	sink.set_peer(peer)
	var writer := BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	assert_no_error(writer)

	sink.set_peer(null)
	assert_false(sink.is_valid())
	writer.write_u8(0x33)
	writer.flush()
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(peer.get_size(), 0)

func test_file_sink_read_mode_write_fails() -> void:
	var path := _edge_path("read_mode.bin")
	var seed := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(seed)
	seed.store_buffer(PackedByteArray([1, 2, 3]))
	seed.close()

	var sink := FileAccessSink.open(path, FileAccess.READ)
	assert_not_null(sink)
	assert_true(sink.is_open())
	var writer := BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	assert_no_error(writer)

	writer.write_u8(0x44)
	writer.flush()
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_bytes_eq(_read_bytes(path), [1, 2, 3], "the read-mode file is unchanged")



# factory defaults
func test_create_to_file_big_endian_bytes() -> void:
	var path := _edge_path("big_endian_file.bin")
	var writer := BinaryWriter.create_to_file(path, 8, BinaryWriter.BIG, false)
	assert_no_error(writer)
	assert_eq(writer.get_endian(), BinaryWriter.BIG)
	writer.write_u16(0x0102)
	writer.write_i32(0x03040506)
	assert_eq(writer.get_bytes_pending(), 6)
	writer.close()
	assert_bytes_eq(_read_bytes(path), [0x01, 0x02, 0x03, 0x04, 0x05, 0x06])

func test_create_file_access_default_args_buffer_until_close() -> void:
	var path := _edge_path("file_access_defaults.bin")
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	var writer := BinaryWriter.create(file)
	assert_no_error(writer)
	assert_eq(writer.get_endian(), BinaryWriter.LITTLE)
	assert_true(writer.get_sink() is FileAccessSink)
	assert_eq(writer.get_sink().get_file(), file)

	writer.write_u16(0x1234)
	assert_eq(writer.get_bytes_pending(), 2, "default buffer keeps small writes pending")
	assert_eq(writer.get_bytes_written(), 0)
	assert_bytes_eq(_read_bytes(path), [], "nothing reaches the file before flush/close")
	writer.close()
	assert_bytes_eq(_read_bytes(path), [0x34, 0x12])

func test_create_to_file_default_args_buffer_until_close() -> void:
	var path := _edge_path("to_file_defaults_edge.bin")
	var writer := BinaryWriter.create_to_file(path)
	assert_no_error(writer)
	assert_eq(writer.get_endian(), BinaryWriter.LITTLE)
	writer.write_u16(0x1234)
	assert_eq(writer.get_bytes_pending(), 2)
	assert_eq(writer.get_bytes_written(), 0)
	assert_bytes_eq(_read_bytes(path), [])
	writer.close()
	assert_bytes_eq(_read_bytes(path), [0x34, 0x12])

func test_new_defaults_match_explicit_memory_factory() -> void:
	var body := "a".repeat(DEFAULT_BUFFER_BODY)
	var default_writer := BinaryWriter.new()
	var explicit_writer := BinaryWriter.create_to_memory(8 * 1024 * 1024, BinaryWriter.LITTLE)
	assert_eq(default_writer.get_buffer_size(), 8 * 1024 * 1024)
	assert_eq(explicit_writer.get_buffer_size(), 8 * 1024 * 1024)
	assert_eq(default_writer.get_endian(), BinaryWriter.LITTLE)
	assert_eq(default_writer.get_endian(), explicit_writer.get_endian())
	assert_true(default_writer.get_sink() is MemorySink)
	assert_true(explicit_writer.get_sink() is MemorySink)

	default_writer.write_string_utf8(body, BinaryWriter.LENGTH_U32)
	explicit_writer.write_string_utf8(body, BinaryWriter.LENGTH_U32)
	assert_no_error(default_writer)
	assert_no_error(explicit_writer)
	assert_eq(default_writer.get_bytes_pending(), DEFAULT_BUFFER_BODY + 4)
	assert_eq(explicit_writer.get_bytes_pending(), DEFAULT_BUFFER_BODY + 4)
	assert_eq(default_writer.get_bytes_written(), 0)
	assert_eq(explicit_writer.get_bytes_written(), 0)

	var default_bytes := finalize(default_writer)
	var explicit_bytes := finalize(explicit_writer)
	assert_eq(default_bytes.size(), DEFAULT_BUFFER_BODY + 4)
	assert_bytes_eq(
		default_bytes.slice(0, 4), [0x00, 0x10, 0x00, 0x00],
		"4096 as a little-endian u32 prefix"
	)
	assert_true(
		default_bytes == explicit_bytes,
		"new() and create_to_memory(8 MiB, LITTLE) must be wire-identical"
	)

func test_native_endian_matches_little_for_mixed_wire_bytes() -> void:
	var native = memory_writer(64, BinaryWriter.NATIVE)
	var little = memory_writer(64, BinaryWriter.LITTLE)
	for writer in [native, little]:
		writer.write_i16(0x1234)
		writer.write_u32(0x89ABCDEF)
		writer.write_f32(1.0)
		writer.write_f64(-1.0)
		writer.write_string_utf8("hi", BinaryWriter.LENGTH_U16)
		writer.write_u64(-1)
		assert_no_error(writer)
	assert_eq(native.get_endian(), BinaryWriter.NATIVE)
	assert_bytes_eq(
		finalize(native), finalize(little),
		"NATIVE must reproduce the host order that LITTLE encodes on this host"
	)



# buffer boundaries
func test_interleaved_int_float_string_wire_bytes() -> void:
	var writer = memory_writer(8)
	writer.write_u8(0xAA)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.write_f32(1.0)
	assert_eq(writer.get_bytes_pending(), 5)
	writer.write_string_utf8("hi", BinaryWriter.LENGTH_U8)
	assert_eq(writer.get_bytes_pending(), 8, "a u8 prefix + 2 body bytes exactly fills the buffer")

	writer.write_f64(-1.0) # 8 + 8 > 8 -> flush exact fill, then buffer the f64
	assert_eq(writer.get_bytes_written(), 8)
	assert_eq(writer.get_bytes_pending(), 8)
	writer.write_i16(-2) # 8 + 2 > 8 -> flush, buffer 2
	assert_eq(writer.get_bytes_written(), 16)
	assert_eq(writer.get_bytes_pending(), 2)
	writer.write_string_utf8_null("z") # 2 + 1 body, then the NUL byte
	assert_eq(writer.get_bytes_pending(), 4)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 20)

	assert_bytes_eq(finalize(writer), [
		0xAA,
		0x00, 0x00, 0x80, 0x3f, # f32 1.0
		0x02, 0x68, 0x69, # u8 length 2, "hi"
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0xbf, # f64 -1.0
		0xfe, 0xff, # i16 -2
		0x7a, 0x00, # "z" + nul
	])
	assert_eq(writer.get_bytes_written(), 20)
	assert_eq(writer.get_bytes_pending(), 0)

func test_pending_plus_write_one_past_buffer_flushes_then_exactly_fills() -> void:
	var writer = memory_writer(4)
	writer.write_u8(0xAA)
	assert_eq(writer.get_bytes_pending(), 1)

	writer.write_u32(0x11223344)
	assert_eq(writer.get_bytes_written(), 1)
	assert_eq(writer.get_bytes_pending(), 4)
	assert_eq(writer.get_total_bytes(), 5)
	assert_bytes_eq(writer.get_sink().get_data(), [0xAA])
	assert_bytes_eq(finalize(writer), [0xAA, 0x44, 0x33, 0x22, 0x11])

func test_zero_buffer_empty_payloads_go_direct() -> void:
	var writer := BinaryWriter.create_to_memory()
	assert_eq(writer.get_endian(), BinaryWriter.LITTLE)
	writer.write_string_utf8("", BinaryWriter.LENGTH_U32)
	assert_eq(writer.get_bytes_written(), 4)
	assert_eq(writer.get_bytes_pending(), 0)

	writer.write_string_utf8_null("")
	assert_eq(writer.get_bytes_written(), 5)
	assert_eq(writer.get_total_bytes(), 5)
	assert_no_error(writer)
	assert_bytes_eq(finalize(writer), [0x00, 0x00, 0x00, 0x00, 0x00])

func test_null_string_oversized_body_with_pending_bytes() -> void:
	var writer = memory_writer(4)
	writer.write_u16(0x1122)
	writer.write_u8(0x33)
	assert_eq(writer.get_bytes_pending(), 3)

	writer.write_string_utf8_null("abcdef")
	assert_no_error(writer)
	assert_eq(writer.get_bytes_written(), 9)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_total_bytes(), 10)
	assert_bytes_eq(
		finalize(writer),
		[0x22, 0x11, 0x33, 0x61, 0x62, 0x63, 0x64, 0x65, 0x66, 0x00]
	)



# sink identity
func test_get_sink_identity_and_null_swap() -> void:
	var writer = memory_writer(8)
	var first = writer.get_sink()
	assert_true(writer.get_sink() == first, "get_sink() is stable while the sink is unchanged")
	writer.write_u8(0xAA)

	writer.set_sink(null)
	var second = writer.get_sink()
	assert_true(second is MemorySink)
	assert_true(second != first, "set_sink(null) installs a fresh MemorySink")
	assert_bytes_eq(first.get_data(), [0xAA], "pending bytes were flushed to the old sink")

	writer.set_sink(null)
	var third = writer.get_sink()
	assert_true(third != second, "each set_sink(null) installs another fresh MemorySink")
	assert_bytes_eq(second.get_data(), [], "the empty sink received nothing")

	writer.write_u8(0xBB)
	writer.flush()
	assert_bytes_eq(third.get_data(), [0xBB])
	assert_no_error(writer)



# error channels
func _cause_channel_error(writer, channel: String) -> void:
	match channel:
		"i8": writer.write_i8(128, false)
		"u8": writer.write_u8(-1, false)
		"i16": writer.write_i16(40000, false)
		"u16": writer.write_u16(-1, false)
		"i32": writer.write_i32(2147483648, false)
		"u32": writer.write_u32(-1, false)
		"f32_nan": writer.write_f32(NAN)
		"f32_inf": writer.write_f32(INF)
		"f64_nan": writer.write_f64(NAN)
		"f64_inf": writer.write_f64(INF)
		"length_kind": writer.write_string_utf8("x", 9)
		_:
			fail("unknown error channel %s" % channel)

func _channel_error(channel: String) -> int:
	match channel:
		"i8": return BinaryWriter.OUT_OF_RANGE_I8
		"u8": return BinaryWriter.OUT_OF_RANGE_U8
		"i16": return BinaryWriter.OUT_OF_RANGE_I16
		"u16": return BinaryWriter.OUT_OF_RANGE_U16
		"i32": return BinaryWriter.OUT_OF_RANGE_I32
		"u32": return BinaryWriter.OUT_OF_RANGE_U32
		"f32_nan": return BinaryWriter.F32_NAN
		"f32_inf": return BinaryWriter.F32_INF
		"f64_nan": return BinaryWriter.F64_NAN
		"f64_inf": return BinaryWriter.F64_INF
		"length_kind": return BinaryWriter.UNKNOWN_LENGTH_KIND
	return BinaryWriter.UNKNOWN

func test_invalid_endian_boundaries_rejected_by_every_factory() -> void:
	var invalid_endians := [-1, 3, 4, 15, 99, 255]
	var accepted_endians := [BinaryWriter.LITTLE, BinaryWriter.BIG, BinaryWriter.NATIVE]
	assert_eq(BinaryWriter.INVALID_ENDIAN, 17)

	for bad_endian in invalid_endians:
		var memory_writer_instance = BinaryWriter.create_to_memory(8, bad_endian)
		assert_error(memory_writer_instance, BinaryWriter.INVALID_ENDIAN)
		assert_eq(memory_writer_instance.get_endian(), BinaryWriter.LITTLE, "failed writer reports the default endian")
		assert_true(memory_writer_instance.get_sink() is MemorySink)
		memory_writer_instance.write_u8(0x01)
		assert_eq(memory_writer_instance.get_total_bytes(), 0)

		var sink = MemorySink.new()
		var sink_writer = BinaryWriter.create_with_sink(8, bad_endian, sink)
		assert_error(sink_writer, BinaryWriter.INVALID_ENDIAN)
		assert_eq(sink.get_size(), 0)

		# endian checked before sink validity
		var with_invalid_sink = BinaryWriter.create_with_sink(8, bad_endian, FileAccessSink.new())
		assert_error(
			with_invalid_sink, BinaryWriter.INVALID_ENDIAN,
			"invalid endian must win over the invalid sink (validated first)"
		)

		var path = _edge_path("invalid_endian_%d.bin" % bad_endian)
		var file_writer = BinaryWriter.create_to_file(path, 8, bad_endian, false)
		assert_error(file_writer, BinaryWriter.INVALID_ENDIAN)
		assert_false(FileAccess.file_exists(path), "invalid endian must not create the file")
		assert_true(file_writer.get_sink() is MemorySink)

		var access_path = _edge_path("invalid_endian_access_%d.bin" % bad_endian)
		var file = FileAccess.open(access_path, FileAccess.WRITE)
		assert_not_null(file)
		var create_writer = BinaryWriter.create(file, 8, bad_endian)
		assert_error(create_writer, BinaryWriter.INVALID_ENDIAN)
		assert_true(create_writer.get_sink() is MemorySink, "no FileAccessSink is built for a rejected endian")
		assert_true(file.is_open(), "the caller's FileAccess is not closed by the failed factory")
		file.close()

		var read_file = FileAccess.open(access_path, FileAccess.READ)
		assert_not_null(read_file)
		var access_writer = BinaryWriter.create_to_access(read_file, 8, bad_endian)
		assert_error(access_writer, BinaryWriter.INVALID_ENDIAN)
		assert_true(access_writer.get_sink() is MemorySink)
		read_file.close()

	for good_endian in accepted_endians:
		var accepted = BinaryWriter.create_to_memory(8, good_endian)
		assert_no_error(accepted)
		assert_eq(accepted.get_endian(), good_endian)

func test_valid_endian_boundaries_accepted_by_every_factory() -> void:
	for endian in [BinaryWriter.LITTLE, BinaryWriter.BIG, BinaryWriter.NATIVE]:
		var expected: Array = [0x01, 0x02] if endian == BinaryWriter.BIG else [0x02, 0x01]

		var memory_instance = BinaryWriter.create_to_memory(8, endian)
		assert_no_error(memory_instance)
		assert_eq(memory_instance.get_endian(), endian)
		memory_instance.write_u16(0x0102)
		assert_bytes_eq(finalize(memory_instance), expected)

		var sink = MemorySink.new()
		var sink_instance = BinaryWriter.create_with_sink(8, endian, sink)
		assert_no_error(sink_instance)
		sink_instance.write_u16(0x0102)
		sink_instance.close()
		assert_bytes_eq(sink.get_data(), expected)

		var path = _edge_path("valid_endian_file_%d.bin" % endian)
		var file_instance = BinaryWriter.create_to_file(path, 8, endian)
		assert_no_error(file_instance)
		file_instance.write_u16(0x0102)
		file_instance.close()
		assert_bytes_eq(_read_bytes(path), expected)

		var access_path = _edge_path("valid_endian_access_%d.bin" % endian)
		var file = FileAccess.open(access_path, FileAccess.WRITE)
		assert_not_null(file)
		var create_instance = BinaryWriter.create(file, 8, endian)
		assert_no_error(create_instance)
		assert_eq(create_instance.get_endian(), endian)
		create_instance.write_u16(0x0102)
		create_instance.close()
		assert_bytes_eq(_read_bytes(access_path), expected)

		var alias_path = _edge_path("valid_endian_alias_%d.bin" % endian)
		var alias_file = FileAccess.open(alias_path, FileAccess.WRITE)
		assert_not_null(alias_file)
		var alias_instance = BinaryWriter.create_to_access(alias_file, 8, endian)
		assert_no_error(alias_instance)
		alias_instance.write_u16(0x0102)
		alias_instance.close()
		assert_bytes_eq(_read_bytes(alias_path), expected)

func test_invalid_endian_append_does_not_touch_existing_file() -> void:
	var existing := _edge_path("invalid_endian_append_existing.bin")
	var seed := FileAccess.open(existing, FileAccess.WRITE)
	assert_not_null(seed)
	seed.store_buffer(PackedByteArray([1, 2, 3]))
	seed.close()

	var append_writer = BinaryWriter.create_to_file(existing, 8, 99, true)
	assert_error(append_writer, BinaryWriter.INVALID_ENDIAN)
	assert_bytes_eq(_read_bytes(existing), [1, 2, 3], "append mode must not touch the existing content")

	var missing := _edge_path("invalid_endian_append_missing.bin")
	assert_false(FileAccess.file_exists(missing))
	var missing_writer = BinaryWriter.create_to_file(missing, 8, 99, true)
	assert_error(missing_writer, BinaryWriter.INVALID_ENDIAN)
	assert_false(FileAccess.file_exists(missing), "append mode must not create the file")

	var missing_fresh := _edge_path("invalid_endian_fresh_missing.bin")
	var fresh_writer = BinaryWriter.create_to_file(missing_fresh, 8, 99, false)
	assert_error(fresh_writer, BinaryWriter.INVALID_ENDIAN)
	assert_false(FileAccess.file_exists(missing_fresh))

func test_failed_factory_preserves_requested_endian() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(EDGE_DIR))
	var missing_dir := "%s/absent_dir_endian_xyz" % EDGE_DIR
	assert_false(
		DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(missing_dir)),
		"test needs an absent directory"
	)

	for endian in [BinaryWriter.BIG, BinaryWriter.NATIVE]:
		var path := "%s/output_%d.bin" % [missing_dir, endian]
		var writer = BinaryWriter.create_to_file(path, 8, endian, false)
		assert_error(writer, BinaryWriter.SINK_INVALID)
		assert_eq(writer.get_endian(), endian, "failed factory keeps the requested endian")
		assert_true(writer.get_sink() is MemorySink)
		writer.write_u8(0x01)
		assert_error(writer, BinaryWriter.SINK_INVALID, "the failed writer stays failed")

		# swap succeeds, sticky error stays
		var replacement = MemorySink.new()
		writer.set_sink(replacement)
		assert_true(writer.get_sink() == replacement)
		assert_error(writer, BinaryWriter.SINK_INVALID)
		assert_eq(replacement.get_size(), 0)

	var append_path := "%s/append_%d.bin" % [missing_dir, BinaryWriter.BIG]
	var append_writer = BinaryWriter.create_to_file(append_path, 8, BinaryWriter.BIG, true)
	assert_error(append_writer, BinaryWriter.SINK_INVALID)
	assert_eq(append_writer.get_endian(), BinaryWriter.BIG)
	assert_true(append_writer.get_sink() is MemorySink)

func test_sticky_first_error_pairwise_matrix() -> void:
	var channels := [
		"i8", "u8", "i16", "u16", "i32", "u32",
		"f32_nan", "f32_inf", "f64_nan", "f64_inf", "length_kind",
	]
	for first in channels:
		for second in channels:
			var writer = memory_writer(64)
			_cause_channel_error(writer, first)
			assert_error(
				writer, _channel_error(first),
				"first channel %s" % first
			)
			_cause_channel_error(writer, second)
			assert_error(
				writer, _channel_error(first),
				"channel %s after %s must keep the first error" % [second, first]
			)
			assert_eq(writer.get_total_bytes(), 0, "failed channels never write bytes")
			assert_true(writer.has_error())

func test_sticky_error_keeps_sink_failure_first() -> void:
	var path := _edge_path("sink_failure_first.bin")
	var sink = _open_file_sink(path)
	var writer := BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	writer.write_u8(0xAA)
	assert_eq(writer.get_bytes_pending(), 1)

	sink.get_file().close()
	writer.flush()
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_pending(), 1)

	for channel in ["i8", "f32_nan", "length_kind"]:
		_cause_channel_error(writer, channel)
		assert_error(
			writer, BinaryWriter.SINK_WRITE_FAILED,
			"write channel %s must not replace the first sink error" % channel
		)
	writer.set_sink(FileAccessSink.new()) # invalid target, rejected
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED, "invalid sink target must not replace the first error")
	assert_true(writer.get_sink() == sink, "the rejected target did not replace the current sink")
	assert_eq(writer.get_bytes_pending(), 1)

	writer.close() # flush fails, closed flush is a no-op
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_pending(), 1, "close() must not drop pending bytes after a failed sink write")
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 1)

func test_sticky_invalid_endian_survives_later_channels() -> void:
	var writer = BinaryWriter.create_to_memory(8, 99)
	assert_error(writer, BinaryWriter.INVALID_ENDIAN)
	assert_eq(writer.get_error(), BinaryWriter.INVALID_ENDIAN)

	_cause_channel_error(writer, "i8")
	assert_error(writer, BinaryWriter.INVALID_ENDIAN)
	_cause_channel_error(writer, "f64_nan")
	assert_error(writer, BinaryWriter.INVALID_ENDIAN)
	writer.write_string_utf8("x", 9)
	assert_error(writer, BinaryWriter.INVALID_ENDIAN)
	assert_eq(writer.get_total_bytes(), 0)

	var replacement = MemorySink.new()
	writer.set_sink(replacement)
	assert_true(writer.get_sink() == replacement, "a valid, flushable target is installed")
	assert_error(writer, BinaryWriter.INVALID_ENDIAN, "the sticky error is not cleared by the swap")

	writer.close()
	assert_error(writer, BinaryWriter.INVALID_ENDIAN)
	assert_eq(replacement.get_size(), 0)



# sink ordering
func test_set_sink_invalid_target_then_flush_and_swap_under_sticky_error() -> void:
	var writer = memory_writer(8)
	var old_sink = writer.get_sink()
	writer.write_u8(0xAA)
	writer.write_u8(0xBB)
	assert_eq(writer.get_bytes_pending(), 2)

	var invalid := FileAccessSink.new()
	assert_false(invalid.is_valid())
	writer.set_sink(invalid)
	assert_error(writer, BinaryWriter.SINK_INVALID)
	assert_true(writer.get_sink() == old_sink, "the invalid target is not installed")
	assert_eq(writer.get_bytes_pending(), 2, "rejection happens before the flush")
	assert_eq(writer.get_bytes_written(), 0)
	assert_bytes_eq(old_sink.get_data(), [])

	# flush is not error gated
	writer.flush()
	assert_error(writer, BinaryWriter.SINK_INVALID, "the flush must not replace the sticky error")
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 2)
	assert_bytes_eq(old_sink.get_data(), [0xAA, 0xBB])

	var replacement = MemorySink.new()
	writer.set_sink(replacement)
	assert_true(writer.get_sink() == replacement, "with nothing pending the valid swap succeeds")
	assert_error(writer, BinaryWriter.SINK_INVALID)
	writer.write_u8(0xCC)
	assert_eq(writer.get_total_bytes(), 2, "the failed writer still ignores writes")
	assert_eq(replacement.get_size(), 0)

func test_set_sink_null_target_aborts_when_flush_fails() -> void:
	var path := _edge_path("null_swap_abort.bin")
	var sink = _open_file_sink(path)
	var writer := BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	writer.write_u16(0x1122)
	assert_eq(writer.get_bytes_pending(), 2)

	sink.get_file().close()
	writer.set_sink(null)
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_true(writer.get_sink() == sink, "a failing flush aborts the null swap too")
	assert_eq(writer.get_bytes_pending(), 2)

	# repair the sink, drain, then swap
	var reopened := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(reopened)
	sink.set_file(reopened)
	writer.flush()
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 2)
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)

	writer.set_sink(null)
	var fresh = writer.get_sink()
	assert_true(fresh is MemorySink, "once the flush succeeds null installs a fresh MemorySink")
	assert_true(fresh != sink)
	assert_bytes_eq(fresh.get_data(), [], "no stale byte migrated to the fresh sink")
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	reopened.close()
	assert_bytes_eq(_read_bytes(path), [0x22, 0x11])



# close
func test_close_reports_sink_flush_failure_and_keeps_pending() -> void:
	var peer := StreamPeerBuffer.new()
	assert_not_null(peer)
	var sink = StreamPeerSink.create(peer)
	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	assert_no_error(writer)
	writer.write_u16(0x1234)
	assert_eq(writer.get_bytes_pending(), 2)

	sink.set_peer(null)
	assert_false(sink.is_valid())
	writer.close()
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED, "close() surfaces the failing sink flush/write")
	assert_eq(writer.get_bytes_pending(), 2, "close() keeps the pending bytes")
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 2)

	writer.close() # repeat close is identical
	assert_error(writer, BinaryWriter.SINK_WRITE_FAILED)
	assert_eq(writer.get_bytes_pending(), 2)

	# close on an invalid sink is safe
	var invalid_writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, FileAccessSink.new())
	assert_error(invalid_writer, BinaryWriter.SINK_INVALID)
	invalid_writer.close()
	assert_error(invalid_writer, BinaryWriter.SINK_INVALID)

	# close on an invalid endian writer is safe
	var endian_writer = BinaryWriter.create_to_memory(8, 99)
	assert_error(endian_writer, BinaryWriter.INVALID_ENDIAN)
	endian_writer.close()
	assert_error(endian_writer, BinaryWriter.INVALID_ENDIAN)

func test_close_double_close_stream_peer_sink() -> void:
	var peer := StreamPeerBuffer.new()
	assert_not_null(peer)
	var sink = StreamPeerSink.create(peer)
	assert_true(sink.is_valid())
	var writer = BinaryWriter.create_with_sink(8, BinaryWriter.LITTLE, sink)
	assert_no_error(writer)

	writer.write_u32(0x01020304)
	writer.close()
	assert_no_error(writer)
	assert_eq(peer.get_size(), 4)
	assert_bytes_eq(peer.get_data_array(), [0x04, 0x03, 0x02, 0x01])
	assert_true(sink.is_valid(), "close() must not disconnect the caller-owned peer")
	assert_true(sink.flush())

	writer.write_u8(0xAA) # no closed flag: still buffers
	writer.close() # second close flushes again
	assert_no_error(writer)
	assert_eq(peer.get_size(), 5)
	assert_bytes_eq(peer.get_data_array(), [0x04, 0x03, 0x02, 0x01, 0xAA])

	peer.put_u8(0xBB) # peer is still usable
	assert_eq(peer.get_size(), 6)



# bindings
func test_direct_enum_constants_match_int_arguments() -> void:
	for endian in [BinaryWriter.LITTLE, BinaryWriter.BIG, BinaryWriter.NATIVE]:
		var direct = BinaryWriter.create_to_memory(64, endian)
		var converted = BinaryWriter.create_to_memory(64, int(endian))
		for writer in [direct, converted]:
			writer.write_u16(0x1234)
			writer.write_f32(1.0)
			writer.write_string_utf8("hi", BinaryWriter.LENGTH_U16)
			assert_no_error(writer)
		assert_bytes_eq(finalize(direct), finalize(converted), "endian %d direct vs int()" % endian)

	var sink_a = MemorySink.new()
	var sink_b = MemorySink.new()
	var direct_sink_writer = BinaryWriter.create_with_sink(8, BinaryWriter.BIG, sink_a)
	var converted_sink_writer = BinaryWriter.create_with_sink(8, int(BinaryWriter.BIG), sink_b)
	for writer in [direct_sink_writer, converted_sink_writer]:
		writer.write_u32(0x01020304)
		writer.close()
		assert_no_error(writer)
	assert_bytes_eq(sink_a.get_data(), sink_b.get_data(), "create_with_sink direct vs int()")

	for kind in [BinaryWriter.LENGTH_U8, BinaryWriter.LENGTH_U16, BinaryWriter.LENGTH_U32, BinaryWriter.LENGTH_U64]:
		var direct_writer = BinaryWriter.create_to_memory(64)
		var converted_writer = BinaryWriter.create_to_memory(64)
		direct_writer.write_string_utf8("hé", kind)
		converted_writer.write_string_utf8("hé", int(kind))
		assert_no_error(direct_writer)
		assert_no_error(converted_writer)
		assert_bytes_eq(
			finalize(direct_writer), finalize(converted_writer),
			"length kind %d direct vs int()" % kind
		)

func test_invalid_length_kind_boundaries_rejected() -> void:
	var widths := {
		BinaryWriter.LENGTH_U8: 1,
		BinaryWriter.LENGTH_U16: 2,
		BinaryWriter.LENGTH_U32: 4,
		BinaryWriter.LENGTH_U64: 8,
	}
	for kind in widths:
		var writer = BinaryWriter.create_to_memory(64)
		writer.write_string_utf8("x", kind)
		assert_no_error(writer)
		assert_eq(writer.get_total_bytes(), 1 + widths[kind], "kind %d prefix width" % kind)

	var invalid_kinds := [-1, 4, 6, 15, 255, 1099511627776]
	for bad_kind in invalid_kinds:
		var writer = BinaryWriter.create_to_memory(64)
		writer.write_string_utf8("x", bad_kind)
		assert_error(
			writer, BinaryWriter.UNKNOWN_LENGTH_KIND,
			"length kind %d must be rejected" % bad_kind
		)
		assert_eq(writer.get_total_bytes(), 0)
		writer.close()
		assert_bytes_eq(writer.get_sink().get_data(), [])

	# buffered bytes survive a later error
	var writer = BinaryWriter.create_to_memory(2)
	writer.write_u8(0xAA)
	writer.write_u8(0xBB)
	writer.write_string_utf8("x", 4)
	assert_error(writer, BinaryWriter.UNKNOWN_LENGTH_KIND)
	assert_eq(writer.get_bytes_pending(), 2)
	assert_eq(writer.get_total_bytes(), 2)
	writer.close()
	assert_bytes_eq(writer.get_sink().get_data(), [0xAA, 0xBB])
	assert_error(writer, BinaryWriter.UNKNOWN_LENGTH_KIND, "close() does not clear the sticky error")



# lazy sequence
func _apply_lazy_sequence_step(writer, step: int) -> void:
	match step:
		0: writer.write_u8(0x11)
		1: writer.write_u16(0x2233)
		2: writer.write_u32(0x44556677)
		3: writer.write_u64(0x0102030405060708)
		4: writer.write_string_utf8("ab", BinaryWriter.LENGTH_U8)
		5: writer.write_string_utf8_null("z")
		6: writer.write_f32(1.0)
		7: writer.write_f64(-1.0)
		_: fail("unknown lazy-sequence step %d" % step)



# buffer size
func test_invalid_buffer_size_boundaries_rejected() -> void:
	# every negative boundary
	assert_eq(BinaryWriter.INVALID_BUFFER_SIZE, 18)
	var i64_min := -9223372036854775807 - 1
	var bad_sizes := [-1, -2, -5, -1048576, i64_min]

	for bad_size in bad_sizes:
		var memory_instance = BinaryWriter.create_to_memory(bad_size, BinaryWriter.LITTLE)
		assert_error(memory_instance, BinaryWriter.INVALID_BUFFER_SIZE)
		assert_eq(memory_instance.get_error(), BinaryWriter.INVALID_BUFFER_SIZE)
		assert_eq(memory_instance.get_endian(), BinaryWriter.LITTLE, "failed writer reports the default endian")
		assert_true(memory_instance.get_sink() is MemorySink, "failed factory uses its MemorySink fallback")
		memory_instance.write_u8(0x01)
		assert_eq(memory_instance.get_total_bytes(), 0, "a failed writer ignores writes")
		memory_instance.close()
		assert_error(memory_instance, BinaryWriter.INVALID_BUFFER_SIZE, "close() keeps the sticky error")

		var sink = MemorySink.new()
		var sink_instance = BinaryWriter.create_with_sink(bad_size, BinaryWriter.LITTLE, sink)
		assert_error(sink_instance, BinaryWriter.INVALID_BUFFER_SIZE)
		assert_eq(sink_instance.get_endian(), BinaryWriter.LITTLE)
		assert_eq(sink.get_size(), 0)
		assert_eq(sink_instance.get_total_bytes(), 0)

		# buffer size checked before endian
		var both_invalid = BinaryWriter.create_to_memory(bad_size, 99)
		assert_error(
			both_invalid, BinaryWriter.INVALID_BUFFER_SIZE,
			"buffer size must win over the invalid endian"
		)
		var sink_both_invalid = BinaryWriter.create_with_sink(bad_size, 99, FileAccessSink.new())
		assert_error(sink_both_invalid, BinaryWriter.INVALID_BUFFER_SIZE)

		# first error stays
		both_invalid.write_u8(256)
		assert_error(both_invalid, BinaryWriter.INVALID_BUFFER_SIZE)
		both_invalid.write_f32(NAN)
		assert_error(both_invalid, BinaryWriter.INVALID_BUFFER_SIZE)
		both_invalid.write_string_utf8("x", 9)
		assert_error(both_invalid, BinaryWriter.INVALID_BUFFER_SIZE)
		var replacement = MemorySink.new()
		both_invalid.set_sink(replacement)
		assert_true(both_invalid.get_sink() == replacement, "a valid swap is still installed")
		assert_error(both_invalid, BinaryWriter.INVALID_BUFFER_SIZE, "the sticky error survives the swap")
		assert_eq(replacement.get_size(), 0)

func test_invalid_buffer_size_does_not_touch_files() -> void:
	var existing := _edge_path("invalid_buffer_existing.bin")
	var seed := FileAccess.open(existing, FileAccess.WRITE)
	assert_not_null(seed)
	seed.store_buffer(PackedByteArray([4, 5, 6]))
	seed.close()

	var writer = BinaryWriter.create_to_file(existing, -1, BinaryWriter.BIG, false)
	assert_error(writer, BinaryWriter.INVALID_BUFFER_SIZE)
	assert_bytes_eq(_read_bytes(existing), [4, 5, 6], "no truncation for an invalid buffer size")

	var append_writer = BinaryWriter.create_to_file(existing, -2, BinaryWriter.BIG, true)
	assert_error(append_writer, BinaryWriter.INVALID_BUFFER_SIZE)
	assert_bytes_eq(_read_bytes(existing), [4, 5, 6], "append mode is untouched too")

	var missing := _edge_path("invalid_buffer_missing.bin")
	var missing_writer = BinaryWriter.create_to_file(missing, -1, BinaryWriter.LITTLE, false)
	assert_error(missing_writer, BinaryWriter.INVALID_BUFFER_SIZE)
	assert_false(FileAccess.file_exists(missing))
	var missing_append := _edge_path("invalid_buffer_missing_append.bin")
	var missing_append_writer = BinaryWriter.create_to_file(missing_append, -1, BinaryWriter.LITTLE, true)
	assert_error(missing_append_writer, BinaryWriter.INVALID_BUFFER_SIZE)
	assert_false(FileAccess.file_exists(missing_append))

	# no file side effects before validation
	var missing_both := _edge_path("invalid_buffer_missing_both.bin")
	var missing_both_writer = BinaryWriter.create_to_file(missing_both, -1, 99, false)
	assert_error(missing_both_writer, BinaryWriter.INVALID_BUFFER_SIZE)
	assert_false(FileAccess.file_exists(missing_both))

	# no sink is built for a rejected size
	var access_path := _edge_path("invalid_buffer_access.bin")
	var file := FileAccess.open(access_path, FileAccess.WRITE)
	assert_not_null(file)
	var create_writer = BinaryWriter.create(file, -1, BinaryWriter.BIG)
	assert_error(create_writer, BinaryWriter.INVALID_BUFFER_SIZE)
	assert_true(create_writer.get_sink() is MemorySink)
	assert_true(file.is_open(), "the caller's FileAccess is not closed by the failed factory")

	# buffer size wins here too
	var access_both_writer = BinaryWriter.create(file, -1, 99)
	assert_error(access_both_writer, BinaryWriter.INVALID_BUFFER_SIZE)
	file.close()

	var read_file = FileAccess.open(access_path, FileAccess.READ)
	assert_not_null(read_file)
	var access_writer = BinaryWriter.create_to_access(read_file, -1, BinaryWriter.BIG)
	assert_error(access_writer, BinaryWriter.INVALID_BUFFER_SIZE)
	assert_true(access_writer.get_sink() is MemorySink)
	read_file.close()



# lazy buffer
func test_large_buffer_sizes_are_allocated_lazily() -> void:
	var huge := 1 << 40 # huge configured size, no up-front allocation
	var writer = BinaryWriter.create_to_memory(huge, BinaryWriter.LITTLE)
	assert_eq(writer.get_buffer_size(), huge)
	assert_no_error(writer)
	writer.write_u8(0xAB)
	assert_eq(writer.get_bytes_pending(), 1)

	var body := "a".repeat(100000)
	writer.write_string_utf8(body, BinaryWriter.LENGTH_U32) # grows only to what is needed
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 100005)
	assert_eq(writer.get_bytes_written(), 0)
	writer.close()
	assert_eq(writer.get_sink().get_data().size(), 100005)
	assert_bytes_eq(
		writer.get_sink().get_data().slice(0, 5), [0xAB, 0xA0, 0x86, 0x01, 0x00],
		"0xAB followed by 100000 as a little-endian u32 prefix"
	)

	var sink = MemorySink.new()
	var sink_writer = BinaryWriter.create_with_sink(huge, BinaryWriter.BIG, sink)
	assert_eq(sink_writer.get_buffer_size(), huge)
	assert_no_error(sink_writer)
	sink_writer.write_u16(0x1234)
	sink_writer.close()
	assert_bytes_eq(sink.get_data(), [0x12, 0x34])

	var path := _edge_path("lazy_huge_buffer.bin")
	var file_writer = BinaryWriter.create_to_file(path, huge, BinaryWriter.LITTLE, false)
	assert_eq(file_writer.get_buffer_size(), huge)
	assert_no_error(file_writer)
	file_writer.write_u32(0x01020304)
	file_writer.close()
	assert_bytes_eq(_read_bytes(path), [0x04, 0x03, 0x02, 0x01])

	var access_path := _edge_path("lazy_huge_access.bin")
	var file := FileAccess.open(access_path, FileAccess.WRITE)
	assert_not_null(file)
	var create_writer = BinaryWriter.create(file, huge, BinaryWriter.NATIVE)
	assert_eq(create_writer.get_buffer_size(), huge)
	assert_no_error(create_writer)
	create_writer.write_u8(0x7E)
	create_writer.close()
	assert_bytes_eq(_read_bytes(access_path), [0x7E])

	# append path is lazy too
	var append_path := _edge_path("lazy_huge_append.bin")
	var append_seed := FileAccess.open(append_path, FileAccess.WRITE)
	assert_not_null(append_seed)
	append_seed.store_buffer(PackedByteArray([0xAA]))
	append_seed.close()
	var append_writer = BinaryWriter.create_to_file(append_path, huge, BinaryWriter.LITTLE, true)
	assert_eq(append_writer.get_buffer_size(), huge)
	assert_no_error(append_writer)
	append_writer.write_u16(0xBEEF)
	append_writer.close()
	assert_bytes_eq(_read_bytes(append_path), [0xAA, 0xEF, 0xBE])

	var alias_file := FileAccess.open(access_path, FileAccess.WRITE)
	assert_not_null(alias_file)
	var alias_writer = BinaryWriter.create_to_access(alias_file, huge, BinaryWriter.LITTLE)
	assert_eq(alias_writer.get_buffer_size(), huge)
	assert_no_error(alias_writer)
	alias_writer.write_u8(0x7F)
	alias_writer.close()
	assert_bytes_eq(_read_bytes(access_path), [0x7F])

	# int64 max is accepted
	var max_writer = BinaryWriter.create_to_memory(9223372036854775807, BinaryWriter.LITTLE)
	assert_eq(max_writer.get_buffer_size(), 9223372036854775807)
	assert_no_error(max_writer)
	max_writer.write_u16(0x1234)
	assert_eq(max_writer.get_bytes_pending(), 2)
	max_writer.close()
	assert_bytes_eq(max_writer.get_sink().get_data(), [0x34, 0x12])

	# failed factories never allocate
	var invalid_endian_writer = BinaryWriter.create_to_memory(huge, 99)
	assert_eq(invalid_endian_writer.get_buffer_size(), 0)
	assert_error(invalid_endian_writer, BinaryWriter.INVALID_ENDIAN)
	assert_eq(invalid_endian_writer.get_total_bytes(), 0)
	var missing := "%s/absent_dir_lazy_xyz/output.bin" % EDGE_DIR
	assert_false(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("%s/absent_dir_lazy_xyz" % EDGE_DIR)))
	var unopenable = BinaryWriter.create_to_file(missing, huge, BinaryWriter.BIG)
	assert_eq(unopenable.get_buffer_size(), 0)
	assert_error(unopenable, BinaryWriter.SINK_INVALID)
	assert_eq(unopenable.get_endian(), BinaryWriter.BIG)
	assert_true(unopenable.get_sink() is MemorySink)

func test_lazy_buffer_boundaries_across_many_sizes() -> void:
	# same wire bytes and accounting at every size
	var reference = memory_writer(8192)
	for step in range(8):
		_apply_lazy_sequence_step(reference, step)
	var expected := finalize(reference)
	assert_eq(expected.size(), 32)
	var step_widths := [1, 2, 4, 8, 3, 2, 4, 8]

	var sizes := [0, 1, 2, 3, 4, 5, 7, 8, 15, 16, 31, 63, 127, 255, 256, 257, 511, 1024, 4096]
	for buffer_size in sizes:
		var writer = memory_writer(buffer_size)
		assert_eq(writer.get_buffer_size(), buffer_size)
		var sink = writer.get_sink()
		var expected_total := 0
		for step in range(8):
			_apply_lazy_sequence_step(writer, step)
			expected_total += step_widths[step]
			assert_no_error(writer, "buffer_size %d step %d" % [buffer_size, step])
			assert_eq(
				writer.get_total_bytes(), expected_total,
				"buffer_size %d step %d total" % [buffer_size, step]
			)
			assert_eq(
				writer.get_bytes_written() + writer.get_bytes_pending(), expected_total,
				"buffer_size %d step %d written+pending" % [buffer_size, step]
			)
			assert_eq(
				writer.get_bytes_written(), sink.get_size(),
				"buffer_size %d step %d accounting vs sink" % [buffer_size, step]
			)
			assert_bytes_eq(
				sink.get_data(), expected.slice(0, writer.get_bytes_written()),
				"buffer_size %d step %d sink prefix" % [buffer_size, step]
			)
		assert_bytes_eq(finalize(writer), expected, "buffer_size %d final wire bytes" % buffer_size)
		assert_eq(writer.get_bytes_pending(), 0)
		assert_eq(writer.get_bytes_written(), 32)
		assert_eq(writer.get_total_bytes(), 32)

func test_lazy_buffer_exact_fill_and_one_past_at_many_sizes() -> void:
	# exact fill stays pending
	var fill_sizes := [1, 2, 4, 8, 16, 255, 256, 257, 1024]
	for buffer_size in fill_sizes:
		var writer = memory_writer(buffer_size)
		assert_eq(writer.get_buffer_size(), buffer_size)
		var sink = writer.get_sink()
		for i in buffer_size:
			writer.write_u8(i % 251)
		assert_no_error(writer, "exact fill size %d" % buffer_size)
		assert_eq(writer.get_bytes_pending(), buffer_size, "exact fill size %d stays pending" % buffer_size)
		assert_eq(writer.get_bytes_written(), 0)
		assert_eq(writer.get_total_bytes(), buffer_size)
		assert_eq(sink.get_size(), 0)

		writer.write_u8(0xFF)
		assert_eq(writer.get_bytes_written(), buffer_size, "one-past size %d flushes exactly the fill" % buffer_size)
		assert_eq(writer.get_bytes_pending(), 1)
		assert_eq(writer.get_total_bytes(), buffer_size + 1)
		var expected := PackedByteArray()
		for i in buffer_size:
			expected.append(i % 251)
		expected.append(0xFF)
		assert_eq(expected.size(), buffer_size + 1)
		assert_bytes_eq(
			finalize(writer), expected,
			"size %d exact-fill wire bytes" % buffer_size
		)

	# one-call exact fills
	var writer4 = memory_writer(4)
	assert_eq(writer4.get_buffer_size(), 4)
	writer4.write_u32(0x11223344)
	assert_eq(writer4.get_bytes_pending(), 4)
	writer4.write_u8(0xAA)
	assert_eq(writer4.get_bytes_written(), 4)
	assert_bytes_eq(finalize(writer4), [0x44, 0x33, 0x22, 0x11, 0xAA])

	var writer8 = memory_writer(8)
	assert_eq(writer8.get_buffer_size(), 8)
	writer8.write_u64(0x0102030405060708)
	assert_eq(writer8.get_bytes_pending(), 8)
	assert_bytes_eq(finalize(writer8), [8, 7, 6, 5, 4, 3, 2, 1])

	var writer255 = memory_writer(255)
	assert_eq(writer255.get_buffer_size(), 255)
	writer255.write_string_utf8("a".repeat(254), BinaryWriter.LENGTH_U8) # 1 prefix + 254
	assert_eq(writer255.get_bytes_pending(), 255)
	assert_bytes_eq(finalize(writer255).slice(0, 1), [0xFE])

	var writer257 = memory_writer(257)
	assert_eq(writer257.get_buffer_size(), 257)
	writer257.write_string_utf8("a".repeat(255), BinaryWriter.LENGTH_U16) # 2 + 255
	assert_eq(writer257.get_bytes_pending(), 257)
	assert_bytes_eq(finalize(writer257).slice(0, 2), [0xFF, 0x00])

func test_lazy_buffer_direct_write_after_partial_growth() -> void:
	# direct branch after partial growth
	var buffer_size := 3000
	var prefix_bytes := 2996
	var writer = memory_writer(buffer_size)
	assert_eq(writer.get_buffer_size(), buffer_size)
	for i in prefix_bytes:
		writer.write_u8(i % 251)
	assert_eq(writer.get_bytes_pending(), prefix_bytes)
	assert_eq(writer.get_bytes_written(), 0)

	var body := "z".repeat(3001)
	writer.write_string_utf8(body, BinaryWriter.LENGTH_U16) # u16 prefix fits, body 3001 > 3000
	assert_no_error(writer)
	assert_eq(writer.get_bytes_written(), prefix_bytes + 2 + 3001)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), prefix_bytes + 2 + 3001)

	var reference = memory_writer(8192)
	for i in prefix_bytes:
		reference.write_u8(i % 251)
	reference.write_string_utf8(body, BinaryWriter.LENGTH_U16)
	var expected := finalize(reference)
	assert_eq(expected.size(), prefix_bytes + 2 + 3001)
	assert_bytes_eq(finalize(writer), expected)

func test_lazy_buffer_flush_close_and_set_sink_with_grown_buffer() -> void:
	# grown capacity is reused
	var buffer_size := 1 << 20
	var writer = memory_writer(buffer_size)
	assert_eq(writer.get_buffer_size(), buffer_size)
	var old_sink = writer.get_sink()

	var first_body := "x".repeat(3000)
	writer.write_string_utf8(first_body, BinaryWriter.LENGTH_U16) # 2 + 3000 pending, grows 4096
	assert_eq(writer.get_bytes_pending(), 3002)
	writer.flush()
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 3002)
	assert_eq(old_sink.get_size(), 3002)

	var expected_first := PackedByteArray([0xB8, 0x0B]) # u16 little-endian 3000
	expected_first.append_array(first_body.to_utf8_buffer())
	assert_bytes_eq(old_sink.get_data(), expected_first)

	var second_body := "y".repeat(700)
	writer.write_string_utf8(second_body, BinaryWriter.LENGTH_U16) # 2 + 700 pending
	assert_eq(writer.get_bytes_pending(), 702)
	assert_eq(old_sink.get_size(), 3002, "pending bytes stay buffered until the swap")

	var new_sink = MemorySink.new()
	writer.set_sink(new_sink)
	assert_no_error(writer)
	assert_true(writer.get_sink() == new_sink)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 3002 + 702)
	assert_eq(new_sink.get_size(), 0, "the swap flushes the pending bytes to the old sink")

	var expected_old := expected_first.duplicate()
	expected_old.append_array([0xBC, 0x02]) # u16 little-endian length 700
	expected_old.append_array(second_body.to_utf8_buffer())
	assert_bytes_eq(old_sink.get_data(), expected_old)

	writer.write_u32(0x01020304) # grown buffer capacity is reused
	assert_eq(writer.get_bytes_pending(), 4)
	assert_eq(new_sink.get_size(), 0)
	writer.close()
	assert_no_error(writer)
	assert_eq(new_sink.get_size(), 4)
	assert_bytes_eq(new_sink.get_data(), [0x04, 0x03, 0x02, 0x01])

	# null swap works after draining
	var null_writer = memory_writer(buffer_size)
	var null_old_sink = null_writer.get_sink()
	var null_body := "q".repeat(5000)
	null_writer.write_string_utf8(null_body, BinaryWriter.LENGTH_U16)
	assert_eq(null_writer.get_bytes_pending(), 5002)
	null_writer.set_sink(null)
	assert_no_error(null_writer)
	assert_eq(null_old_sink.get_size(), 5002)
	var fresh = null_writer.get_sink()
	assert_true(fresh is MemorySink)
	assert_true(fresh != null_old_sink)
	assert_eq(fresh.get_size(), 0)
	null_writer.write_u8(0x55)
	null_writer.close()
	assert_bytes_eq(fresh.get_data(), [0x55])
