extends "res://tests/framework.gd"

# write_float dispatches to the six f32/f64 writers; the default follows engine real_t
# gdscript canonicalises -0.0 literals here; f64 min normal is built with pow
# native endian is checked against packed-array byte order



# helpers
func _concat(parts: Array) -> PackedByteArray:
	var out := PackedByteArray()
	for part in parts:
		out.append_array(PackedByteArray(part))
	return out

func _negate(value: float) -> float:
	return -value

# runtime negative zero
func _negative_zero() -> float:
	return _negate(0.0)

func _f32_formats() -> Array:
	return [
		BinaryWriter.F32,
		(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN),
		(BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF),
	]

func _f64_formats() -> Array:
	return [
		BinaryWriter.F64,
		(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN),
		(BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF),
	]

func _f64_bytes(value: float) -> Array:
	return Array(PackedFloat64Array([value]).to_byte_array())



# exact little-endian bytes
func test_f32_exact_bytes_all_formats() -> void:
	# every f32 format writes the same bytes for finite values
	var values := [1.5, -1.5, 0.0, _negative_zero(), 0.1, 1.0 / 3.0]
	var expected := [
		0x00, 0x00, 0xc0, 0x3f, # 1.5
		0x00, 0x00, 0xc0, 0xbf, # -1.5
		0x00, 0x00, 0x00, 0x00, # 0.0
		0x00, 0x00, 0x00, 0x80, # -0.0
		0xcd, 0xcc, 0xcc, 0x3d, # 0.1 as f32
		0xab, 0xaa, 0xaa, 0x3e, # 1/3 as f32
	]
	for float_format in _f32_formats():
		var writer = memory_writer(1024)
		for value in values:
			writer.write_float(value, float_format)
		assert_no_error(writer)
		assert_eq(writer.get_total_bytes(), 24)
		assert_bytes_eq(finalize(writer), expected)

func test_f64_exact_bytes_all_formats() -> void:
	# every f64 format writes the same bytes for finite values
	var values := [1.5, -1.5, 0.0, _negative_zero(), 0.1, 1.0 / 3.0]
	var expected := [
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf8, 0x3f, # 1.5
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf8, 0xbf, # -1.5
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, # 0.0
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x80, # -0.0
		0x9a, 0x99, 0x99, 0x99, 0x99, 0x99, 0xb9, 0x3f, # 0.1
		0x55, 0x55, 0x55, 0x55, 0x55, 0x55, 0xd5, 0x3f, # 1/3
	]
	for float_format in _f64_formats():
		var writer = memory_writer(1024)
		for value in values:
			writer.write_float(value, float_format)
		assert_no_error(writer)
		assert_eq(writer.get_total_bytes(), 48)
		assert_bytes_eq(finalize(writer), expected)

func test_f32_extreme_bytes_all_formats() -> void:
	var values := [
		3.4028234663852886e38, # f32 max
		1.1754943508222875e-38, # f32 min normal
		1.401298464324817e-45, # smallest f32 subnormal
	]
	var expected := [
		0xff, 0xff, 0x7f, 0x7f, # 0x7f7fffff
		0x00, 0x00, 0x80, 0x00, # 0x00800000
		0x01, 0x00, 0x00, 0x00, # 0x00000001
	]
	for float_format in _f32_formats():
		var writer = memory_writer(1024)
		for value in values:
			writer.write_float(value, float_format)
		assert_no_error(writer)
		assert_bytes_eq(finalize(writer), expected)

func test_f64_extreme_bytes_all_formats() -> void:
	var values := [
		1.7976931348623157e308, # f64 max
		pow(2.0, -1022.0), # f64 min normal
	]
	var expected := [
		0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xef, 0x7f, # 0x7fefffffffffffff
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, # 0x0010000000000000
	]
	for float_format in _f64_formats():
		var writer = memory_writer(1024)
		for value in values:
			writer.write_float(value, float_format)
		assert_no_error(writer)
		assert_bytes_eq(finalize(writer), expected)



