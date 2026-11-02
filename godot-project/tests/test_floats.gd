extends "res://tests/framework.gd"

# expected bytes are explicit ieee-754 little-endian, big-endian cases are reversed
# native endian is checked against packed-array byte order
# gdscript canonicalises -0.0 literals; sub-f64-normal decimals parse as -0.0 here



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



# little-endian bytes
func test_f32_exact_bytes_little_endian() -> void:
	var writer = memory_writer(1024)
	writer.write_f32(0.0)
	writer.write_f32(_negative_zero())
	writer.write_f32(1.0)
	writer.write_f32(-1.0)
	writer.write_f32(0.5)
	writer.write_f32(0.1)
	writer.write_f32(1.0 / 3.0)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 28)
	assert_bytes_eq(finalize(writer), [
		0x00, 0x00, 0x00, 0x00, # 0.0
		0x00, 0x00, 0x00, 0x80, # -0.0
		0x00, 0x00, 0x80, 0x3f, # 1.0
		0x00, 0x00, 0x80, 0xbf, # -1.0
		0x00, 0x00, 0x00, 0x3f, # 0.5
		0xcd, 0xcc, 0xcc, 0x3d, # 0.1 as f32
		0xab, 0xaa, 0xaa, 0x3e, # 1/3 as f32
	])

func test_f32_extreme_bytes_little_endian() -> void:
	var writer = memory_writer(1024)
	writer.write_f32(3.4028234663852886e38) # f32 max
	writer.write_f32(1.1754943508222875e-38) # f32 min normal
	writer.write_f32(1.401298464324817e-45) # smallest f32 subnormal
	writer.write_f32(1.1754942106924411e-38) # largest f32 subnormal
	assert_no_error(writer)
	assert_bytes_eq(finalize(writer), [
		0xff, 0xff, 0x7f, 0x7f, # 0x7f7fffff
		0x00, 0x00, 0x80, 0x00, # 0x00800000
		0x01, 0x00, 0x00, 0x00, # 0x00000001
		0xff, 0xff, 0x7f, 0x00, # 0x007fffff
	])

func test_f32_big_endian_bytes() -> void:
	var writer = BinaryWriter.create_to_memory(1024, BinaryWriter.BIG)
	assert_eq(writer.get_endian(), BinaryWriter.BIG)
	writer.write_f32(0.0)
	writer.write_f32(_negative_zero())
	writer.write_f32(1.0)
	writer.write_f32(-1.0)
	writer.write_f32(0.5)
	writer.write_f32(0.1)
	assert_no_error(writer)
	assert_bytes_eq(finalize(writer), [
		0x00, 0x00, 0x00, 0x00, # 0.0
		0x80, 0x00, 0x00, 0x00, # -0.0
		0x3f, 0x80, 0x00, 0x00, # 1.0
		0xbf, 0x80, 0x00, 0x00, # -1.0
		0x3f, 0x00, 0x00, 0x00, # 0.5
		0x3d, 0xcc, 0xcc, 0xcd, # 0.1 as f32
	])

func test_f64_exact_bytes_little_endian() -> void:
	var writer = memory_writer(1024)
	writer.write_f64(0.0)
	writer.write_f64(_negative_zero())
	writer.write_f64(1.0)
	writer.write_f64(-1.0)
	writer.write_f64(0.5)
	writer.write_f64(0.1)
	writer.write_f64(1.0 / 3.0)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 56)
	assert_bytes_eq(finalize(writer), [
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, # 0.0
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x80, # -0.0
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0x3f, # 1.0
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0xbf, # -1.0
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xe0, 0x3f, # 0.5
		0x9a, 0x99, 0x99, 0x99, 0x99, 0x99, 0xb9, 0x3f, # 0.1
		0x55, 0x55, 0x55, 0x55, 0x55, 0x55, 0xd5, 0x3f, # 1/3
	])

func test_f64_extreme_bytes_little_endian() -> void:
	var writer = memory_writer(1024)
	writer.write_f64(1.7976931348623157e308) # f64 max
	writer.write_f64(pow(2.0, -1022.0)) # f64 min normal, 0x0010000000000000
	assert_no_error(writer)
	assert_bytes_eq(finalize(writer), [
		0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xef, 0x7f, # 0x7fefffffffffffff
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x10, 0x00, # 0x0010000000000000
	])

