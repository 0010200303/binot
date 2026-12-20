extends "res://tests/framework.gd"

# prefixes hold utf-8 byte length, not character count
# default length kind is u64



# helpers
func _concat(parts: Array) -> PackedByteArray:
	var out := PackedByteArray()
	for part in parts:
		out.append_array(PackedByteArray(part))
	return out

func _utf8(text: String) -> PackedByteArray:
	return text.to_utf8_buffer()



# length prefixes
func test_string_u8_prefix_and_ascii() -> void:
	var writer = memory_writer(1024)
	writer.write_string_utf8("x", BinaryWriter.LENGTH_U8)
	writer.write_string_utf8("hello", BinaryWriter.LENGTH_U8)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 8)
	assert_bytes_eq(finalize(writer), [
		0x01, 0x78, # length 1, 'x'
		0x05, 0x68, 0x65, 0x6c, 0x6c, 0x6f, # length 5, "hello"
	])

func test_string_u16_prefix_and_ascii() -> void:
	var writer = memory_writer(1024)
	writer.write_string_utf8("x", BinaryWriter.LENGTH_U16)
	writer.write_string_utf8("hello", BinaryWriter.LENGTH_U16)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 10)
	assert_bytes_eq(finalize(writer), [
		0x01, 0x00, 0x78, # u16 length 1, 'x'
		0x05, 0x00, 0x68, 0x65, 0x6c, 0x6c, 0x6f, # u16 length 5, "hello"
	])

func test_string_u32_prefix_and_ascii() -> void:
	var writer = memory_writer(1024)
	writer.write_string_utf8("x", BinaryWriter.LENGTH_U32)
	writer.write_string_utf8("hello", BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 14)
	assert_bytes_eq(finalize(writer), [
		0x01, 0x00, 0x00, 0x00, 0x78, # u32 length 1, 'x'
		0x05, 0x00, 0x00, 0x00, 0x68, 0x65, 0x6c, 0x6c, 0x6f, # u32 length 5
	])

func test_string_u64_prefix_and_ascii() -> void:
	var writer = memory_writer(1024)
	writer.write_string_utf8("x", BinaryWriter.LENGTH_U64)
	writer.write_string_utf8("hello", BinaryWriter.LENGTH_U64)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 22)
	assert_bytes_eq(finalize(writer), [
		0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x78, # u64 length 1
		0x05, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, # u64 length 5
		0x68, 0x65, 0x6c, 0x6c, 0x6f, # "hello"
	])

func test_string_default_length_kind_is_u64() -> void:
	var writer = memory_writer(1024)
	writer.write_string_utf8("hi") # length_kind omitted -> u64 default
	writer.write_string_utf8("")
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 18)
	assert_bytes_eq(finalize(writer), [
		0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x68, 0x69, # u64 length 2, "hi"
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, # u64 length 0
	])



# byte-length semantics
func test_string_utf8_byte_length_not_char_count() -> void:
	var writer = memory_writer(1024)
	writer.write_string_utf8("é", BinaryWriter.LENGTH_U8) # u+00e9 -> 2 bytes
	writer.write_string_utf8("€", BinaryWriter.LENGTH_U16) # u+20ac -> 3 bytes
	writer.write_string_utf8("😀", BinaryWriter.LENGTH_U32) # u+1f600 -> 4 bytes
	writer.write_string_utf8("aé€😀", BinaryWriter.LENGTH_U64) # 1+2+3+4 bytes
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 3 + 5 + 8 + 18)
	assert_bytes_eq(finalize(writer), [
		0x02, 0xc3, 0xa9, # "é"
		0x03, 0x00, 0xe2, 0x82, 0xac, # "€"
		0x04, 0x00, 0x00, 0x00, 0xf0, 0x9f, 0x98, 0x80, # "😀"
		0x0a, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, # "aé€😀" is 10 bytes
		0x61, 0xc3, 0xa9, 0xe2, 0x82, 0xac, 0xf0, 0x9f, 0x98, 0x80,
	])

func test_string_empty_string_per_length_kind() -> void:
	var writer = memory_writer(1024)
	writer.write_string_utf8("", BinaryWriter.LENGTH_U8)
	assert_eq(writer.get_bytes_pending(), 1)
	writer.write_string_utf8("", BinaryWriter.LENGTH_U16)
	assert_eq(writer.get_bytes_pending(), 3)
	writer.write_string_utf8("", BinaryWriter.LENGTH_U32)
	assert_eq(writer.get_bytes_pending(), 7)
	writer.write_string_utf8("", BinaryWriter.LENGTH_U64)
	assert_eq(writer.get_bytes_pending(), 15)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 15)
	var expected := PackedByteArray()
	expected.resize(15) # only zero prefixes, no payload
	assert_bytes_eq(finalize(writer), expected)



# prefix endianness
func test_string_length_prefix_big_endian() -> void:
	var writer = BinaryWriter.create_to_memory(1024, BinaryWriter.BIG)
	assert_eq(writer.get_endian(), BinaryWriter.BIG)
	writer.write_string_utf8("x", BinaryWriter.LENGTH_U8) # single byte, endian-independent
	writer.write_string_utf8("x", BinaryWriter.LENGTH_U16)
	writer.write_string_utf8("y", BinaryWriter.LENGTH_U32)
	writer.write_string_utf8("z", BinaryWriter.LENGTH_U64)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 2 + 3 + 5 + 9)
	assert_bytes_eq(finalize(writer), [
		0x01, 0x78, # u8 length 1, 'x'
		0x00, 0x01, 0x78, # u16 big-endian length 1
		0x00, 0x00, 0x00, 0x01, 0x79, # u32 big-endian length 1
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x7a, # u64 big-endian
	])



