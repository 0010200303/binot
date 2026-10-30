extends "res://tests/framework.gd"

# tags written by the dedicated packed-array writers (BinaryWriter::Type)
const TAG_PACKED_BYTE := 40
const TAG_PACKED_INT32 := 41
const TAG_PACKED_INT64 := 42
const TAG_PACKED_FLOAT32 := 43
const TAG_PACKED_FLOAT64 := 44
const TAG_PACKED_STRING := 45
const TAG_PACKED_VECTOR2 := 46
const TAG_PACKED_VECTOR3 := 47
const TAG_PACKED_COLOR := 48
const TAG_PACKED_VECTOR4 := 49


# helpers
func _bytes(parts: Array) -> PackedByteArray:
	var out := PackedByteArray()
	for part in parts:
		out.append_array(PackedByteArray(part))
	return out

func _le(value: int, width: int) -> Array:
	var out: Array = []
	for i in width:
		out.append((value >> (8 * i)) & 0xFF)
	return out

func _prefix(count: int, kind: int, big: bool = false) -> Array:
	var widths := {
		BinaryWriter.U8: 1,
		BinaryWriter.U16: 2,
		BinaryWriter.U32: 4,
		BinaryWriter.U64: 8,
	}
	var out := _le(count, widths[kind])
	if big:
		out.reverse()
	return out

func _raw(value) -> Array:
	return Array(value.to_byte_array())

func _utf8(text: String) -> Array:
	return Array(text.to_utf8_buffer())

func _packed_string_payload(values: Array, kind: int, big: bool = false) -> Array:
	var out: Array = []
	for text in values:
		var encoded = text.to_utf8_buffer()
		out.append_array(_prefix(encoded.size(), kind, big))
		out.append_array(Array(encoded))
	return out



# packed byte array
func test_packed_byte_array_default_wire_bytes() -> void:
	var payload := PackedByteArray([0x00, 0x01, 0x7F, 0xFE, 0xFF])
	var writer = memory_writer(64)
	writer.write_packed_byte_array(payload)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U64), [TAG_PACKED_BYTE], payload,
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_packed_byte_array_length_kinds() -> void:
	var payload := PackedByteArray([1, 2, 3])
	for kind in [BinaryWriter.U8, BinaryWriter.U16, BinaryWriter.U32, BinaryWriter.U64]:
		var writer = memory_writer(64)
		writer.write_packed_byte_array(payload, kind)
		assert_no_error(writer)
		var expected := _bytes([
			_prefix(payload.size(), kind), [TAG_PACKED_BYTE], payload,
		])
		assert_bytes_eq(finalize(writer), expected, "byte array kind %d" % kind)

func test_packed_byte_array_empty() -> void:
	var writer = memory_writer(64)
	writer.write_packed_byte_array(PackedByteArray())
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([_prefix(0, BinaryWriter.U64), [TAG_PACKED_BYTE]])
	)

	var short_writer = memory_writer(64)
	short_writer.write_packed_byte_array(PackedByteArray(), BinaryWriter.U8)
	assert_no_error(short_writer)
	assert_bytes_eq(
		finalize(short_writer), [0x00, TAG_PACKED_BYTE],
		"empty array still writes the type tag"
	)

func test_packed_byte_array_big_endian_prefix_only() -> void:
	var payload := PackedByteArray([0xAA, 0xBB, 0xCC])
	var writer = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	writer.write_packed_byte_array(payload, BinaryWriter.U16)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U16, true), [TAG_PACKED_BYTE], payload,
	])
	assert_bytes_eq(finalize(writer), expected, "raw byte payload ignores endian")

func test_packed_byte_array_count_boundaries() -> void:
	var payload255 := PackedByteArray()
	payload255.resize(255)
	var writer = memory_writer(1024)
	writer.write_packed_byte_array(payload255, BinaryWriter.U8)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 1 + 1 + 255)

	var payload256 := PackedByteArray()
	payload256.resize(256)
	var failing = memory_writer(1024)
	failing.write_packed_byte_array(payload256, BinaryWriter.U8)
	assert_error(failing, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(failing.get_total_bytes(), 0)
	assert_bytes_eq(finalize(failing), [])

func test_packed_byte_array_large_payload() -> void:
	var payload := PackedByteArray()
	for i in 1000:
		payload.append((i * 7) & 0xFF)
	var writer = memory_writer(64)
	writer.write_packed_byte_array(payload, BinaryWriter.U16)
	assert_no_error(writer)
	var data := finalize(writer)
	assert_eq(data.size(), 2 + 1 + payload.size())
	assert_bytes_eq(data.slice(3), payload)
	assert_bytes_eq(data.slice(0, 2), _bytes([_prefix(1000, BinaryWriter.U16)]))



# packed int32 array
func test_packed_int32_array_default_wire_bytes() -> void:
	var payload := PackedInt32Array([0, 1, -1, 2147483647, -2147483648])
	var writer = memory_writer(64)
	writer.write_packed_int32_array(payload)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U64), [TAG_PACKED_INT32],
		Array(payload.to_byte_array()),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)
	assert_eq(expected.size(), 8 + 1 + payload.size() * 4)

