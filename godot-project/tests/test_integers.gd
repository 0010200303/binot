extends "res://tests/framework.gd"

const I64_MIN := -9223372036854775807 - 1
const I64_MAX := 9223372036854775807

const LITTLE := 0
const BIG := 1
const NATIVE := 2

# helpers
func _dispatch(writer, kind: String, value: int, truncate: bool = false) -> void:
	match kind:
		"i8":
			writer.write_i8(value, truncate)
		"u8":
			writer.write_u8(value, truncate)
		"i16":
			writer.write_i16(value, truncate)
		"u16":
			writer.write_u16(value, truncate)
		"i32":
			writer.write_i32(value, truncate)
		"u32":
			writer.write_u32(value, truncate)
		"i64":
			writer.write_i64(value, truncate)
		"u64":
			writer.write_u64(value, truncate)
		_:
			fail("unknown integer write kind: %s" % kind)

# write one value, close the writer and return the sink bytes
func _write(kind: String, value: int, endian: int = LITTLE, truncate: bool = false) -> PackedByteArray:
	var writer = memory_writer(64, endian)
	_dispatch(writer, kind, value, truncate)
	assert_no_error(writer, "%s(%s) must not report an error" % [kind, str(value)])
	return finalize(writer)

# assert a write is rejected and records no bytes
func _rejected(kind: String, value: int, expected_error: int) -> void:
	var writer = memory_writer(64)
	_dispatch(writer, kind, value)
	assert_error(
		writer,
		expected_error,
		"%s(%s) must be rejected" % [kind, str(value)]
	)
	assert_eq(
		writer.get_bytes_written(), 0,
		"%s(%s) rejected write must not hand bytes to the sink" % [kind, str(value)]
	)
	assert_eq(
		writer.get_bytes_pending(), 0,
		"%s(%s) rejected write must not buffer bytes" % [kind, str(value)]
	)
	assert_eq(
		writer.get_total_bytes(), 0,
		"%s(%s) rejected write must not count bytes" % [kind, str(value)]
	)

func _assert_bytes(kind: String, value: int, expected: Array, endian: int = LITTLE, truncate: bool = false) -> void:
	assert_bytes_eq(
		_write(kind, value, endian, truncate),
		expected,
		"%s(%s, endian=%d, truncate=%s)" % [kind, str(value), endian, str(truncate)]
	)



# initial state and endianness
func test_initial_state_is_clean() -> void:
	var writer = memory_writer(64)
	assert_eq(writer.get_buffer_size(), 64)
	assert_false(writer.has_error())
	assert_eq(int(writer.get_error()), BinaryWriter.NONE)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 0)
	assert_eq(int(writer.get_endian()), LITTLE)
	assert_not_null(writer.get_sink())
	assert_bytes_eq(writer.get_sink().get_data(), [])

func test_get_endian_reports_construction_value() -> void:
	assert_eq(int(memory_writer(8, LITTLE).get_endian()), LITTLE)
	assert_eq(int(memory_writer(8, BIG).get_endian()), BIG)
	assert_eq(int(memory_writer(8, NATIVE).get_endian()), NATIVE)

func test_little_endian_multi_width_bytes() -> void:
	var writer = memory_writer(64, LITTLE)
	writer.write_i16(0x1234)
	writer.write_u16(0xABCD)
	writer.write_i32(0x12345678)
	writer.write_u32(0x89ABCDEF)
	writer.write_i64(0x0102030405060708)
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		[
			0x34, 0x12,
			0xCD, 0xAB,
			0x78, 0x56, 0x34, 0x12,
			0xEF, 0xCD, 0xAB, 0x89,
			0x08, 0x07, 0x06, 0x05, 0x04, 0x03, 0x02, 0x01,
		],
		"little endian is the raw host byte order"
	)

func test_big_endian_multi_width_bytes() -> void:
	var writer = memory_writer(64, BIG)
	writer.write_i8(-1)
	writer.write_i16(0x1234)
	writer.write_u16(0xABCD)
	writer.write_i32(0x12345678)
	writer.write_u32(0x89ABCDEF)
	writer.write_i64(0x0102030405060708)
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		[
			0xFF,
			0x12, 0x34,
			0xAB, 0xCD,
			0x12, 0x34, 0x56, 0x78,
			0x89, 0xAB, 0xCD, 0xEF,
			0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08,
		],
		"big endian is the byte-reversed host order; single bytes are unchanged"
	)

