extends "res://tests/framework.gd"

const I64_MIN := -9223372036854775807 - 1
const I64_MAX := 9223372036854775807

const LITTLE := 0
const BIG := 1
const NATIVE := 2

# helpers
func _write(value: int, int_format: int, truncate: bool = false, endian: int = LITTLE) -> PackedByteArray:
	var writer = memory_writer(64, endian)
	writer.write_int(value, int_format_with_truncate(int_format, truncate))
	assert_no_error(writer, "write_int(%s, %s, %s) must not report an error" % [str(value), str(truncate), str(int_format)])
	return finalize(writer)

func _assert_bytes(value: int, int_format: int, expected: Array, truncate: bool = false, endian: int = LITTLE) -> void:
	assert_bytes_eq(
		_write(value, int_format, truncate, endian),
		expected,
		"write_int(%s, %s, %s, endian %s)" % [str(value), str(truncate), str(int_format), str(endian)]
	)

func _assert_bytes_be(value: int, int_format: int, expected: Array) -> void:
	_assert_bytes(value, int_format, expected, false, BIG)

func _rejected(value: int, int_format: int, expected_error: int) -> void:
	var writer = memory_writer(64)
	writer.write_int(value, (int_format) | BinaryWriter.INT_NO_TRUNCATE)
	assert_error(writer, expected_error, "write_int(%s, (%s) | BinaryWriter.INT_NO_TRUNCATE) must be rejected" % [str(value), str(int_format)])
	assert_eq(writer.get_bytes_written(), 0, "a rejected write must not reach the sink")
	assert_eq(writer.get_bytes_pending(), 0, "a rejected write must not buffer bytes")
	assert_eq(writer.get_total_bytes(), 0, "a rejected write must not count bytes")

func _expect_unknown_format(value: int, int_format: int) -> void:
	var writer = memory_writer(64, BIG)
	writer.write_int(value, (int_format) | BinaryWriter.INT_NO_TRUNCATE)
	assert_error(writer, BinaryWriter.UNKNOWN_INT_FORMAT, "int_format %s must be rejected" % str(int_format))
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 0)
	assert_eq(int(writer.get_endian()), BIG, "the invalid format must not change the endian")
	assert_true(writer.has_error())
	# failed writer keeps ignoring later writes
	writer.write_int(1, ((BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_eq(writer.get_total_bytes(), 0)
	assert_error(writer, BinaryWriter.UNKNOWN_INT_FORMAT)



# defaults
func test_default_writer_is_little_endian_and_i64() -> void:
	var writer = BinaryWriter.new()
	assert_eq(writer.get_buffer_size(), 8 * 1024 * 1024)
	assert_eq(int(writer.get_endian()), LITTLE)
	assert_eq(int(writer.get_error()), BinaryWriter.NONE)
	writer.write_int(0x1234)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 8, "the default format is INT_I64")
	assert_bytes_eq(finalize(writer), [0x34, 0x12, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])

func test_default_format_matches_explicit_i64() -> void:
	var omitted = memory_writer(64)
	omitted.write_int(0x0102030405060708)
	assert_no_error(omitted)
	var omitted_bytes: PackedByteArray = finalize(omitted)

	var explicit = memory_writer(64)
	explicit.write_int(0x0102030405060708, ((BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_no_error(explicit)
	assert_bytes_eq(omitted_bytes, finalize(explicit))
	assert_bytes_eq(omitted_bytes, [0x08, 0x07, 0x06, 0x05, 0x04, 0x03, 0x02, 0x01])

	# default format writes the full 8 bytes instead of truncating
	var wide = memory_writer(64)
	wide.write_int(200)
	assert_no_error(wide)
	assert_bytes_eq(finalize(wide), [0xC8, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])



# exact bytes
func test_i8_exact_bytes() -> void:
	_assert_bytes(0, (BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), [0x00])
	_assert_bytes(1, (BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), [0x01])
	_assert_bytes(-1, (BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), [0xFF])
	_assert_bytes(42, (BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), [0x2A])
	_assert_bytes(127, (BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), [0x7F])
	_assert_bytes(-128, (BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), [0x80])

func test_u8_exact_bytes() -> void:
	_assert_bytes(0, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE), [0x00])
	_assert_bytes(1, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE), [0x01])
	_assert_bytes(128, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE), [0x80])
	_assert_bytes(200, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE), [0xC8])
	_assert_bytes(255, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE), [0xFF])

func test_i16_exact_bytes() -> void:
	_assert_bytes(0, (BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x00])
	_assert_bytes(1, (BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), [0x01, 0x00])
	_assert_bytes(-1, (BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF])
	_assert_bytes(-2, (BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), [0xFE, 0xFF])
	_assert_bytes(0x1234, (BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), [0x34, 0x12])
	_assert_bytes(32767, (BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0x7F])
	_assert_bytes(-32768, (BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x80])