func test_packed_int32_array_length_kinds() -> void:
	var payload := PackedInt32Array([1, -2, 3])
	for kind in [BinaryWriter.U8, BinaryWriter.U16, BinaryWriter.U32, BinaryWriter.U64]:
		var writer = memory_writer(64)
		writer.write_packed_int32_array(payload, kind)
		assert_no_error(writer)
		var expected := _bytes([
			_prefix(payload.size(), kind), [TAG_PACKED_INT32],
			Array(payload.to_byte_array()),
		])
		assert_bytes_eq(finalize(writer), expected, "int32 array kind %d" % kind)

func test_packed_int32_array_empty() -> void:
	var writer = memory_writer(64)
	writer.write_packed_int32_array(PackedInt32Array())
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([_prefix(0, BinaryWriter.U64), [TAG_PACKED_INT32]])
	)

func test_packed_int32_array_payload_is_raw_host_order() -> void:
	# the int32 payload is a raw memory copy; a big-endian writer only swaps the
	# length prefix, not the elements
	var payload := PackedInt32Array([1, -2])
	var writer = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	writer.write_packed_int32_array(payload, BinaryWriter.U16)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U16, true), [TAG_PACKED_INT32],
		Array(payload.to_byte_array()),
	])
	assert_bytes_eq(finalize(writer), expected)

func test_packed_int32_array_count_is_element_count() -> void:
	var payload := PackedInt32Array([10, 20, 30])
	var writer = memory_writer(64)
	writer.write_packed_int32_array(payload, BinaryWriter.U8)
	assert_no_error(writer)
	var data := finalize(writer)
	assert_eq(data[0], 3, "the prefix counts elements, not bytes")
	assert_eq(data[1], TAG_PACKED_INT32)
	assert_eq(data.size(), 1 + 1 + 3 * 4)

func test_packed_int32_array_count_boundaries() -> void:
	var payload255 := PackedInt32Array()
	payload255.resize(255)
	var writer = memory_writer(2048)
	writer.write_packed_int32_array(payload255, BinaryWriter.U8)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 1 + 1 + 255 * 4)

	var payload256 := PackedInt32Array()
	payload256.resize(256)
	var failing = memory_writer(2048)
	failing.write_packed_int32_array(payload256, BinaryWriter.U8)
	assert_error(failing, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(failing.get_total_bytes(), 0)
	assert_bytes_eq(finalize(failing), [])



# shared behaviour
func test_default_length_kind_is_u64() -> void:
	var bytes_writer = memory_writer(64)
	bytes_writer.write_packed_byte_array(PackedByteArray([1, 2]))
	var bytes_explicit = memory_writer(64)
	bytes_explicit.write_packed_byte_array(PackedByteArray([1, 2]), BinaryWriter.U64)
	assert_bytes_eq(finalize(bytes_writer), finalize(bytes_explicit))

	var ints_writer = memory_writer(64)
	ints_writer.write_packed_int32_array(PackedInt32Array([1, 2]))
	var ints_explicit = memory_writer(64)
	ints_explicit.write_packed_int32_array(PackedInt32Array([1, 2]), BinaryWriter.U64)
	assert_bytes_eq(finalize(ints_writer), finalize(ints_explicit))

func test_packed_type_tag_values() -> void:
	assert_eq(TAG_PACKED_BYTE, 40)
	assert_eq(TAG_PACKED_INT32, 41)

	var bytes_writer = memory_writer(64)
	bytes_writer.write_packed_byte_array(PackedByteArray([1]), BinaryWriter.U8)
	assert_eq(finalize(bytes_writer)[1], TAG_PACKED_BYTE)

	var ints_writer = memory_writer(64)
	ints_writer.write_packed_int32_array(PackedInt32Array([1]), BinaryWriter.U8)
	assert_eq(finalize(ints_writer)[1], TAG_PACKED_INT32)

func test_invalid_length_kind_rejected() -> void:
	for bad_kind in [4, 5, 255, -1]:
		var bytes_writer = memory_writer(64)
		bytes_writer.write_packed_byte_array(PackedByteArray([1]), bad_kind)
		assert_error(bytes_writer, BinaryWriter.UNKNOWN_LENGTH_KIND)
		assert_eq(bytes_writer.get_total_bytes(), 0)
		assert_bytes_eq(finalize(bytes_writer), [])

		var ints_writer = memory_writer(64)
		ints_writer.write_packed_int32_array(PackedInt32Array([1]), bad_kind)
		assert_error(ints_writer, BinaryWriter.UNKNOWN_LENGTH_KIND)
		assert_eq(ints_writer.get_total_bytes(), 0)
		assert_bytes_eq(finalize(ints_writer), [])

func test_invalid_length_kind_error_is_sticky() -> void:
	var writer = memory_writer(64)
	writer.write_packed_byte_array(PackedByteArray([1]), 9)
	assert_error(writer, BinaryWriter.UNKNOWN_LENGTH_KIND)
	writer.write_packed_int32_array(PackedInt32Array([2]))
	writer.write_u8(3)
	assert_error(writer, BinaryWriter.UNKNOWN_LENGTH_KIND)
	assert_eq(writer.get_total_bytes(), 0)

func test_packed_writes_interleave_with_other_writes() -> void:
	var writer = memory_writer(64)
	writer.write_u8(0xAA)
	writer.write_packed_byte_array(PackedByteArray([1, 2]), BinaryWriter.U8)
	writer.write_u16(0xBBCC)
	writer.write_packed_int32_array(PackedInt32Array([3]), BinaryWriter.U8)
	assert_no_error(writer)
	var expected := _bytes([
		[0xAA],
		_prefix(2, BinaryWriter.U8), [TAG_PACKED_BYTE], [1, 2],
		_le(0xBBCC, 2),
		_prefix(1, BinaryWriter.U8), [TAG_PACKED_INT32], _le(3, 4),
	])
	assert_bytes_eq(finalize(writer), expected)

func test_packed_writes_with_tiny_and_zero_buffers() -> void:
	var payload := PackedByteArray([1, 2, 3, 4, 5])
	var tiny = memory_writer(2)
	tiny.write_packed_byte_array(payload, BinaryWriter.U8)
	assert_no_error(tiny)
	assert_eq(tiny.get_bytes_pending(), 0)
	assert_eq(tiny.get_bytes_written(), 1 + 1 + payload.size())

	var zero = memory_writer(0)
	zero.write_packed_int32_array(PackedInt32Array([7, 8]), BinaryWriter.U8)
	assert_no_error(zero)
	assert_eq(zero.get_bytes_pending(), 0)
	assert_eq(zero.get_bytes_written(), 1 + 1 + 2 * 4)
	assert_eq(zero.get_buffer_size(), 0)
	assert_bytes_eq(
		finalize(zero),
		_bytes([
			_prefix(2, BinaryWriter.U8), [TAG_PACKED_INT32],
			_le(7, 4), _le(8, 4),
		])
	)



# packed int64 array
func test_packed_int64_array_default_wire_bytes() -> void:
	var min_i64: int = -9223372036854775807 - 1
	var payload := PackedInt64Array([0, 1, -1, 9223372036854775807, min_i64])
	var writer = memory_writer(64)
	writer.write_packed_int64_array(payload)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U64), [TAG_PACKED_INT64], _raw(payload),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)
	assert_eq(expected.size(), 8 + 1 + payload.size() * 8)