# default format
func test_default_format_follows_engine_precision() -> void:
	var writer = memory_writer(1024)
	writer.write_float(1.5) # omitted float_format -> DEFAULT_FLOAT_FORMAT
	assert_eq(writer.get_total_bytes(), default_float_width())
	writer.write_float(1.5, (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_eq(writer.get_total_bytes(), default_float_width() + 8)
	assert_no_error(writer)
	assert_bytes_eq(finalize(writer), _default_float(1.5) + _f64_bytes(1.5))

func test_omitted_format_matches_explicit_default() -> void:
	var omitted = memory_writer(64)
	omitted.write_float(1.5)
	var explicit = memory_writer(64)
	explicit.write_float(1.5, BinaryWriter.DEFAULT_FLOAT_FORMAT)
	assert_no_error(omitted)
	assert_no_error(explicit)
	assert_eq(omitted.get_total_bytes(), default_float_width())
	assert_eq(explicit.get_total_bytes(), default_float_width())
	assert_bytes_eq(finalize(omitted), _default_float(1.5))
	assert_bytes_eq(finalize(explicit), _default_float(1.5))

func test_default_float_format_matches_build() -> void:
	# this build uses f32 as godot real_t, so the default format is f32
	assert_true(default_float_is_f32())
	assert_eq(BinaryWriter.DEFAULT_FLOAT_FORMAT, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_eq(default_float_width(), 4)
	assert_eq(default_float_nan_error(), BinaryWriter.F32_NAN)
	assert_eq(default_float_inf_error(), BinaryWriter.F32_INF)

func test_omitted_format_rejects_nan_and_infinity() -> void:
	var nan_writer = memory_writer(64)
	nan_writer.write_float(NAN) # omitted -> default format
	assert_error(nan_writer, default_float_nan_error())
	assert_eq(nan_writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(nan_writer), [])

	var inf_writer = memory_writer(64)
	inf_writer.write_float(INF)
	assert_error(inf_writer, default_float_inf_error())
	assert_eq(inf_writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(inf_writer), [])

	var negative_inf_writer = memory_writer(64)
	negative_inf_writer.write_float(-INF)
	assert_error(negative_inf_writer, default_float_inf_error())
	assert_eq(negative_inf_writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(negative_inf_writer), [])



# special values
func test_f32_inf_nan_accepts_special_values() -> void:
	var writer = memory_writer(64)
	writer.write_float(NAN, BinaryWriter.F32)
	writer.write_float(INF, BinaryWriter.F32)
	writer.write_float(-INF, BinaryWriter.F32)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 12)
	var expected := _concat([
		PackedFloat32Array([NAN]).to_byte_array(),
		[0x00, 0x00, 0x80, 0x7f], # +inf
		[0x00, 0x00, 0x80, 0xff], # -inf
	])
	assert_bytes_eq(finalize(writer), expected)

func test_f32_inf_accepts_infinity_rejects_nan() -> void:
	var writer = memory_writer(64)
	writer.write_float(INF, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN))
	writer.write_float(-INF, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN))
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 8)
	assert_bytes_eq(finalize(writer), [
		0x00, 0x00, 0x80, 0x7f, # +inf
		0x00, 0x00, 0x80, 0xff, # -inf
	])

	var rejected = memory_writer(64)
	rejected.write_float(NAN, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN))
	assert_error(rejected, BinaryWriter.F32_NAN)
	assert_eq(rejected.get_total_bytes(), 0)
	assert_bytes_eq(finalize(rejected), [])

