extends "res://tests/framework.gd"

const TAG_NIL := 0
const TAG_BOOL := 1
const TAG_INT := 2
const TAG_FLOAT := 3
const TAG_STRING := 4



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

func _be(value: int, width: int) -> Array:
	var out := _le(value, width)
	out.reverse()
	return out

func _prefix(count: int, kind: int, big: bool = false) -> Array:
	var width := 0
	match kind:
		BinaryWriter.U8: width = 1
		BinaryWriter.U16: width = 2
		BinaryWriter.U32: width = 4
		BinaryWriter.U64: width = 8
	if big:
		return _be(count, width)
	return _le(count, width)

func _f32(value: float) -> Array:
	return Array(PackedFloat32Array([value]).to_byte_array())

func _f64(value: float) -> Array:
	return Array(PackedFloat64Array([value]).to_byte_array())

func _utf8(text: String) -> Array:
	return Array(text.to_utf8_buffer())

func _nulls(count: int) -> Array:
	var arr: Array = []
	arr.resize(count)
	return arr



# empty arrays
func test_empty_array_default_u32() -> void:
	var writer = memory_writer(64)
	writer.write_array([])
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 4)
	assert_eq(writer.get_total_bytes(), 4)
	assert_bytes_eq(finalize(writer), [0x00, 0x00, 0x00, 0x00])
	assert_eq(writer.get_bytes_written(), 4)

func test_empty_array_all_length_kinds() -> void:
	var cases := {
		BinaryWriter.U8: 1,
		BinaryWriter.U16: 2,
		BinaryWriter.U32: 4,
		BinaryWriter.U64: 8,
	}
	for kind in cases:
		var writer = memory_writer(64)
		writer.write_array([], kind)
		assert_no_error(writer)
		assert_eq(writer.get_total_bytes(), cases[kind], "empty %d prefix width" % kind)
		var expected := PackedByteArray()
		expected.resize(cases[kind])
		assert_bytes_eq(finalize(writer), expected)



# element types
func test_each_supported_element_type() -> void:
	var cases: Array = [
		[null, [TAG_NIL]],
		[true, [TAG_BOOL, 0x01]],
		[false, [TAG_BOOL, 0x00]],
		[42, [TAG_INT] + _le(42, 8)],
		[-2, [TAG_INT] + _le(-2, 8)],
		[1.5, [TAG_FLOAT] + _f64(1.5)],
		["hi", [TAG_STRING] + _le(2, 4) + _utf8("hi")],
	]
	for case in cases:
		var writer = memory_writer(64)
		writer.write_array([case[0]])
		assert_no_error(writer, "element %s" % str(case[0]))
		var expected := _bytes([_prefix(1, BinaryWriter.U32), case[1]])
		assert_bytes_eq(finalize(writer), expected, "element %s" % str(case[0]))
		assert_eq(writer.get_total_bytes(), expected.size())

func test_mixed_array_default_wire_bytes() -> void:
	var arr: Array = [null, true, 1.5, 42, "hi"]
	var expected := _bytes([
		_prefix(5, BinaryWriter.U32),
		[TAG_NIL],
		[TAG_BOOL, 0x01],
		[TAG_FLOAT] + _f64(1.5),
		[TAG_INT] + _le(42, 8),
		[TAG_STRING] + _le(2, 4) + _utf8("hi"),
	])
	var writer = memory_writer(64)
	writer.write_array(arr)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)
	assert_eq(writer.get_bytes_pending(), 0)

func test_default_formats_match_explicit_defaults() -> void:
	var arr: Array = [1, 1.5, "hi", true, null]
	var omitted = memory_writer(64)
	omitted.write_array(arr)
	var explicit = memory_writer(64)
	explicit.write_array(
		arr, BinaryWriter.U32, false, BinaryWriter.INT_I64, BinaryWriter.FLOAT_F64
	)
	assert_no_error(omitted)
	assert_no_error(explicit)
	assert_bytes_eq(finalize(omitted), finalize(explicit))
	assert_eq(omitted.get_total_bytes(), explicit.get_total_bytes())