func test_packed_int64_array_length_kinds() -> void:
	var payload := PackedInt64Array([1, -2, 3])
	for kind in [BinaryWriter.U8, BinaryWriter.U16, BinaryWriter.U32, BinaryWriter.U64]:
		var writer = memory_writer(64)
		writer.write_packed_int64_array(payload, kind)
		assert_no_error(writer)
		var expected := _bytes([
			_prefix(payload.size(), kind), [TAG_PACKED_INT64], _raw(payload),
		])
		assert_bytes_eq(finalize(writer), expected, "int64 array kind %d" % kind)

func test_packed_int64_array_empty() -> void:
	var writer = memory_writer(64)
	writer.write_packed_int64_array(PackedInt64Array())
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([_prefix(0, BinaryWriter.U64), [TAG_PACKED_INT64]])
	)

	var short_writer = memory_writer(64)
	short_writer.write_packed_int64_array(PackedInt64Array(), BinaryWriter.U8)
	assert_no_error(short_writer)
	assert_bytes_eq(
		finalize(short_writer), [0x00, TAG_PACKED_INT64],
		"empty array still writes the type tag"
	)

func test_packed_int64_array_big_endian_prefix_only() -> void:
	var payload := PackedInt64Array([1, -2])
	var writer = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	writer.write_packed_int64_array(payload, BinaryWriter.U16)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U16, true), [TAG_PACKED_INT64], _raw(payload),
	])
	assert_bytes_eq(finalize(writer), expected, "raw int64 payload ignores endian")



# packed float32 array
func test_packed_float32_array_default_wire_bytes() -> void:
	var payload := PackedFloat32Array([0.0, 1.5, -2.5, INF, -INF])
	var writer = memory_writer(64)
	writer.write_packed_float32_array(payload)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U64), [TAG_PACKED_FLOAT32], _raw(payload),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)
	assert_eq(expected.size(), 8 + 1 + payload.size() * 4)