func test_f32_rejects_nan_and_infinity() -> void:
	var nan_writer = memory_writer(64)
	nan_writer.write_float(NAN, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(nan_writer, BinaryWriter.F32_NAN)
	assert_eq(nan_writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(nan_writer), [])

	var inf_writer = memory_writer(64)
	inf_writer.write_float(INF, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(inf_writer, BinaryWriter.F32_INF)
	assert_eq(inf_writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(inf_writer), [])

	var negative_inf_writer = memory_writer(64)
	negative_inf_writer.write_float(-INF, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(negative_inf_writer, BinaryWriter.F32_INF)
	assert_eq(negative_inf_writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(negative_inf_writer), [])

func test_f64_inf_nan_accepts_special_values() -> void:
	var writer = memory_writer(64)
	writer.write_float(NAN, BinaryWriter.F64)
	writer.write_float(INF, BinaryWriter.F64)
	writer.write_float(-INF, BinaryWriter.F64)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 24)
	var expected := _concat([
		PackedFloat64Array([NAN]).to_byte_array(),
		[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0x7f], # +inf
		[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0xff], # -inf
	])
	assert_bytes_eq(finalize(writer), expected)

func test_f64_inf_accepts_infinity_rejects_nan() -> void:
	var writer = memory_writer(64)
	writer.write_float(INF, (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN))
	writer.write_float(-INF, (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN))
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 16)
	assert_bytes_eq(finalize(writer), [
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0x7f, # +inf
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0xff, # -inf
	])

	var rejected = memory_writer(64)
	rejected.write_float(NAN, (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN))
	assert_error(rejected, BinaryWriter.F64_NAN)
	assert_eq(rejected.get_total_bytes(), 0)
	assert_bytes_eq(finalize(rejected), [])

func test_f64_rejects_nan_and_infinity() -> void:
	var nan_writer = memory_writer(64)
	nan_writer.write_float(NAN, (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(nan_writer, BinaryWriter.F64_NAN)
	assert_eq(nan_writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(nan_writer), [])

	var inf_writer = memory_writer(64)
	inf_writer.write_float(INF, (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(inf_writer, BinaryWriter.F64_INF)
	assert_eq(inf_writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(inf_writer), [])

	var negative_inf_writer = memory_writer(64)
	negative_inf_writer.write_float(-INF, (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(negative_inf_writer, BinaryWriter.F64_INF)
	assert_eq(negative_inf_writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(negative_inf_writer), [])

func test_oversized_double_across_f32_formats() -> void:
	# 1e39 overflows f32 -> +inf, so only the inf and inf_nan variants accept it
	var plain = memory_writer(64)
	plain.write_float(1.0e39, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(plain, BinaryWriter.F32_INF)
	assert_eq(plain.get_total_bytes(), 0)
	assert_bytes_eq(finalize(plain), [])

	var negative_plain = memory_writer(64)
	negative_plain.write_float(-1.0e39, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(negative_plain, BinaryWriter.F32_INF)
	assert_eq(negative_plain.get_total_bytes(), 0)
	assert_bytes_eq(finalize(negative_plain), [])

	var inf_ok = memory_writer(64)
	inf_ok.write_float(1.0e39, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN))
	assert_no_error(inf_ok)
	assert_bytes_eq(finalize(inf_ok), [0x00, 0x00, 0x80, 0x7f]) # +inf

	var inf_nan_ok = memory_writer(64)
	inf_nan_ok.write_float(1.0e39, BinaryWriter.F32)
	assert_no_error(inf_nan_ok)
	assert_bytes_eq(finalize(inf_nan_ok), [0x00, 0x00, 0x80, 0x7f]) # +inf



# endianness
func test_f32_formats_big_endian() -> void:
	var values := [1.5, -1.5, 0.0, _negative_zero(), 0.1]
	var expected := [
		0x3f, 0xc0, 0x00, 0x00, # 1.5
		0xbf, 0xc0, 0x00, 0x00, # -1.5
		0x00, 0x00, 0x00, 0x00, # 0.0
		0x80, 0x00, 0x00, 0x00, # -0.0
		0x3d, 0xcc, 0xcc, 0xcd, # 0.1 as f32
	]
	for float_format in _f32_formats():
		var writer = BinaryWriter.create_to_memory(1024, BinaryWriter.BIG)
		assert_eq(writer.get_endian(), BinaryWriter.BIG)
		for value in values:
			writer.write_float(value, float_format)
		assert_no_error(writer)
		assert_eq(writer.get_total_bytes(), 20)
		assert_bytes_eq(finalize(writer), expected)

func test_f64_formats_big_endian() -> void:
	var values := [1.5, -1.5, 0.0, _negative_zero(), 0.1]
	var expected := [
		0x3f, 0xf8, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, # 1.5
		0xbf, 0xf8, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, # -1.5
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, # 0.0
		0x80, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, # -0.0
		0x3f, 0xb9, 0x99, 0x99, 0x99, 0x99, 0x99, 0x9a, # 0.1
	]
	for float_format in _f64_formats():
		var writer = BinaryWriter.create_to_memory(1024, BinaryWriter.BIG)
		assert_eq(writer.get_endian(), BinaryWriter.BIG)
		for value in values:
			writer.write_float(value, float_format)
		assert_no_error(writer)
		assert_eq(writer.get_total_bytes(), 40)
		assert_bytes_eq(finalize(writer), expected)

func test_f32_formats_native_endian() -> void:
	var values := [1.5, -1.5, 0.0, _negative_zero(), 0.1]
	for float_format in _f32_formats():
		var writer = BinaryWriter.create_to_memory(1024, BinaryWriter.NATIVE)
		assert_eq(writer.get_endian(), BinaryWriter.NATIVE)
		for value in values:
			writer.write_float(value, float_format)
		assert_no_error(writer)
		var expected := PackedByteArray()
		for value in values:
			expected.append_array(PackedFloat32Array([value]).to_byte_array())
		assert_bytes_eq(finalize(writer), expected)

func test_f64_formats_native_endian() -> void:
	var values := [1.5, -1.5, 0.0, _negative_zero(), 0.1]
	for float_format in _f64_formats():
		var writer = BinaryWriter.create_to_memory(1024, BinaryWriter.NATIVE)
		assert_eq(writer.get_endian(), BinaryWriter.NATIVE)
		for value in values:
			writer.write_float(value, float_format)
		assert_no_error(writer)
		var expected := PackedByteArray()
		for value in values:
			expected.append_array(PackedFloat64Array([value]).to_byte_array())
		assert_bytes_eq(finalize(writer), expected)



# invalid formats
func test_invalid_float_formats_rejected() -> void:
	for float_format in [8, 14, 255, -1]:
		var writer = memory_writer(1024)
		writer.write_float(1.5, float_format)
		assert_error(writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT)
		assert_true(writer.has_error())
		assert_eq(writer.get_bytes_pending(), 0)
		assert_eq(writer.get_bytes_written(), 0)
		assert_eq(writer.get_total_bytes(), 0)
		assert_bytes_eq(finalize(writer), [])

func test_invalid_format_then_valid_write_ignored() -> void:
	var writer = memory_writer(1024)
	writer.write_float(1.5, 8) # invalid format
	assert_error(writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT)
	writer.write_float(1.5) # valid, ignored after error
	assert_error(writer, BinaryWriter.UNKNOWN_FLOAT_FORMAT)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])



# accounting
func test_write_float_byte_accounting() -> void:
	var default_width := default_float_width()
	var writer = memory_writer(1024)
	writer.write_float(1.5) # DEFAULT_FLOAT_FORMAT
	assert_eq(writer.get_bytes_pending(), default_width)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), default_width)

	writer.write_float(-1.5, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF)) # 4 bytes
	assert_eq(writer.get_bytes_pending(), default_width + 4)
	assert_eq(writer.get_total_bytes(), default_width + 4)

	writer.write_float(2.0, BinaryWriter.F32) # 4 bytes
	assert_eq(writer.get_bytes_pending(), default_width + 8)
	assert_eq(writer.get_total_bytes(), default_width + 8)

	writer.flush()
	assert_eq(writer.get_bytes_written(), default_width + 8)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), default_width + 8)
	assert_bytes_eq(finalize(writer), _default_float(1.5) + [
		0x00, 0x00, 0xc0, 0xbf, # f32 -1.5
		0x00, 0x00, 0x00, 0x40, # f32 2.0
	])

func test_small_buffer_flushes_before_default_float() -> void:
	# the default float width does not fit behind the pending 4-byte f32,
	# so the pending bytes flush first
	var default_width := default_float_width()
	var writer = memory_writer(4 + default_width - 1)
	writer.write_float(1.5, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	writer.write_float(1.5)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_written(), 4)
	assert_eq(writer.get_bytes_pending(), default_width)
	assert_eq(writer.get_total_bytes(), 4 + default_width)
	assert_bytes_eq(
		finalize(writer),
		[0x00, 0x00, 0xc0, 0x3f] + _default_float(1.5) # f32 1.5, then default 1.5
	)

func test_direct_sink_write_with_zero_buffer() -> void:
	var writer = BinaryWriter.create_to_memory() # buffer_size 0
	writer.write_float(1.5, BinaryWriter.F32)
	assert_no_error(writer)
	assert_eq(writer.get_buffer_size(), 0)
	assert_eq(writer.get_bytes_written(), 4)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 4)
	assert_bytes_eq(finalize(writer), [0x00, 0x00, 0xc0, 0x3f])

func test_write_float_error_is_sticky() -> void:
	var writer = memory_writer(64)
	writer.write_float(NAN, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(writer, BinaryWriter.F32_NAN)

	# later failures and valid writes do not replace the first error
	writer.write_float(INF, (BinaryWriter.F32 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_error(writer, BinaryWriter.F32_NAN)
	writer.write_float(1.5)
	assert_error(writer, BinaryWriter.F32_NAN)
	writer.write_float(1.5, 8) # invalid wrapper, still sticky
	assert_error(writer, BinaryWriter.F32_NAN)

	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])