func test_string_elements_use_array_length_kind() -> void:
	for kind in [BinaryWriter.U8, BinaryWriter.U16, BinaryWriter.U32, BinaryWriter.U64]:
		var writer = memory_writer(128)
		writer.write_array(["a", 1], kind)
		assert_no_error(writer)
		var expected := _bytes([
			_prefix(2, kind),
			[TAG_STRING],
			_prefix(1, kind),
			_utf8("a"),
			[TAG_INT],
			_le(1, 8),
		])
		assert_bytes_eq(finalize(writer), expected, "length kind %d" % kind)
		assert_eq(writer.get_total_bytes(), expected.size())

	var unicode = memory_writer(128)
	unicode.write_array(["é"], BinaryWriter.U16)
	assert_no_error(unicode)
	var expected_unicode := _bytes([
		_prefix(1, BinaryWriter.U16),
		[TAG_STRING],
		_prefix(2, BinaryWriter.U16),
		_utf8("é"),
	])
	assert_bytes_eq(finalize(unicode), expected_unicode)

func test_u64_length_kind_wire_bytes() -> void:
	var writer = memory_writer(128)
	writer.write_array(["x", 1], BinaryWriter.U64)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(2, BinaryWriter.U64),
		[TAG_STRING],
		_prefix(1, BinaryWriter.U64),
		_utf8("x"),
		[TAG_INT],
		_le(1, 8),
	])
	assert_bytes_eq(finalize(writer), expected)
	assert_eq(writer.get_total_bytes(), 27)

func test_u8_string_length_255_in_array_succeeds() -> void:
	var body := "a".repeat(255)
	var writer = memory_writer(512)
	writer.write_array([body], BinaryWriter.U8)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(1, BinaryWriter.U8),
		[TAG_STRING],
		_prefix(255, BinaryWriter.U8),
		_utf8(body),
	])
	assert_eq(expected.size(), 258)
	assert_bytes_eq(finalize(writer), expected)



# formats
func test_int_format_propagation() -> void:
	var formats := [
		BinaryWriter.INT_I8, BinaryWriter.INT_U8,
		BinaryWriter.INT_I16, BinaryWriter.INT_U16,
		BinaryWriter.INT_I32, BinaryWriter.INT_U32,
		BinaryWriter.INT_I64, BinaryWriter.INT_U64,
	]
	var widths := [1, 1, 2, 2, 4, 4, 8, 8]
	for i in formats.size():
		var writer = memory_writer(64)
		writer.write_array([42], BinaryWriter.U32, false, formats[i])
		assert_no_error(writer, "int format %d" % formats[i])
		var expected := _bytes([
			_prefix(1, BinaryWriter.U32),
			[TAG_INT],
			_le(42, widths[i]),
		])
		assert_bytes_eq(finalize(writer), expected, "int format %d" % formats[i])

	var negative = memory_writer(64)
	negative.write_array([-2], BinaryWriter.U32, false, BinaryWriter.INT_I16)
	assert_no_error(negative)
	assert_bytes_eq(
		finalize(negative),
		_bytes([_prefix(1, BinaryWriter.U32), [TAG_INT], _le(-2, 2)])
	)

func test_int_format_u64_reinterprets_negative() -> void:
	var writer = memory_writer(64)
	writer.write_array([-1], BinaryWriter.U32, false, BinaryWriter.INT_U64)
	assert_no_error(writer, "u64 format has no range check")
	var expected := _bytes([
		_prefix(1, BinaryWriter.U32),
		[TAG_INT],
		_le(-1, 8),
	])
	assert_bytes_eq(finalize(writer), expected)