func test_packed_float32_array_length_kinds() -> void:
	var payload := PackedFloat32Array([1.5, -2.5])
	for kind in [BinaryWriter.U8, BinaryWriter.U16, BinaryWriter.U32, BinaryWriter.U64]:
		var writer = memory_writer(64)
		writer.write_packed_float32_array(payload, kind)
		assert_no_error(writer)
		var expected := _bytes([
			_prefix(payload.size(), kind), [TAG_PACKED_FLOAT32], _raw(payload),
		])
		assert_bytes_eq(finalize(writer), expected, "float32 array kind %d" % kind)

func test_packed_float32_array_empty() -> void:
	var writer = memory_writer(64)
	writer.write_packed_float32_array(PackedFloat32Array())
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([_prefix(0, BinaryWriter.U64), [TAG_PACKED_FLOAT32]])
	)

func test_packed_float32_array_big_endian_prefix_only() -> void:
	var payload := PackedFloat32Array([1.5, -2.5])
	var writer = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	writer.write_packed_float32_array(payload, BinaryWriter.U32)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U32, true), [TAG_PACKED_FLOAT32], _raw(payload),
	])
	assert_bytes_eq(finalize(writer), expected, "raw float32 payload ignores endian")



# packed float64 array
func test_packed_float64_array_default_wire_bytes() -> void:
	var payload := PackedFloat64Array([0.0, 1.5, -2.5, NAN, INF])
	var writer = memory_writer(64)
	writer.write_packed_float64_array(payload)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U64), [TAG_PACKED_FLOAT64], _raw(payload),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)
	assert_eq(expected.size(), 8 + 1 + payload.size() * 8)

func test_packed_float64_array_length_kinds() -> void:
	var payload := PackedFloat64Array([1.5, -2.5])
	for kind in [BinaryWriter.U8, BinaryWriter.U16, BinaryWriter.U32, BinaryWriter.U64]:
		var writer = memory_writer(64)
		writer.write_packed_float64_array(payload, kind)
		assert_no_error(writer)
		var expected := _bytes([
			_prefix(payload.size(), kind), [TAG_PACKED_FLOAT64], _raw(payload),
		])
		assert_bytes_eq(finalize(writer), expected, "float64 array kind %d" % kind)

func test_packed_float64_array_empty() -> void:
	var writer = memory_writer(64)
	writer.write_packed_float64_array(PackedFloat64Array())
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([_prefix(0, BinaryWriter.U64), [TAG_PACKED_FLOAT64]])
	)

func test_packed_float64_array_count_boundaries() -> void:
	var payload255 := PackedFloat64Array()
	payload255.resize(255)
	var writer = memory_writer(1024)
	writer.write_packed_float64_array(payload255, BinaryWriter.U8)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 1 + 1 + 255 * 8)

	var payload256 := PackedFloat64Array()
	payload256.resize(256)
	var failing = memory_writer(2048)
	failing.write_packed_float64_array(payload256, BinaryWriter.U8)
	assert_error(failing, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(failing.get_total_bytes(), 0)
	assert_bytes_eq(finalize(failing), [])

func test_packed_float64_array_big_endian_prefix_only() -> void:
	var payload := PackedFloat64Array([1.5, -2.5])
	var writer = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	writer.write_packed_float64_array(payload, BinaryWriter.U16)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U16, true), [TAG_PACKED_FLOAT64], _raw(payload),
	])
	assert_bytes_eq(finalize(writer), expected, "raw float64 payload ignores endian")



# packed string array
func test_packed_string_array_default_wire_bytes() -> void:
	var payload := PackedStringArray(["", "a", "é", "😀"])
	var writer = memory_writer(128)
	writer.write_packed_string_utf8_array(payload)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U64), [TAG_PACKED_STRING],
		_packed_string_payload(Array(payload), BinaryWriter.U64),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_packed_string_array_length_kinds() -> void:
	var payload := PackedStringArray(["a", "bc"])
	for kind in [BinaryWriter.U8, BinaryWriter.U16, BinaryWriter.U32, BinaryWriter.U64]:
		var writer = memory_writer(128)
		writer.write_packed_string_utf8_array(payload, kind)
		assert_no_error(writer)
		var expected := _bytes([
			_prefix(payload.size(), kind), [TAG_PACKED_STRING],
			_packed_string_payload(Array(payload), kind),
		])
		assert_bytes_eq(finalize(writer), expected, "string array kind %d" % kind)

func test_packed_string_array_unicode_byte_length() -> void:
	assert_eq("é".length(), 1)
	assert_eq("é".to_utf8_buffer().size(), 2)
	assert_eq("😀".to_utf8_buffer().size(), 4)
	var payload := PackedStringArray(["é😀"])
	var writer = memory_writer(64)
	writer.write_packed_string_utf8_array(payload, BinaryWriter.U8)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(1, BinaryWriter.U8), [TAG_PACKED_STRING],
		_prefix(6, BinaryWriter.U8), Array("é😀".to_utf8_buffer()),
	])
	assert_bytes_eq(finalize(writer), expected, "inner length counts utf8 bytes")