func test_native_endian_equals_little_on_x86_64() -> void:
	var native = memory_writer(64, NATIVE)
	var little = memory_writer(64, LITTLE)
	for writer in [native, little]:
		writer.write_i16(0x1234)
		writer.write_u32(0x11223344)
		writer.write_i64(-2)
		assert_no_error(writer)
	var native_bytes: PackedByteArray = finalize(native)
	var little_bytes: PackedByteArray = finalize(little)
	assert_bytes_eq(native_bytes, little_bytes, "NATIVE must equal LITTLE on a little-endian host")
	assert_bytes_eq(
		native_bytes,
		[
			0x34, 0x12,
			0x44, 0x33, 0x22, 0x11,
			0xFE, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
		]
	)



# exact wire bytes per width
func test_i8_exact_bytes() -> void:
	_assert_bytes("i8", 0, [0x00])
	_assert_bytes("i8", 1, [0x01])
	_assert_bytes("i8", -1, [0xFF])
	_assert_bytes("i8", -2, [0xFE])
	_assert_bytes("i8", 42, [0x2A])
	_assert_bytes("i8", 127, [0x7F])
	_assert_bytes("i8", -128, [0x80])

func test_u8_exact_bytes() -> void:
	_assert_bytes("u8", 0, [0x00])
	_assert_bytes("u8", 1, [0x01])
	_assert_bytes("u8", 42, [0x2A])
	_assert_bytes("u8", 128, [0x80])
	_assert_bytes("u8", 200, [0xC8])
	_assert_bytes("u8", 255, [0xFF])

func test_i16_exact_bytes() -> void:
	_assert_bytes("i16", 0, [0x00, 0x00])
	_assert_bytes("i16", 1, [0x01, 0x00])
	_assert_bytes("i16", -1, [0xFF, 0xFF])
	_assert_bytes("i16", -2, [0xFE, 0xFF])
	_assert_bytes("i16", 0x1234, [0x34, 0x12])
	_assert_bytes("i16", 32767, [0xFF, 0x7F])
	_assert_bytes("i16", -32768, [0x00, 0x80])

func test_u16_exact_bytes() -> void:
	_assert_bytes("u16", 0, [0x00, 0x00])
	_assert_bytes("u16", 1, [0x01, 0x00])
	_assert_bytes("u16", 0x1234, [0x34, 0x12])
	_assert_bytes("u16", 32768, [0x00, 0x80])
	_assert_bytes("u16", 0xBEEF, [0xEF, 0xBE])
	_assert_bytes("u16", 65535, [0xFF, 0xFF])

func test_i32_exact_bytes() -> void:
	_assert_bytes("i32", 0, [0x00, 0x00, 0x00, 0x00])
	_assert_bytes("i32", 1, [0x01, 0x00, 0x00, 0x00])
	_assert_bytes("i32", -1, [0xFF, 0xFF, 0xFF, 0xFF])
	_assert_bytes("i32", 0x12345678, [0x78, 0x56, 0x34, 0x12])
	_assert_bytes("i32", 2147483647, [0xFF, 0xFF, 0xFF, 0x7F])
	_assert_bytes("i32", -2147483648, [0x00, 0x00, 0x00, 0x80])

func test_u32_exact_bytes() -> void:
	_assert_bytes("u32", 0, [0x00, 0x00, 0x00, 0x00])
	_assert_bytes("u32", 1, [0x01, 0x00, 0x00, 0x00])
	_assert_bytes("u32", 0x12345678, [0x78, 0x56, 0x34, 0x12])
	_assert_bytes("u32", 0x80000000, [0x00, 0x00, 0x00, 0x80])
	_assert_bytes("u32", 4294967295, [0xFF, 0xFF, 0xFF, 0xFF])

func test_i64_exact_bytes() -> void:
	_assert_bytes("i64", 0, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])
	_assert_bytes("i64", 1, [0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])
	_assert_bytes("i64", -1, [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])
	_assert_bytes("i64", -2, [0xFE, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])
	_assert_bytes("i64", 0x0102030405060708, [0x08, 0x07, 0x06, 0x05, 0x04, 0x03, 0x02, 0x01])
	_assert_bytes("i64", I64_MIN, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x80])
	_assert_bytes("i64", I64_MAX, [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x7F])

func test_u64_exact_bytes() -> void:
	_assert_bytes("u64", 0, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])
	_assert_bytes("u64", 1, [0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])
	_assert_bytes("u64", 0x0102030405060708, [0x08, 0x07, 0x06, 0x05, 0x04, 0x03, 0x02, 0x01])
	_assert_bytes("u64", 0x7FFFFFFFFFFFFFFF, [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x7F])



# range checks
func test_signed_range_limits_are_accepted() -> void:
	var writer = memory_writer(64)
	writer.write_i8(-128)
	writer.write_i8(127)
	writer.write_i16(-32768)
	writer.write_i16(32767)
	writer.write_i32(-2147483648)
	writer.write_i32(2147483647)
	writer.write_i64(I64_MIN)
	writer.write_i64(I64_MAX)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 1 + 1 + 2 + 2 + 4 + 4 + 8 + 8)
	assert_eq(writer.get_total_bytes(), 30)