func test_int_format_range_error_partial_bytes() -> void:
	var writer = memory_writer(64)
	writer.write_array([1, 300], BinaryWriter.U32, false, BinaryWriter.INT_U8)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	var expected := _bytes([
		_prefix(2, BinaryWriter.U32),
		[TAG_INT],
		_le(1, 1),
		[TAG_INT],
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_eq(writer.get_bytes_pending(), expected.size())
	assert_bytes_eq(finalize(writer), expected)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)

func test_float_format_propagation() -> void:
	var formats := [
		BinaryWriter.FLOAT_F32_INF_NAN, BinaryWriter.FLOAT_F32_INF,
		BinaryWriter.FLOAT_F32, BinaryWriter.FLOAT_F64_INF_NAN,
		BinaryWriter.FLOAT_F64_INF, BinaryWriter.FLOAT_F64,
	]
	for float_format in formats:
		var writer = memory_writer(64)
		writer.write_array([1.5], BinaryWriter.U32, false, BinaryWriter.INT_I64, float_format)
		assert_no_error(writer, "float format %d" % float_format)
		var payload: Array = _f32(1.5) if float_format <= BinaryWriter.FLOAT_F32 else _f64(1.5)
		var expected := _bytes([_prefix(1, BinaryWriter.U32), [TAG_FLOAT], payload])
		assert_bytes_eq(finalize(writer), expected, "float format %d" % float_format)

func test_float_format_special_values() -> void:
	var inf32 = memory_writer(64)
	inf32.write_array([INF], BinaryWriter.U32, false, BinaryWriter.INT_I64, BinaryWriter.FLOAT_F32_INF)
	assert_no_error(inf32)
	assert_bytes_eq(
		finalize(inf32),
		_bytes([_prefix(1, BinaryWriter.U32), [TAG_FLOAT], _f32(INF)])
	)

	var neg_inf32 = memory_writer(64)
	neg_inf32.write_array([-INF], BinaryWriter.U32, false, BinaryWriter.INT_I64, BinaryWriter.FLOAT_F32_INF)
	assert_no_error(neg_inf32)
	assert_bytes_eq(
		finalize(neg_inf32),
		_bytes([_prefix(1, BinaryWriter.U32), [TAG_FLOAT], _f32(-INF)])
	)

	var f32_inf = memory_writer(64)
	f32_inf.write_array([INF], BinaryWriter.U32, false, BinaryWriter.INT_I64, BinaryWriter.FLOAT_F32)
	assert_error(f32_inf, BinaryWriter.F32_INF)
	assert_bytes_eq(
		finalize(f32_inf),
		_bytes([_prefix(1, BinaryWriter.U32), [TAG_FLOAT]])
	)

	var nan32 = memory_writer(64)
	nan32.write_array([NAN], BinaryWriter.U32, false, BinaryWriter.INT_I64, BinaryWriter.FLOAT_F32_INF_NAN)
	assert_no_error(nan32)
	assert_bytes_eq(
		finalize(nan32),
		_bytes([_prefix(1, BinaryWriter.U32), [TAG_FLOAT], _f32(NAN)])
	)

	var nan64 = memory_writer(64)
	nan64.write_array([NAN], BinaryWriter.U32, false, BinaryWriter.INT_I64, BinaryWriter.FLOAT_F64_INF)
	assert_error(nan64, BinaryWriter.F64_NAN)
	assert_bytes_eq(
		finalize(nan64),
		_bytes([_prefix(1, BinaryWriter.U32), [TAG_FLOAT]])
	)

	var nan64_allowed = memory_writer(64)
	nan64_allowed.write_array(
		[NAN], BinaryWriter.U32, false, BinaryWriter.INT_I64, BinaryWriter.FLOAT_F64_INF_NAN
	)
	assert_no_error(nan64_allowed)
	assert_bytes_eq(
		finalize(nan64_allowed),
		_bytes([_prefix(1, BinaryWriter.U32), [TAG_FLOAT], _f64(NAN)])
	)

func test_truncate_propagation() -> void:
	var truncated = memory_writer(64)
	truncated.write_array([300, -129], BinaryWriter.U32, true, BinaryWriter.INT_U8)
	assert_no_error(truncated)
	assert_bytes_eq(
		finalize(truncated),
		_bytes([
			_prefix(2, BinaryWriter.U32),
			[TAG_INT], _le(300 & 0xFF, 1),
			[TAG_INT], _le(-129 & 0xFF, 1),
		])
	)

	var rejected = memory_writer(64)
	rejected.write_array([300, -129], BinaryWriter.U32, false, BinaryWriter.INT_U8)
	assert_error(rejected, BinaryWriter.OUT_OF_RANGE_U8)
	assert_bytes_eq(
		finalize(rejected),
		_bytes([_prefix(2, BinaryWriter.U32), [TAG_INT]])
	)

func test_nan_error_partial_bytes() -> void:
	var writer = memory_writer(64)
	writer.write_array([1.0, NAN])
	assert_error(writer, BinaryWriter.F64_NAN)
	var expected := _bytes([
		_prefix(2, BinaryWriter.U32),
		[TAG_FLOAT] + _f64(1.0),
		[TAG_FLOAT],
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_inf_error_partial_bytes_with_f32() -> void:
	var writer = memory_writer(64)
	writer.write_array(
		[1, 1e39], BinaryWriter.U32, false, BinaryWriter.INT_I64, BinaryWriter.FLOAT_F32
	)
	assert_error(writer, BinaryWriter.F32_INF)
	var expected := _bytes([
		_prefix(2, BinaryWriter.U32),
		[TAG_INT] + _le(1, 8),
		[TAG_FLOAT],
	])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_string_overflow_mid_array_partial_bytes() -> void:
	var writer = memory_writer(1024)
	writer.write_array(["a".repeat(256)], BinaryWriter.U8)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	var expected := _bytes([_prefix(1, BinaryWriter.U8), [TAG_STRING]])
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_format_propagation_to_all_numeric_elements() -> void:
	var ints: Array = [1, 2, 3]
	var int_writer = memory_writer(64)
	int_writer.write_array(ints, BinaryWriter.U32, false, BinaryWriter.INT_I16)
	assert_no_error(int_writer)
	var int_expected := _bytes([
		_prefix(3, BinaryWriter.U32),
		[TAG_INT] + _le(1, 2),
		[TAG_INT] + _le(2, 2),
		[TAG_INT] + _le(3, 2),
	])
	assert_bytes_eq(finalize(int_writer), int_expected)

	var floats: Array = [1.5, -2.5]
	var float_writer = memory_writer(64)
	float_writer.write_array(
		floats, BinaryWriter.U32, false, BinaryWriter.INT_I64, BinaryWriter.FLOAT_F32
	)
	assert_no_error(float_writer)
	var float_expected := _bytes([
		_prefix(2, BinaryWriter.U32),
		[TAG_FLOAT] + _f32(1.5),
		[TAG_FLOAT] + _f32(-2.5),
	])
	assert_bytes_eq(finalize(float_writer), float_expected)

	var mixed: Array = [7, 2.5]
	var mixed_writer = memory_writer(64)
	mixed_writer.write_array(
		mixed, BinaryWriter.U16, true, BinaryWriter.INT_U8, BinaryWriter.FLOAT_F32
	)
	assert_no_error(mixed_writer)
	var mixed_expected := _bytes([
		_prefix(2, BinaryWriter.U16),
		[TAG_INT] + _le(7, 1),
		[TAG_FLOAT] + _f32(2.5),
	])
	assert_bytes_eq(finalize(mixed_writer), mixed_expected)



# endianness
func test_big_endian_array_wire_bytes() -> void:
	var f64_be := _f64(1.5)
	f64_be.reverse()
	var writer = BinaryWriter.create_to_memory(128, BinaryWriter.BIG)
	writer.write_array([1, 1.5, "hi"])
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(3, BinaryWriter.U32, true),
		[TAG_INT] + _be(1, 8),
		[TAG_FLOAT] + f64_be,
		[TAG_STRING] + _be(2, 4) + _utf8("hi"),
	])
	assert_bytes_eq(finalize(writer), expected)
	assert_eq(writer.get_total_bytes(), expected.size())

func test_native_endian_matches_little() -> void:
	var arr: Array = [1, 1.5, "hi", true, null]
	var native = BinaryWriter.create_to_memory(128, BinaryWriter.NATIVE)
	var little = BinaryWriter.create_to_memory(128, BinaryWriter.LITTLE)
	native.write_array(arr)
	little.write_array(arr)
	assert_no_error(native)
	assert_no_error(little)
	assert_bytes_eq(finalize(native), finalize(little))
	assert_eq(native.get_total_bytes(), little.get_total_bytes())

func test_big_endian_u64_prefixes() -> void:
	var writer = BinaryWriter.create_to_memory(128, BinaryWriter.BIG)
	writer.write_array(["x"], BinaryWriter.U64)
	assert_no_error(writer)
	var expected := _bytes([
		_prefix(1, BinaryWriter.U64, true),
		[TAG_STRING],
		_prefix(1, BinaryWriter.U64, true),
		_utf8("x"),
	])
	assert_eq(expected.size(), 18)
	assert_bytes_eq(finalize(writer), expected)



# count boundaries
func test_u8_count_255_succeeds() -> void:
	var writer = memory_writer(512)
	writer.write_array(_nulls(255), BinaryWriter.U8)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 256)
	var expected := PackedByteArray()
	expected.resize(256)
	expected[0] = 0xFF
	assert_bytes_eq(finalize(writer), expected)