func test_packed_string_array_empty() -> void:
	var writer = memory_writer(64)
	writer.write_packed_string_utf8_array(PackedStringArray())
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([_prefix(0, BinaryWriter.U64), [TAG_PACKED_STRING]])
	)

	var short_writer = memory_writer(64)
	short_writer.write_packed_string_utf8_array(PackedStringArray(), BinaryWriter.U8)
	assert_no_error(short_writer)
	assert_bytes_eq(
		finalize(short_writer), [0x00, TAG_PACKED_STRING],
		"empty array still writes the type tag"
	)

func test_packed_string_array_big_endian_inner_prefixes() -> void:
	var payload := PackedStringArray(["ab"])
	var writer = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	writer.write_packed_string_utf8_array(payload, BinaryWriter.U16)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(1, BinaryWriter.U16, true), [TAG_PACKED_STRING],
		_prefix(2, BinaryWriter.U16, true), _utf8("ab"),
	])
	assert_bytes_eq(finalize(writer), expected, "count and inner length prefixes are swapped")

func test_packed_string_array_inner_prefix_overflow() -> void:
	var body := "a".repeat(255)
	var writer = memory_writer(1024)
	writer.write_packed_string_utf8_array(PackedStringArray([body]), BinaryWriter.U8)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 1 + 1 + 1 + 255)

	var too_long = memory_writer(1024)
	too_long.write_packed_string_utf8_array(
		PackedStringArray(["a".repeat(256)]), BinaryWriter.U8
	)
	assert_error(too_long, BinaryWriter.OUT_OF_RANGE_U8)
	var expected := _bytes([_prefix(1, BinaryWriter.U8), [TAG_PACKED_STRING]])
	assert_eq(too_long.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(too_long), expected)



# packed vector2 array
func test_packed_vector2_array_default_wire_bytes() -> void:
	var payload := PackedVector2Array([Vector2(1.5, -2.5), Vector2(3.5, 4.5)])
	var raw := _raw(payload)
	assert_eq(raw.size(), payload.size() * 2 * default_float_width())
	var writer = memory_writer(64)
	writer.write_packed_vector2_array(payload)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U64), [TAG_PACKED_VECTOR2], raw,
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_packed_vector2_array_length_kinds() -> void:
	var payload := PackedVector2Array([Vector2(1.5, -2.5)])
	for kind in [BinaryWriter.U8, BinaryWriter.U16, BinaryWriter.U32, BinaryWriter.U64]:
		var writer = memory_writer(64)
		writer.write_packed_vector2_array(payload, kind)
		assert_no_error(writer)
		var expected := _bytes([
			_prefix(payload.size(), kind), [TAG_PACKED_VECTOR2], _raw(payload),
		])
		assert_bytes_eq(finalize(writer), expected, "vector2 array kind %d" % kind)

func test_packed_vector2_array_empty() -> void:
	var writer = memory_writer(64)
	writer.write_packed_vector2_array(PackedVector2Array())
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([_prefix(0, BinaryWriter.U64), [TAG_PACKED_VECTOR2]])
	)

func test_packed_vector2_array_float_format_validated_but_ignored() -> void:
	var payload := PackedVector2Array([Vector2(1.5, -2.5)])
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U64), [TAG_PACKED_VECTOR2], _raw(payload),
	])
	for float_format in [
		BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.FLOAT_F32,
		BinaryWriter.FLOAT_F64, BinaryWriter.FLOAT_F32_INF_NAN,
	]:
		var writer = memory_writer(64)
		writer.write_packed_vector2_array(payload, BinaryWriter.U64, float_format)
		assert_no_error(writer, "float format %d is valid" % float_format)
		assert_bytes_eq(
			finalize(writer), expected,
			"float format %d does not change the raw payload" % float_format
		)

func test_packed_vector2_array_big_endian_prefix_only() -> void:
	var payload := PackedVector2Array([Vector2(1.5, -2.5)])
	var writer = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	writer.write_packed_vector2_array(payload, BinaryWriter.U16)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U16, true), [TAG_PACKED_VECTOR2], _raw(payload),
	])
	assert_bytes_eq(finalize(writer), expected, "raw vector2 payload ignores endian")



# packed vector3 array
func test_packed_vector3_array_default_wire_bytes() -> void:
	var payload := PackedVector3Array([Vector3(1.5, -2.5, 3.5), Vector3(-4.5, 5.5, -6.5)])
	var raw := _raw(payload)
	assert_eq(raw.size(), payload.size() * 3 * default_float_width())
	var writer = memory_writer(64)
	writer.write_packed_vector3_array(payload)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U64), [TAG_PACKED_VECTOR3], raw,
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_packed_vector3_array_length_kinds() -> void:
	var payload := PackedVector3Array([Vector3(1.5, -2.5, 3.5)])
	for kind in [BinaryWriter.U8, BinaryWriter.U16, BinaryWriter.U32, BinaryWriter.U64]:
		var writer = memory_writer(64)
		writer.write_packed_vector3_array(payload, kind)
		assert_no_error(writer)
		var expected := _bytes([
			_prefix(payload.size(), kind), [TAG_PACKED_VECTOR3], _raw(payload),
		])
		assert_bytes_eq(finalize(writer), expected, "vector3 array kind %d" % kind)