func test_f64_big_endian_bytes() -> void:
	var writer = BinaryWriter.create_to_memory(1024, BinaryWriter.BIG)
	assert_eq(writer.get_endian(), BinaryWriter.BIG)
	writer.write_f64(0.0)
	writer.write_f64(_negative_zero())
	writer.write_f64(1.0)
	writer.write_f64(-1.0)
	writer.write_f64(0.5)
	writer.write_f64(0.1)
	assert_no_error(writer)
	assert_bytes_eq(finalize(writer), [
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, # 0.0
		0x80, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, # -0.0
		0x3f, 0xf0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, # 1.0
		0xbf, 0xf0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, # -1.0
		0x3f, 0xe0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, # 0.5
		0x3f, 0xb9, 0x99, 0x99, 0x99, 0x99, 0x99, 0x9a, # 0.1
	])



# native endian
func test_f32_native_endian_matches_engine_byte_order() -> void:
	var values := [0.0, _negative_zero(), 1.0, -1.0, 0.5, 0.1, 1.0 / 3.0]
	var writer = BinaryWriter.create_to_memory(1024, BinaryWriter.NATIVE)
	assert_eq(writer.get_endian(), BinaryWriter.NATIVE)
	for value in values:
		writer.write_f32(value)
	assert_no_error(writer)
	var expected := PackedByteArray()
	for value in values:
		expected.append_array(PackedFloat32Array([value]).to_byte_array())
	assert_bytes_eq(finalize(writer), expected)

func test_f64_native_endian_matches_engine_byte_order() -> void:
	var values := [0.0, _negative_zero(), 1.0, -1.0, 0.5, 0.1, 1.0 / 3.0]
	var writer = BinaryWriter.create_to_memory(1024, BinaryWriter.NATIVE)
	assert_eq(writer.get_endian(), BinaryWriter.NATIVE)
	for value in values:
		writer.write_f64(value)
	assert_no_error(writer)
	var expected := PackedByteArray()
	for value in values:
		expected.append_array(PackedFloat64Array([value]).to_byte_array())
	assert_bytes_eq(finalize(writer), expected)



# write_f32 errors
func test_f32_rejects_nan() -> void:
	var writer = memory_writer(64)
	writer.write_f32(NAN)
	assert_error(writer, BinaryWriter.F32_NAN)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])

func test_f32_rejects_infinity() -> void:
	var positive = memory_writer(64)
	positive.write_f32(INF)
	assert_error(positive, BinaryWriter.FORMAT_F32_INF)
	assert_eq(positive.get_total_bytes(), 0)
	assert_bytes_eq(finalize(positive), [])

	var negative = memory_writer(64)
	negative.write_f32(-INF)
	assert_error(negative, BinaryWriter.FORMAT_F32_INF)
	assert_eq(negative.get_total_bytes(), 0)
	assert_bytes_eq(finalize(negative), [])

func test_f32_oversized_double_reports_inf() -> void:
	# beyond-f32-range doubles cast to inf -> F32_INF
	var positive = memory_writer(64)
	positive.write_f32(1.0e39)
	assert_error(positive, BinaryWriter.FORMAT_F32_INF)
	assert_eq(positive.get_total_bytes(), 0)
	assert_bytes_eq(finalize(positive), [])

	var negative = memory_writer(64)
	negative.write_f32(-1.0e39)
	assert_error(negative, BinaryWriter.FORMAT_F32_INF)
	assert_eq(negative.get_total_bytes(), 0)
	assert_bytes_eq(finalize(negative), [])

func test_f32_inf_variant_accepts_infinity_rejects_nan() -> void:
	var writer = memory_writer(64)
	writer.write_f32_inf(INF)
	writer.write_f32_inf(-INF)
	writer.write_f32_inf(1.5)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 12)
	assert_bytes_eq(finalize(writer), [
		0x00, 0x00, 0x80, 0x7f, # +inf
		0x00, 0x00, 0x80, 0xff, # -inf
		0x00, 0x00, 0xc0, 0x3f, # 1.5
	])

	var rejected = memory_writer(64)
	rejected.write_f32_inf(NAN)
	assert_error(rejected, BinaryWriter.F32_NAN)
	assert_eq(rejected.get_total_bytes(), 0)
	assert_bytes_eq(finalize(rejected), [])

func test_f32_inf_nan_variant_accepts_nan_and_infinity() -> void:
	var writer = memory_writer(64)
	writer.write_f32_inf_nan(NAN)
	writer.write_f32_inf_nan(INF)
	writer.write_f32_inf_nan(-INF)
	writer.write_f32_inf_nan(1.0)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 16)
	var expected := _concat([
		PackedFloat32Array([NAN]).to_byte_array(),
		[0x00, 0x00, 0x80, 0x7f],
		[0x00, 0x00, 0x80, 0xff],
		[0x00, 0x00, 0x80, 0x3f],
	])
	assert_bytes_eq(finalize(writer), expected)