func test_u8_count_256_fails() -> void:
	var writer = memory_writer(512)
	writer.write_array(_nulls(256), BinaryWriter.U8)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])

func test_u16_count_65535_succeeds() -> void:
	var writer = memory_writer(1024)
	writer.write_array(_nulls(65535), BinaryWriter.U16)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 65537)
	var expected := PackedByteArray()
	expected.resize(65537)
	expected[0] = 0xFF
	expected[1] = 0xFF
	assert_bytes_eq(finalize(writer), expected)

func test_u16_count_65536_fails() -> void:
	var writer = memory_writer(1024)
	writer.write_array(_nulls(65536), BinaryWriter.U16)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U16)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])



# unsupported elements
func test_unsupported_element_prescan_writes_nothing() -> void:
	var writer = memory_writer(128)
	writer.write_array([1, Vector2(1, 2)])
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(writer.get_total_bytes(), 0)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 0)
	assert_bytes_eq(finalize(writer), [])

func test_unsupported_first_element_writes_nothing() -> void:
	var writer = memory_writer(128)
	writer.write_array([Vector3(1, 2, 3), 1, "a"])
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])

func test_nested_array_is_unsupported() -> void:
	var writer = memory_writer(128)
	writer.write_array([[1, 2]])
	assert_error(writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(writer.get_total_bytes(), 0)

	var in_middle = memory_writer(128)
	in_middle.write_array([1, "a", [2]])
	assert_error(in_middle, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
	assert_eq(in_middle.get_total_bytes(), 0)
	assert_bytes_eq(finalize(in_middle), [])

func test_prescan_runs_before_count_overflow() -> void:
	var arr := _nulls(256)
	arr[255] = Vector2(1, 2)
	var writer = memory_writer(512)
	writer.write_array(arr, BinaryWriter.U8)
	assert_error(
		writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE,
		"prescan wins over the u8 count overflow"
	)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])