func test_unsigned_range_limits_are_accepted() -> void:
	var writer = memory_writer(64)
	writer.write_u8(0)
	writer.write_u8(255)
	writer.write_u16(0)
	writer.write_u16(65535)
	writer.write_u32(0)
	writer.write_u32(4294967295)
	writer.write_u64(0)
	writer.write_u64(-1)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 30)
	assert_eq(writer.get_total_bytes(), 30)
	assert_bytes_eq(
		finalize(writer),
		[
			0x00, 0xFF,
			0x00, 0x00, 0xFF, 0xFF,
			0x00, 0x00, 0x00, 0x00,
			0xFF, 0xFF, 0xFF, 0xFF,
			0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
			0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
		]
	)

func test_signed_out_of_range_is_rejected() -> void:
	_rejected("i8", 128, BinaryWriter.OUT_OF_RANGE_I8)
	_rejected("i8", -129, BinaryWriter.OUT_OF_RANGE_I8)
	_rejected("i16", 32768, BinaryWriter.OUT_OF_RANGE_I16)
	_rejected("i16", -32769, BinaryWriter.OUT_OF_RANGE_I16)
	_rejected("i32", 2147483648, BinaryWriter.OUT_OF_RANGE_I32)
	_rejected("i32", -2147483649, BinaryWriter.OUT_OF_RANGE_I32)

func test_unsigned_out_of_range_is_rejected() -> void:
	_rejected("u8", -1, BinaryWriter.OUT_OF_RANGE_U8)
	_rejected("u8", 256, BinaryWriter.OUT_OF_RANGE_U8)
	_rejected("u16", -1, BinaryWriter.OUT_OF_RANGE_U16)
	_rejected("u16", 65536, BinaryWriter.OUT_OF_RANGE_U16)
	_rejected("u32", -1, BinaryWriter.OUT_OF_RANGE_U32)
	_rejected("u32", 4294967296, BinaryWriter.OUT_OF_RANGE_U32)

func test_u64_has_no_range_check_negatives_are_twos_complement() -> void:
	# -1 is the maximal uint64 value
	_assert_bytes("u64", -1, [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])
	_assert_bytes("u64", -2, [0xFE, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])
	_assert_bytes("u64", I64_MIN, [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x80])
	_assert_bytes("u64", -1, [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF], BIG)
	_assert_bytes("u64", -2, [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFE], BIG)

func test_i64_has_no_range_check() -> void:
	var writer = memory_writer(64)
	writer.write_i64(I64_MIN)
	writer.write_i64(I64_MAX)
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		[
			0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x80,
			0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x7F,
		]
	)



# truncating writes
func test_truncate_i8_and_u8() -> void:
	_assert_bytes("i8", 200, [0xC8], LITTLE, true)
	_assert_bytes("i8", -129, [0x7F], LITTLE, true)
	_assert_bytes("i8", 511, [0xFF], LITTLE, true)
	_assert_bytes("u8", 300, [0x2C], LITTLE, true)
	_assert_bytes("u8", -1, [0xFF], LITTLE, true)
	_assert_bytes("u8", 256, [0x00], LITTLE, true)

func test_truncate_i16_and_u16() -> void:
	_assert_bytes("i16", 0x12345, [0x45, 0x23], LITTLE, true)
	_assert_bytes("i16", -32769, [0xFF, 0x7F], LITTLE, true)
	_assert_bytes("i16", 65535, [0xFF, 0xFF], LITTLE, true)
	_assert_bytes("u16", -1, [0xFF, 0xFF], LITTLE, true)
	_assert_bytes("u16", 65536, [0x00, 0x00], LITTLE, true)
	_assert_bytes("u16", 0x1ABCD, [0xCD, 0xAB], LITTLE, true)

func test_truncate_i32_and_u32() -> void:
	_assert_bytes("i32", 0x100000001, [0x01, 0x00, 0x00, 0x00], LITTLE, true)
	_assert_bytes("i32", 4294967296, [0x00, 0x00, 0x00, 0x00], LITTLE, true)
	_assert_bytes("i32", -2147483649, [0xFF, 0xFF, 0xFF, 0x7F], LITTLE, true)
	_assert_bytes("u32", -1, [0xFF, 0xFF, 0xFF, 0xFF], LITTLE, true)
	_assert_bytes("u32", 4294967296, [0x00, 0x00, 0x00, 0x00], LITTLE, true)
	_assert_bytes("u32", 0x1000000FF, [0xFF, 0x00, 0x00, 0x00], LITTLE, true)