func test_packed_vector3_array_empty() -> void:
	var writer = memory_writer(64)
	writer.write_packed_vector3_array(PackedVector3Array())
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([_prefix(0, BinaryWriter.U64), [TAG_PACKED_VECTOR3]])
	)

func test_packed_vector3_array_float_format_validated_but_ignored() -> void:
	var payload := PackedVector3Array([Vector3(1.5, -2.5, 3.5)])
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U64), [TAG_PACKED_VECTOR3], _raw(payload),
	])
	for float_format in [BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.FLOAT_F64]:
		var writer = memory_writer(64)
		writer.write_packed_vector3_array(payload, BinaryWriter.U64, float_format)
		assert_no_error(writer)
		assert_bytes_eq(finalize(writer), expected, "float format %d is ignored" % float_format)

func test_packed_vector3_array_big_endian_prefix_only() -> void:
	var payload := PackedVector3Array([Vector3(1.5, -2.5, 3.5)])
	var writer = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	writer.write_packed_vector3_array(payload, BinaryWriter.U32)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U32, true), [TAG_PACKED_VECTOR3], _raw(payload),
	])
	assert_bytes_eq(finalize(writer), expected, "raw vector3 payload ignores endian")



# packed vector4 array
func test_packed_vector4_array_default_wire_bytes() -> void:
	var payload := PackedVector4Array([
		Vector4(1.5, -2.5, 3.5, -4.5),
		Vector4(5.5, -6.5, 7.5, -8.5),
	])
	var raw := _raw(payload)
	assert_eq(raw.size(), payload.size() * 4 * default_float_width())
	var writer = memory_writer(64)
	writer.write_packed_vector4_array(payload)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U64), [TAG_PACKED_VECTOR4], raw,
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_packed_vector4_array_length_kinds() -> void:
	var payload := PackedVector4Array([Vector4(1.5, -2.5, 3.5, -4.5)])
	for kind in [BinaryWriter.U8, BinaryWriter.U16, BinaryWriter.U32, BinaryWriter.U64]:
		var writer = memory_writer(64)
		writer.write_packed_vector4_array(payload, kind)
		assert_no_error(writer)
		var expected := _bytes([
			_prefix(payload.size(), kind), [TAG_PACKED_VECTOR4], _raw(payload),
		])
		assert_bytes_eq(finalize(writer), expected, "vector4 array kind %d" % kind)

func test_packed_vector4_array_empty() -> void:
	var writer = memory_writer(64)
	writer.write_packed_vector4_array(PackedVector4Array())
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([_prefix(0, BinaryWriter.U64), [TAG_PACKED_VECTOR4]])
	)

func test_packed_vector4_array_float_format_validated_but_ignored() -> void:
	var payload := PackedVector4Array([Vector4(1.5, -2.5, 3.5, -4.5)])
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U64), [TAG_PACKED_VECTOR4], _raw(payload),
	])
	for float_format in [BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.FLOAT_F64]:
		var writer = memory_writer(64)
		writer.write_packed_vector4_array(payload, BinaryWriter.U64, float_format)
		assert_no_error(writer)
		assert_bytes_eq(finalize(writer), expected, "float format %d is ignored" % float_format)

func test_packed_vector4_array_big_endian_prefix_only() -> void:
	var payload := PackedVector4Array([Vector4(1.5, -2.5, 3.5, -4.5)])
	var writer = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	writer.write_packed_vector4_array(payload, BinaryWriter.U16)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U16, true), [TAG_PACKED_VECTOR4], _raw(payload),
	])
	assert_bytes_eq(finalize(writer), expected, "raw vector4 payload ignores endian")



# packed color array
func test_packed_color_array_default_wire_bytes() -> void:
	var payload := PackedColorArray([Color(1.0, 0.5, 0.25, 1.0), Color(0.0, 0.0, 0.0, 0.0)])
	var writer = memory_writer(64)
	writer.write_packed_color_array(payload)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U64), [TAG_PACKED_COLOR], _raw(payload),
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)
	assert_eq(_raw(payload).size(), payload.size() * 16)

func test_packed_color_array_length_kinds() -> void:
	var payload := PackedColorArray([Color(1.0, 0.5, 0.25, 1.0)])
	for kind in [BinaryWriter.U8, BinaryWriter.U16, BinaryWriter.U32, BinaryWriter.U64]:
		var writer = memory_writer(64)
		writer.write_packed_color_array(payload, kind)
		assert_no_error(writer)
		var expected := _bytes([
			_prefix(payload.size(), kind), [TAG_PACKED_COLOR], _raw(payload),
		])
		assert_bytes_eq(finalize(writer), expected, "color array kind %d" % kind)