# invalid formats
func test_invalid_length_kind_zero_bytes() -> void:
	for bad_kind in [4, 5, -1, 255]:
		var writer = memory_writer(64)
		writer.write_array([1], bad_kind)
		assert_error(writer, BinaryWriter.UNKNOWN_LENGTH_KIND, "kind %d" % bad_kind)
		assert_eq(writer.get_total_bytes(), 0)
		assert_bytes_eq(finalize(writer), [])

	# format validation runs before the element prescan
	var prescan = memory_writer(64)
	prescan.write_array([Vector2(1, 2)], 9)
	assert_error(prescan, BinaryWriter.UNKNOWN_LENGTH_KIND)
	assert_eq(prescan.get_total_bytes(), 0)

func test_invalid_int_format_zero_bytes() -> void:
	for bad_format in [8, 9, -1, 255]:
		var writer = memory_writer(64)
		writer.write_array([1], BinaryWriter.U32, false, bad_format)
		assert_error(writer, BinaryWriter.UNKNOWN_INT_FORMAT, "format %d" % bad_format)
		assert_eq(writer.get_total_bytes(), 0)
		assert_bytes_eq(finalize(writer), [])

	var prescan = memory_writer(64)
	prescan.write_array([Vector2(1, 2)], BinaryWriter.U32, false, 8)
	assert_error(prescan, BinaryWriter.UNKNOWN_INT_FORMAT)
	assert_eq(prescan.get_total_bytes(), 0)