# write_f64 errors
func test_f64_rejects_nan() -> void:
	var writer = memory_writer(64)
	writer.write_f64(NAN)
	assert_error(writer, BinaryWriter.F64_NAN)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])

func test_f64_rejects_infinity() -> void:
	var positive = memory_writer(64)
	positive.write_f64(INF)
	assert_error(positive, BinaryWriter.F64_INF)
	assert_eq(positive.get_total_bytes(), 0)
	assert_bytes_eq(finalize(positive), [])

	var negative = memory_writer(64)
	negative.write_f64(-INF)
	assert_error(negative, BinaryWriter.F64_INF)
	assert_eq(negative.get_total_bytes(), 0)
	assert_bytes_eq(finalize(negative), [])

func test_f64_inf_variant_accepts_infinity_rejects_nan() -> void:
	var writer = memory_writer(64)
	writer.write_f64_inf(INF)
	writer.write_f64_inf(-INF)
	writer.write_f64_inf(1.5)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 24)
	assert_bytes_eq(finalize(writer), [
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0x7f, # +inf
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0xff, # -inf
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf8, 0x3f, # 1.5
	])

	var rejected = memory_writer(64)
	rejected.write_f64_inf(NAN)
	assert_error(rejected, BinaryWriter.F64_NAN)
	assert_eq(rejected.get_total_bytes(), 0)
	assert_bytes_eq(finalize(rejected), [])

func test_f64_inf_nan_variant_accepts_nan_and_infinity() -> void:
	var writer = memory_writer(64)
	writer.write_f64_inf_nan(NAN)
	writer.write_f64_inf_nan(INF)
	writer.write_f64_inf_nan(-INF)
	writer.write_f64_inf_nan(1.0)
	assert_no_error(writer)
	assert_eq(writer.get_total_bytes(), 32)
	var expected := _concat([
		PackedFloat64Array([NAN]).to_byte_array(),
		[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0x7f],
		[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0xff],
		[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0x3f],
	])
	assert_bytes_eq(finalize(writer), expected)



# accounting and errors
func test_float_byte_counts_and_flush() -> void:
	var writer = memory_writer(1024)
	writer.write_f32(1.0)
	assert_eq(writer.get_bytes_pending(), 4)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 4)

	writer.write_f64(2.0)
	assert_eq(writer.get_bytes_pending(), 12)
	assert_eq(writer.get_total_bytes(), 12)

	writer.flush()
	assert_eq(writer.get_bytes_written(), 12)
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 12)

	writer.write_f64(1.0)
	assert_eq(writer.get_total_bytes(), 20)
	assert_bytes_eq(finalize(writer), [
		0x00, 0x00, 0x80, 0x3f, # f32 1.0
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, # f64 2.0
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0x3f, # f64 1.0
	])

func test_mixed_float_sequence_overflows_small_buffer() -> void:
	# 8-byte f64 behind pending 4-byte f32 flushes the f32 first
	var writer = memory_writer(8)
	writer.write_f32(1.0)
	writer.write_f64(2.0)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_written(), 4)
	assert_eq(writer.get_bytes_pending(), 8)
	assert_eq(writer.get_total_bytes(), 12)
	assert_bytes_eq(finalize(writer), [
		0x00, 0x00, 0x80, 0x3f, # f32 1.0
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, # f64 2.0
	])

func test_float_error_precedence_and_prior_error_interaction() -> void:
	var writer = memory_writer(64)
	writer.write_f32(NAN)
	assert_error(writer, BinaryWriter.F32_NAN)

	# errors are sticky: later failing checks do not overwrite
	writer.write_f32(INF)
	assert_error(writer, BinaryWriter.F32_NAN)
	writer.write_f64(NAN)
	assert_error(writer, BinaryWriter.F32_NAN)

	# valid write after an error writes nothing
	writer.write_f32(1.0)
	assert_error(writer, BinaryWriter.F32_NAN)
	writer.write_f32_inf_nan(NAN)
	assert_error(writer, BinaryWriter.F32_NAN)

	# rejected writes never change the counters
	assert_eq(writer.get_bytes_pending(), 0)
	assert_eq(writer.get_total_bytes(), 0)
	assert_bytes_eq(finalize(writer), [])

func test_float_writer_defaults_are_little_endian() -> void:
	var writer = BinaryWriter.new()
	assert_no_error(writer)
	assert_eq(writer.get_endian(), BinaryWriter.LITTLE)
	assert_eq(writer.get_buffer_size(), 8 * 1024 * 1024)
	writer.write_f32(1.0)
	writer.write_f64(1.0)
	assert_eq(writer.get_total_bytes(), 12)
	assert_bytes_eq(finalize(writer), [
		0x00, 0x00, 0x80, 0x3f,
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0x3f,
	])