func test_packed_color_array_empty() -> void:
	var writer = memory_writer(64)
	writer.write_packed_color_array(PackedColorArray())
	assert_no_error(writer)
	assert_bytes_eq(
		finalize(writer),
		_bytes([_prefix(0, BinaryWriter.U64), [TAG_PACKED_COLOR]])
	)

func test_packed_color_array_big_endian_prefix_only() -> void:
	var payload := PackedColorArray([Color(1.0, 0.5, 0.25, 1.0)])
	var writer = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	writer.write_packed_color_array(payload, BinaryWriter.U16)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(payload.size(), BinaryWriter.U16, true), [TAG_PACKED_COLOR], _raw(payload),
	])
	assert_bytes_eq(finalize(writer), expected, "raw color payload ignores endian")



# all packed writers
func test_all_packed_type_tag_values() -> void:
	assert_eq(TAG_PACKED_INT64, 42)
	assert_eq(TAG_PACKED_FLOAT32, 43)
	assert_eq(TAG_PACKED_FLOAT64, 44)
	assert_eq(TAG_PACKED_STRING, 45)
	assert_eq(TAG_PACKED_VECTOR2, 46)
	assert_eq(TAG_PACKED_VECTOR3, 47)
	assert_eq(TAG_PACKED_COLOR, 48)
	assert_eq(TAG_PACKED_VECTOR4, 49)

	var byte_writer = memory_writer(64)
	byte_writer.write_packed_byte_array(PackedByteArray([1]), BinaryWriter.U8)
	assert_eq(finalize(byte_writer)[1], TAG_PACKED_BYTE)

	var int32_writer = memory_writer(64)
	int32_writer.write_packed_int32_array(PackedInt32Array([1]), BinaryWriter.U8)
	assert_eq(finalize(int32_writer)[1], TAG_PACKED_INT32)

	var int64_writer = memory_writer(64)
	int64_writer.write_packed_int64_array(PackedInt64Array([1]), BinaryWriter.U8)
	assert_eq(finalize(int64_writer)[1], TAG_PACKED_INT64)

	var float32_writer = memory_writer(64)
	float32_writer.write_packed_float32_array(PackedFloat32Array([1.5]), BinaryWriter.U8)
	assert_eq(finalize(float32_writer)[1], TAG_PACKED_FLOAT32)

	var float64_writer = memory_writer(64)
	float64_writer.write_packed_float64_array(PackedFloat64Array([1.5]), BinaryWriter.U8)
	assert_eq(finalize(float64_writer)[1], TAG_PACKED_FLOAT64)

	var string_writer = memory_writer(64)
	string_writer.write_packed_string_utf8_array(PackedStringArray(["a"]), BinaryWriter.U8)
	assert_eq(finalize(string_writer)[1], TAG_PACKED_STRING)

	var vector2_writer = memory_writer(64)
	vector2_writer.write_packed_vector2_array(PackedVector2Array([Vector2()]), BinaryWriter.U8)
	assert_eq(finalize(vector2_writer)[1], TAG_PACKED_VECTOR2)

	var vector3_writer = memory_writer(64)
	vector3_writer.write_packed_vector3_array(PackedVector3Array([Vector3()]), BinaryWriter.U8)
	assert_eq(finalize(vector3_writer)[1], TAG_PACKED_VECTOR3)

	var color_writer = memory_writer(64)
	color_writer.write_packed_color_array(PackedColorArray([Color()]), BinaryWriter.U8)
	assert_eq(finalize(color_writer)[1], TAG_PACKED_COLOR)

	var vector4_writer = memory_writer(64)
	vector4_writer.write_packed_vector4_array(PackedVector4Array([Vector4()]), BinaryWriter.U8)
	assert_eq(finalize(vector4_writer)[1], TAG_PACKED_VECTOR4)

func test_new_packed_default_length_kind_is_u64() -> void:
	var default_writer = memory_writer(64)
	default_writer.write_packed_int64_array(PackedInt64Array([1, 2]))
	var explicit_writer = memory_writer(64)
	explicit_writer.write_packed_int64_array(PackedInt64Array([1, 2]), BinaryWriter.U64)
	assert_bytes_eq(finalize(default_writer), finalize(explicit_writer))

	var string_default = memory_writer(64)
	string_default.write_packed_string_utf8_array(PackedStringArray(["a"]))
	var string_explicit = memory_writer(64)
	string_explicit.write_packed_string_utf8_array(PackedStringArray(["a"]), BinaryWriter.U64)
	assert_bytes_eq(finalize(string_default), finalize(string_explicit))

	var vector_default = memory_writer(64)
	vector_default.write_packed_vector2_array(PackedVector2Array([Vector2(1.5, -2.5)]))
	var vector_explicit = memory_writer(64)
	vector_explicit.write_packed_vector2_array(
		PackedVector2Array([Vector2(1.5, -2.5)]), BinaryWriter.U64
	)
	assert_bytes_eq(finalize(vector_default), finalize(vector_explicit))