func test_invalid_float_format_zero_bytes() -> void:
	for bad_format in [6, 7, -1, 255]:
		var writer = memory_writer(64)
		writer.write_array(
			[1.0], BinaryWriter.U32, false, BinaryWriter.INT_I64, bad_format
		)
		assert_error(writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT, "format %d" % bad_format)
		assert_eq(writer.get_total_bytes(), 0)
		assert_bytes_eq(finalize(writer), [])

	var prescan = memory_writer(64)
	prescan.write_array(
		[Vector2(1, 2)], BinaryWriter.U32, false, BinaryWriter.INT_I64, 6
	)
	assert_error(prescan, BinaryWriter.UNKNOWN_FLOAT_FORMAT)
	assert_eq(prescan.get_total_bytes(), 0)



# conversions
func test_typed_array_int_matches_plain() -> void:
	var typed: Array[int] = [1, 2, 3]
	var plain: Array = [1, 2, 3]
	var typed_writer = memory_writer(64)
	var plain_writer = memory_writer(64)
	typed_writer.write_array(typed)
	plain_writer.write_array(plain)
	assert_no_error(typed_writer)
	assert_no_error(plain_writer)
	assert_bytes_eq(finalize(typed_writer), finalize(plain_writer))
	assert_eq(typed_writer.get_total_bytes(), plain_writer.get_total_bytes())

func test_packed_int32_array_converts() -> void:
	var packed := PackedInt32Array([1, 2, 3])
	var plain: Array = [1, 2, 3]
	var packed_writer = memory_writer(64)
	var plain_writer = memory_writer(64)
	packed_writer.write_array(packed)
	plain_writer.write_array(plain)
	assert_no_error(packed_writer)
	assert_no_error(plain_writer)
	assert_bytes_eq(finalize(packed_writer), finalize(plain_writer))
	assert_eq(packed_writer.get_total_bytes(), plain_writer.get_total_bytes())



# buffering
func test_small_buffer_write_array_accounting() -> void:
	var arr: Array = [1, "ab"]
	var writer = memory_writer(1)
	writer.write_array(arr)
	assert_no_error(writer)
	var reference = memory_writer(4096)
	reference.write_array(arr)
	var expected := finalize(reference)
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_eq(writer.get_bytes_written(), expected.size())
	assert_eq(writer.get_bytes_pending(), 0)
	assert_bytes_eq(finalize(writer), expected)

func test_array_pending_flush_and_close() -> void:
	var arr: Array = [1, "x"]
	var writer = memory_writer(1024)
	writer.write_array(arr)
	var expected := _bytes([
		_prefix(2, BinaryWriter.U32),
		[TAG_INT] + _le(1, 8),
		[TAG_STRING] + _le(1, 4) + _utf8("x"),
	])
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), expected.size())
	assert_eq(writer.get_bytes_written(), 0)
	writer.flush()
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), expected.size())
	assert_bytes_eq(writer.get_sink().get_data(), expected)

func test_mid_array_error_is_sticky() -> void:
	var writer = memory_writer(64)
	writer.write_array([1, INF])
	assert_error(writer, BinaryWriter.F64_INF)
	var expected := _bytes([
		_prefix(2, BinaryWriter.U32),
		[TAG_INT] + _le(1, 8),
		[TAG_FLOAT],
	])
	assert_eq(writer.get_total_bytes(), expected.size())

	writer.write_array([2])
	writer.write_u8(0xFF)
	assert_error(writer, BinaryWriter.F64_INF)
	assert_eq(writer.get_total_bytes(), expected.size())
	assert_bytes_eq(finalize(writer), expected)

func test_array_after_prior_error_ignored() -> void:
	var writer = memory_writer(64)
	writer.write_u8(256)
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	writer.write_array([1])
	assert_error(writer, BinaryWriter.OUT_OF_RANGE_U8)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])