func test_u16_exact_bytes() -> void:
	_assert_bytes(0, (BinaryWriter.U16 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x00])
	_assert_bytes(1, (BinaryWriter.U16 | BinaryWriter.INT_NO_TRUNCATE), [0x01, 0x00])
	_assert_bytes(0x1234, (BinaryWriter.U16 | BinaryWriter.INT_NO_TRUNCATE), [0x34, 0x12])
	_assert_bytes(32768, (BinaryWriter.U16 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x80])
	_assert_bytes(0xBEEF, (BinaryWriter.U16 | BinaryWriter.INT_NO_TRUNCATE), [0xEF, 0xBE])
	_assert_bytes(65535, (BinaryWriter.U16 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF])

func test_i32_exact_bytes() -> void:
	_assert_bytes(0, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x00, 0x00, 0x00])
	_assert_bytes(1, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), [0x01, 0x00, 0x00, 0x00])
	_assert_bytes(-1, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF, 0xFF, 0xFF])
	_assert_bytes(0x12345678, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), [0x78, 0x56, 0x34, 0x12])
	_assert_bytes(2147483647, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF, 0xFF, 0x7F])
	_assert_bytes(-2147483648, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x00, 0x00, 0x80])

func test_u32_exact_bytes() -> void:
	_assert_bytes(0, (BinaryWriter.U32 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x00, 0x00, 0x00])
	_assert_bytes(1, (BinaryWriter.U32 | BinaryWriter.INT_NO_TRUNCATE), [0x01, 0x00, 0x00, 0x00])
	_assert_bytes(0x12345678, (BinaryWriter.U32 | BinaryWriter.INT_NO_TRUNCATE), [0x78, 0x56, 0x34, 0x12])
	_assert_bytes(0x80000000, (BinaryWriter.U32 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x00, 0x00, 0x80])
	_assert_bytes(4294967295, (BinaryWriter.U32 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF, 0xFF, 0xFF])

func test_i64_exact_bytes() -> void:
	_assert_bytes(0, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])
	_assert_bytes(1, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), [0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])
	_assert_bytes(-1, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])
	_assert_bytes(0x0102030405060708, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), [0x08, 0x07, 0x06, 0x05, 0x04, 0x03, 0x02, 0x01])
	_assert_bytes(I64_MIN, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x80])
	_assert_bytes(I64_MAX, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x7F])

func test_u64_exact_bytes() -> void:
	_assert_bytes(0, (BinaryWriter.U64 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])
	_assert_bytes(1, (BinaryWriter.U64 | BinaryWriter.INT_NO_TRUNCATE), [0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])
	_assert_bytes(0x0102030405060708, (BinaryWriter.U64 | BinaryWriter.INT_NO_TRUNCATE), [0x08, 0x07, 0x06, 0x05, 0x04, 0x03, 0x02, 0x01])
	_assert_bytes(I64_MAX, (BinaryWriter.U64 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x7F])



# range checks
func test_i8_range_validation() -> void:
	_assert_bytes(-128, (BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), [0x80])
	_assert_bytes(127, (BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), [0x7F])
	_rejected(128, (BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.OUT_OF_RANGE_I8)
	_rejected(-129, (BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.OUT_OF_RANGE_I8)

func test_u8_range_validation() -> void:
	_assert_bytes(0, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE), [0x00])
	_assert_bytes(255, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE), [0xFF])
	_rejected(-1, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.OUT_OF_RANGE_U8)
	_rejected(256, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.OUT_OF_RANGE_U8)