# null-terminated strings
func test_string_utf8_null_ascii_and_empty() -> void:
	var writer = memory_writer(1024)
	writer.write_string_utf8_null("ab")
	writer.write_string_utf8_null("")
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 4)
	assert_bytes_eq(finalize(writer), [
		0x61, 0x62, 0x00, # "ab" + nul, no prefix
		0x00, # empty string + nul
	])

func test_string_utf8_null_unicode() -> void:
	var writer = memory_writer(1024)
	writer.write_string_utf8_null("é")
	writer.write_string_utf8_null("€")
	writer.write_string_utf8_null("😀")
	writer.write_string_utf8_null("aé€😀")
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), (2 + 1) + (3 + 1) + (4 + 1) + (10 + 1))
	assert_bytes_eq(finalize(writer), [
		0xc3, 0xa9, 0x00,
		0xe2, 0x82, 0xac, 0x00,
		0xf0, 0x9f, 0x98, 0x80, 0x00,
		0x61, 0xc3, 0xa9, 0xe2, 0x82, 0xac, 0xf0, 0x9f, 0x98, 0x80, 0x00,
	])



# invalid length kinds
func test_string_invalid_length_kinds() -> void:
	for kind in [4, 6, 255, -1]:
		var writer = memory_writer(1024)
		writer.write_string_utf8("x", kind)
		assert_error(writer, BinaryWriter.UNKNOWN_LENGTH_KIND)
		assert_eq(writer.get_bytes_pending(), 0)
		assert_eq(writer.get_bytes_written(), 0)
		assert_eq(writer.get_total_bytes(), 0)
		assert_bytes_eq(finalize(writer), [])

func test_string_invalid_kind_then_valid_write_is_ignored() -> void:
	var writer = memory_writer(1024)
	writer.write_string_utf8("x", 9) # invalid length kind
	assert_error(writer, BinaryWriter.UNKNOWN_LENGTH_KIND)
	writer.write_string_utf8("y", BinaryWriter.LENGTH_U8) # ignored after error
	assert_error(writer, BinaryWriter.UNKNOWN_LENGTH_KIND)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])



# prefix overflow
func test_string_u8_overflow_rejected() -> void:
	var writer = memory_writer(1024)
	writer.write_string_utf8("a".repeat(256), BinaryWriter.LENGTH_U8)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])

func test_string_u8_boundary_255_bytes_succeeds() -> void:
	var writer = memory_writer(1024)
	var body := "a".repeat(255)
	writer.write_string_utf8(body, BinaryWriter.LENGTH_U8)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 256)
	var expected := _concat([[0xff], _utf8(body)])
	assert_bytes_eq(finalize(writer), expected)

func test_string_u16_overflow_rejected() -> void:
	var writer = memory_writer(1024)
	writer.write_string_utf8("a".repeat(65536), BinaryWriter.LENGTH_U16)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U16)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])

func test_string_u16_boundary_65535_bytes_succeeds() -> void:
	# payload overflows the 1 KiB buffer -> direct sink write
	var writer = memory_writer(1024)
	var body := "a".repeat(65535)
	writer.write_string_utf8(body, BinaryWriter.LENGTH_U16)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 65537)
	assert_eq(writer.get_total_bytes(), 65537)
	var expected := _concat([[0xff, 0xff], _utf8(body)])
	assert_eq(expected.size(), 65537)
	assert_bytes_eq(finalize(writer), expected)



# direct sink writes
func test_string_larger_than_buffer_goes_directly_to_sink() -> void:
	var writer = memory_writer(512)
	var body := "x".repeat(2000)
	writer.write_string_utf8(body, BinaryWriter.LENGTH_U32)
	assert_no_error(writer)
	# u32 prefix 2000 = 0x000007d0
	assert_eq(writer.get_bytes_written(), 2004)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 2004)
	var expected := _concat([[0xd0, 0x07, 0x00, 0x00], _utf8(body)])
	assert_bytes_eq(finalize(writer), expected)

func test_string_default_zero_buffer_writes_directly() -> void:
	# buffer_size 0: writes go straight to the sink
	var writer = BinaryWriter.create_to_memory()
	writer.write_string_utf8("x")
	assert_no_error(writer)
	assert_eq(writer.get_buffer_size(), 0)
	assert_eq(writer.get_bytes_written(), 9)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 9)
	assert_bytes_eq(finalize(writer), [0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x78])

func test_strings_concatenated() -> void:
	var writer = memory_writer(1024)
	writer.write_string_utf8("a", BinaryWriter.LENGTH_U8)
	writer.write_string_utf8("é", BinaryWriter.LENGTH_U16)
	writer.write_string_utf8("", BinaryWriter.LENGTH_U32)
	writer.write_string_utf8("€", BinaryWriter.LENGTH_U64)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 21)
	assert_bytes_eq(finalize(writer), [
		0x01, 0x61,
		0x02, 0x00, 0xc3, 0xa9,
		0x00, 0x00, 0x00, 0x00,
		0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xe2, 0x82, 0xac,
	])

func test_string_after_existing_error_is_ignored() -> void:
	var writer = memory_writer(1024)
	writer.write_u8(256, false) # range error, writes nothing
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	writer.write_string_utf8("x", BinaryWriter.LENGTH_U8)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8) # error untouched
	assert_eq(writer.get_total_bytes(), 0)
	writer.write_string_utf8_null("abc")
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])