func test_invalid_length_kind_rejected_for_new_types() -> void:
	var cases: Array = [
		[func(w, kind): w.write_packed_int64_array(PackedInt64Array([1]), kind), "int64"],
		[func(w, kind): w.write_packed_float32_array(PackedFloat32Array([1.5]), kind), "float32"],
		[func(w, kind): w.write_packed_float64_array(PackedFloat64Array([1.5]), kind), "float64"],
		[func(w, kind): w.write_packed_string_utf8_array(PackedStringArray(["a"]), kind), "string"],
		[func(w, kind): w.write_packed_vector2_array(PackedVector2Array([Vector2()]), kind), "vector2"],
		[func(w, kind): w.write_packed_vector3_array(PackedVector3Array([Vector3()]), kind), "vector3"],
		[func(w, kind): w.write_packed_vector4_array(PackedVector4Array([Vector4()]), kind), "vector4"],
		[func(w, kind): w.write_packed_color_array(PackedColorArray([Color()]), kind), "color"],
	]
	assert_eq(cases.size(), 8)
	for case in cases:
		for bad_kind in [4, 5, 255, -1]:
			var writer = memory_writer(64)
			case[0].call(writer, bad_kind)
			assert_error(
				writer, BinaryWriter.UNKNOWN_LENGTH_KIND,
				"%s kind %d" % [case[1], bad_kind]
			)
			assert_eq(writer.get_total_bytes(), 0)
			assert_bytes_eq(finalize(writer), [])

func test_invalid_float_format_rejected_for_packed_vectors() -> void:
	var cases: Array = [
		[func(w, fmt): w.write_packed_vector2_array(PackedVector2Array([Vector2()]), BinaryWriter.U8, fmt), "vector2"],
		[func(w, fmt): w.write_packed_vector3_array(PackedVector3Array([Vector3()]), BinaryWriter.U8, fmt), "vector3"],
		[func(w, fmt): w.write_packed_vector4_array(PackedVector4Array([Vector4()]), BinaryWriter.U8, fmt), "vector4"],
	]
	assert_eq(cases.size(), 3)
	for case in cases:
		for bad_format in [6, 7, 255, -1]:
			var writer = memory_writer(64)
			case[0].call(writer, bad_format)
			assert_error(
				writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT,
				"%s format %d" % [case[1], bad_format]
			)
			assert_eq(writer.get_total_bytes(), 0)
			assert_bytes_eq(finalize(writer), [])

func test_new_packed_writes_interleave_with_other_writes() -> void:
	var int64_payload := PackedInt64Array([1])
	var float32_payload := PackedFloat32Array([1.5])
	var vector2_payload := PackedVector2Array([Vector2(1.5, -2.5)])
	var writer = memory_writer(64)
	writer.write_u8(0xAA)
	writer.write_packed_int64_array(int64_payload, BinaryWriter.U8)
	writer.write_u16(0xBBCC)
	writer.write_packed_float32_array(float32_payload, BinaryWriter.U8)
	writer.write_packed_vector2_array(vector2_payload, BinaryWriter.U8)
	assert_no_error(writer)
	var expected := _bytes([
		[0xAA],
		_prefix(1, BinaryWriter.U8), [TAG_PACKED_INT64], _raw(int64_payload),
		_le(0xBBCC, 2),
		_prefix(1, BinaryWriter.U8), [TAG_PACKED_FLOAT32], _raw(float32_payload),
		_prefix(1, BinaryWriter.U8), [TAG_PACKED_VECTOR2], _raw(vector2_payload),
	])
	assert_bytes_eq(finalize(writer), expected)

func test_new_packed_writers_with_tiny_and_zero_buffers() -> void:
	var float_payload := PackedFloat32Array([1.0, 2.0])
	var tiny = memory_writer(2)
	tiny.write_packed_float32_array(float_payload, BinaryWriter.U8)
	assert_no_error(tiny)
	assert_eq(tiny.get_bytes_pending(), 0)
	assert_eq(tiny.get_bytes_written(), 1 + 1 + float_payload.size() * 4)
	assert_bytes_eq(
		finalize(tiny),
		_bytes([_prefix(2, BinaryWriter.U8), [TAG_PACKED_FLOAT32], _raw(float_payload)])
	)

	var int64_payload := PackedInt64Array([7, 8])
	var zero = memory_writer(0)
	assert_eq(zero.get_buffer_size(), 0)
	zero.write_packed_int64_array(int64_payload, BinaryWriter.U8)
	assert_no_error(zero)
	assert_eq(zero.get_bytes_pending(), 0)
	assert_eq(zero.get_bytes_written(), 1 + 1 + int64_payload.size() * 8)
	assert_bytes_eq(
		finalize(zero),
		_bytes([_prefix(2, BinaryWriter.U8), [TAG_PACKED_INT64], _raw(int64_payload)])
	)