func test_i16_range_validation() -> void:
	_assert_bytes(-32768, (BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x80])
	_assert_bytes(32767, (BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0x7F])
	_rejected(32768, (BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.OUT_OF_RANGE_I16)
	_rejected(-32769, (BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.OUT_OF_RANGE_I16)

func test_u16_range_validation() -> void:
	_assert_bytes(0, (BinaryWriter.U16 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x00])
	_assert_bytes(65535, (BinaryWriter.U16 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF])
	_rejected(-1, (BinaryWriter.U16 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.OUT_OF_RANGE_U16)
	_rejected(65536, (BinaryWriter.U16 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.OUT_OF_RANGE_U16)

func test_i32_range_validation() -> void:
	_assert_bytes(-2147483648, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x00, 0x00, 0x80])
	_assert_bytes(2147483647, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF, 0xFF, 0x7F])
	_rejected(2147483648, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.OUT_OF_RANGE_I32)
	_rejected(-2147483649, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.OUT_OF_RANGE_I32)

func test_u32_range_validation() -> void:
	_assert_bytes(0, (BinaryWriter.U32 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x00, 0x00, 0x00])
	_assert_bytes(4294967295, (BinaryWriter.U32 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF, 0xFF, 0xFF])
	_rejected(-1, (BinaryWriter.U32 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.OUT_OF_RANGE_U32)
	_rejected(4294967296, (BinaryWriter.U32 | BinaryWriter.INT_NO_TRUNCATE), BinaryWriter.OUT_OF_RANGE_U32)

func test_i64_accepts_full_int64_range() -> void:
	var writer = memory_writer(64)
	writer.write_int(I64_MIN, ((BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	writer.write_int(I64_MAX, ((BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 16)
	assert_bytes_eq(
		finalize(writer),
		[
			0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x80,
			0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x7F,
		]
	)

func test_u64_accepts_any_int64_input() -> void:
	var writer = memory_writer(64)
	writer.write_int(-1, ((BinaryWriter.U64 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	writer.write_int(-2, ((BinaryWriter.U64 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	writer.write_int(I64_MIN, ((BinaryWriter.U64 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 24)



# truncating writes
func test_truncate_casts_every_width() -> void:
	_assert_bytes(200, (BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), [0xC8], true)
	_assert_bytes(-129, (BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE), [0x7F], true)
	_assert_bytes(300, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE), [0x2C], true)
	_assert_bytes(-1, (BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE), [0xFF], true)
	_assert_bytes(0x12345, (BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), [0x45, 0x23], true)
	_assert_bytes(-32769, (BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0x7F], true)
	_assert_bytes(65535, (BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF], true)
	_assert_bytes(-1, (BinaryWriter.U16 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF], true)
	_assert_bytes(65536, (BinaryWriter.U16 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x00], true)
	_assert_bytes(0x1ABCD, (BinaryWriter.U16 | BinaryWriter.INT_NO_TRUNCATE), [0xCD, 0xAB], true)
	_assert_bytes(0x100000001, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), [0x01, 0x00, 0x00, 0x00], true)
	_assert_bytes(4294967296, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x00, 0x00, 0x00], true)
	_assert_bytes(-2147483649, (BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF, 0xFF, 0x7F], true)
	_assert_bytes(-1, (BinaryWriter.U32 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF, 0xFF, 0xFF], true)
	_assert_bytes(4294967296, (BinaryWriter.U32 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x00, 0x00, 0x00], true)
	_assert_bytes(0x1000000FF, (BinaryWriter.U32 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0x00, 0x00, 0x00], true)

func test_truncate_64bit_is_noop() -> void:
	_assert_bytes(-5, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), [0xFB, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF], true)
	_assert_bytes(-1, (BinaryWriter.U64 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF], true)

func test_truncate_true_sets_no_error_for_all_formats() -> void:
	var writer = memory_writer(64)
	writer.write_int(200, BinaryWriter.I8)
	writer.write_int(-1, BinaryWriter.U8)
	writer.write_int(40000, BinaryWriter.I16)
	writer.write_int(-1, BinaryWriter.U16)
	writer.write_int(4294967296, BinaryWriter.I32)
	writer.write_int(-1, BinaryWriter.U32)
	writer.write_int(-5, BinaryWriter.I64)
	writer.write_int(-1, BinaryWriter.U64)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 1 + 1 + 2 + 2 + 4 + 4 + 8 + 8)
	assert_eq(writer.get_total_bytes(), 30)


func test_big_endian_multi_width_bytes() -> void:
	var writer = memory_writer(64, BIG)
	writer.write_int(0x1234, ((BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	writer.write_int(0xABCD, ((BinaryWriter.U16 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	writer.write_int(0x12345678, ((BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	writer.write_int(0x89ABCDEF, ((BinaryWriter.U32 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	writer.write_int(0x0102030405060708, ((BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	writer.write_int(-2, ((BinaryWriter.U64 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	writer.write_int(-1, ((BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	writer.write_int(0x7F, ((BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		[
			0x12, 0x34,
			0xAB, 0xCD,
			0x12, 0x34, 0x56, 0x78,
			0x89, 0xAB, 0xCD, 0xEF,
			0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08,
			0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFE,
			0xFF,
			0x7F,
		],
		"big endian reverses multi-byte values; single bytes are unchanged"
	)

func test_native_endian_matches_little() -> void:
	var native = memory_writer(64, NATIVE)
	var little = memory_writer(64, LITTLE)
	for writer in [native, little]:
		writer.write_int(0x1234, ((BinaryWriter.I16 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
		writer.write_int(0x11223344, ((BinaryWriter.U32 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
		writer.write_int(-2, ((BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
		assert_no_error(writer)
	assert_eq(int(native.get_endian()), NATIVE)
	var native_bytes: PackedByteArray = finalize(native)
	assert_bytes_eq(native_bytes, finalize(little), "native endian equals little on this host")
	assert_bytes_eq(
		native_bytes,
		[
			0x34, 0x12,
			0x44, 0x33, 0x22, 0x11,
			0xFE, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
		]
	)

func test_u64_negative_twos_complement_little_endian() -> void:
	_assert_bytes(-1, (BinaryWriter.U64 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])
	_assert_bytes(-2, (BinaryWriter.U64 | BinaryWriter.INT_NO_TRUNCATE), [0xFE, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])
	_assert_bytes(I64_MIN, (BinaryWriter.U64 | BinaryWriter.INT_NO_TRUNCATE), [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x80])

func test_u64_negative_twos_complement_big_endian() -> void:
	_assert_bytes_be(-1, (BinaryWriter.U64 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])
	_assert_bytes_be(-2, (BinaryWriter.U64 | BinaryWriter.INT_NO_TRUNCATE), [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFE])
	_assert_bytes_be(I64_MIN, (BinaryWriter.U64 | BinaryWriter.INT_NO_TRUNCATE), [0x80, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])



# invalid formats
func test_invalid_int_formats_are_rejected() -> void:
	for int_format in [16, 17, 255, -1]:
		_expect_unknown_format(0x1234, int_format)

func test_invalid_format_after_error_keeps_first_error() -> void:
	var writer = memory_writer(64)
	writer.write_int(128, ((BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	writer.write_int(1, (16) | BinaryWriter.INT_NO_TRUNCATE)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8, "the first error is kept")
	writer.write_int(1, (-1) | BinaryWriter.INT_NO_TRUNCATE)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	assert_eq(writer.get_total_bytes(), 0)



# error state
func test_sticky_range_errors() -> void:
	var writer = memory_writer(64)
	writer.write_int(128, ((BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	writer.write_int(70000, ((BinaryWriter.U16 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8, "a later failure must not overwrite the first error")
	writer.write_int(4294967296, ((BinaryWriter.I32 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	writer.write_int(-1, ((BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	assert_eq(writer.get_total_bytes(), 0)

func test_valid_write_after_error_is_ignored() -> void:
	var writer = memory_writer(64)
	writer.write_int(-129, ((BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	writer.write_int(1)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	assert_eq(writer.get_total_bytes(), 0)
	assert_true(writer.has_error())

func test_pending_bytes_before_error_still_flush() -> void:
	var writer = memory_writer(64)
	writer.write_int(0xAA, ((BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.write_int(128, ((BinaryWriter.I8 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.write_int(0xBB, ((BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_eq(writer.get_bytes_pending(), 1, "writes after the error are ignored")
	assert_bytes_eq(finalize(writer), [0xAA])
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_I8)



# buffer accounting
func test_small_buffer_accounting() -> void:
	var writer = memory_writer(4)
	writer.write_int(0x11223344, ((BinaryWriter.U32 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_eq(writer.get_bytes_pending(), 4, "an exact buffer fill stays pending")
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 4)
	assert_eq(writer.get_sink().get_size(), 0)

	writer.write_int(0x55, ((BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_eq(writer.get_bytes_written(), 4)
	assert_eq(writer.get_bytes_pending(), 1)
	assert_eq(writer.get_total_bytes(), 5)
	assert_eq(writer.get_sink().get_size(), 4)
	assert_bytes_eq(finalize(writer), [0x44, 0x33, 0x22, 0x11, 0x55])
	assert_eq(writer.get_bytes_written(), 5)
	assert_no_error(writer)

func test_oversized_write_goes_directly_to_sink() -> void:
	var writer = memory_writer(2)
	writer.write_int(0x11223344, ((BinaryWriter.U32 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_eq(writer.get_bytes_pending(), 0, "a write larger than the buffer is not buffered")
	assert_eq(writer.get_bytes_written(), 4)
	assert_eq(writer.get_total_bytes(), 4)
	assert_bytes_eq(writer.get_sink().get_data(), [0x44, 0x33, 0x22, 0x11])

	writer.write_int(0xBEEF, ((BinaryWriter.U16 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_eq(writer.get_bytes_pending(), 2)
	assert_bytes_eq(finalize(writer), [0x44, 0x33, 0x22, 0x11, 0xEF, 0xBE])
	assert_eq(writer.get_bytes_written(), 6)

func test_zero_buffer_writes_directly() -> void:
	var writer = memory_writer(0)
	writer.write_int(-1, ((BinaryWriter.U64 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 8)
	assert_bytes_eq(writer.get_sink().get_data(), [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])

	writer.write_int(0x7F, ((BinaryWriter.U8 | BinaryWriter.INT_NO_TRUNCATE)) | BinaryWriter.INT_NO_TRUNCATE)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 9)
	assert_bytes_eq(writer.get_sink().get_data(), [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x7F])
	assert_no_error(writer)