func test_truncate_ignores_i64_and_u64_flags() -> void:
	# both 64-bit writers ignore truncate
	_assert_bytes("i64", -5, [0xFB, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF], LITTLE, true)
	_assert_bytes("u64", -1, [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF], LITTLE, true)

func test_truncate_true_sets_no_error_for_every_width() -> void:
	var writer = memory_writer(64)
	writer.write_i8(200, true)
	writer.write_u8(-1, true)
	writer.write_i16(40000, true)
	writer.write_u16(-1, true)
	writer.write_i32(4294967296, true)
	writer.write_u32(-1, true)
	writer.write_i64(-5, true)
	writer.write_u64(-1, true)
	assert_no_error(writer)
	assert_eq(int(writer.get_error()), BinaryWriter.NONE)
	assert_eq(writer.get_bytes_pending(), 30)

func test_truncate_false_rejects_what_truncate_true_accepts() -> void:
	var rejected = memory_writer(64)
	rejected.write_i8(200, false)
	assert_error(rejected, BinaryWriter.OUT_OF_RANGE_I8)
	assert_eq(rejected.get_total_bytes(), 0)

	var truncating = memory_writer(64)
	truncating.write_i8(200, true)
	assert_no_error(truncating)
	assert_bytes_eq(finalize(truncating), [0xC8])



# error state
func test_error_state_blocks_later_writes() -> void:
	var writer = memory_writer(64)
	writer.write_u8(0xAA)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.write_i8(1000, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	assert_eq(writer.get_bytes_pending(), 1, "rejected write must not add bytes")
	assert_eq(writer.get_total_bytes(), 1)
	writer.write_u8(0xBB) # ignored: writer already failed
	assert_eq(writer.get_bytes_pending(), 1, "valid write after an error must be ignored")
	assert_eq(writer.get_bytes_written(), 0)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	assert_bytes_eq(finalize(writer), [0xAA], "bytes buffered before the error are still flushed")

func test_valid_write_after_error_keeps_error() -> void:
	var writer = memory_writer(64)
	writer.write_u8(256, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	writer.write_u8(1)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8, "a valid write must not clear the error")
	assert_eq(writer.get_total_bytes(), 0)

func test_first_failing_check_wins() -> void:
	# the first error is kept
	var writer = memory_writer(64)
	writer.write_i8(200, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	writer.write_u16(70000, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	writer.write_i32(4294967296, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	writer.write_u8(256, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	assert_eq(writer.get_total_bytes(), 0)

func test_has_error_tracks_get_error() -> void:
	var writer = memory_writer(64)
	assert_false(writer.has_error())
	writer.write_i16(-32769, false)
	assert_true(writer.has_error())
	assert_eq(int(writer.get_error()), BinaryWriter.OUT_OF_RANGE_I16)



# mixed sequences
func test_mixed_sequence_byte_counts_and_bytes() -> void:
	var writer = memory_writer(16)
	assert_eq(writer.get_buffer_size(), 16)
	writer.write_u8(0xAB)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 1)

	writer.write_i16(-2)
	writer.write_i32(0x01020304)
	assert_eq(writer.get_bytes_pending(), 7)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 7)
	assert_eq(writer.get_sink().get_size(), 0, "nothing reaches the sink before a flush")

	writer.flush()
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 7)
	assert_eq(writer.get_total_bytes(), 7)
	assert_eq(writer.get_sink().get_size(), 7)

	writer.write_u64(0x0102030405060708)
	writer.write_i64(-1)
	assert_eq(writer.get_bytes_pending(), 16, "exactly filling the buffer stays pending")
	assert_eq(writer.get_bytes_written(), 7)
	assert_eq(writer.get_total_bytes(), 23)

	writer.write_u8(0xCD) # overflows -> flush first
	assert_eq(writer.get_bytes_written(), 23)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_total_bytes(), 24)
	assert_no_error(writer)

	assert_bytes_eq(
		finalize(writer),
		[
			0xAB,
			0xFE, 0xFF,
			0x04, 0x03, 0x02, 0x01,
			0x08, 0x07, 0x06, 0x05, 0x04, 0x03, 0x02, 0x01,
			0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
			0xCD,
		]
	)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 24)
	assert_eq(writer.get_total_bytes(), 24)

func test_rejected_write_preserves_existing_pending_bytes() -> void:
	var writer = memory_writer(16)
	writer.write_u8(0x11)
	writer.write_u16(0x2233)
	assert_eq(writer.get_bytes_pending(), 3)
	writer.write_u32(-1, false)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U32)
	assert_eq(writer.get_bytes_pending(), 3)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 3)
	assert_bytes_eq(finalize(writer), [0x11, 0x33, 0x22])
