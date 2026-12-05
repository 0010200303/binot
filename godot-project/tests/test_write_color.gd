extends "res://tests/framework.gd"

# color variant tag
const TAG_COLOR := 20
const ARRAY_UNKNOWN_TYPE := 39


# helpers
func _bytes(parts: Array) -> PackedByteArray:
	var out := PackedByteArray()
	for part in parts:
		out.append_array(PackedByteArray(part))
	return out

func _f32(value: float) -> Array:
	return Array(PackedFloat32Array([value]).to_byte_array())

func _be_f32(value: float) -> Array:
	var out := _f32(value)
	out.reverse()
	return out

func _color_bytes(color: Color, big: bool = false) -> Array:
	var out: Array = []
	for value in [color.r, color.g, color.b, color.a]:
		out.append_array(_be_f32(value) if big else _f32(value))
	return out

func _le(value: int, width: int) -> Array:
	var out: Array = []
	for i in width:
		out.append((value >> (8 * i)) & 0xFF)
	return out

func _prefix(count: int, kind: int, big: bool = false) -> Array:
	var widths := {
		BinaryWriter.LENGTH_U8: 1,
		BinaryWriter.LENGTH_U16: 2,
		BinaryWriter.LENGTH_U32: 4,
		BinaryWriter.LENGTH_U64: 8,
	}
	var out := _le(count, widths[kind])
	if big:
		out.reverse()
	return out



# direct writer
func test_write_color_default_bytes() -> void:
	var color := Color(0.25, 0.5, 0.75, 1.0)
	var writer = memory_writer(64)
	writer.write_color(color)
	assert_no_error(writer)
	assert_bytes_eq(finalize(writer), _bytes([_color_bytes(color)]))
	assert_eq(writer.get_total_bytes(), 16)

func test_write_color_representative_values() -> void:
	var cases := [
		Color(1.0, 0.0, 0.0, 1.0),
		Color(0.0, 1.0, 0.0, 0.5),
		Color(-0.5, 1.75, 0.0, 2.0),
	]
	for color in cases:
		var writer = memory_writer(64)
		writer.write_color(color)
		assert_no_error(writer, "color %s" % str(color))
		assert_bytes_eq(finalize(writer), _bytes([_color_bytes(color)]))

func test_write_color_big_endian_swaps_components() -> void:
	var color := Color(0.25, 0.5, 0.75, 1.0)
	var writer = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	writer.write_color(color)
	assert_no_error(writer)
	assert_bytes_eq(finalize(writer), _bytes([_color_bytes(color, true)]))

	var native = BinaryWriter.create_to_memory(64, BinaryWriter.NATIVE)
	native.write_color(color)
	var little = memory_writer(64)
	little.write_color(color)
	assert_bytes_eq(finalize(native), finalize(little), "native is little here")

func test_write_color_channel_error_matrix() -> void:
	var cases := [
		[Color(NAN, 0.0, 0.0, 1.0), 0, BinaryWriter.F32_NAN],
		[Color(0.0, NAN, 0.0, 1.0), 4, BinaryWriter.F32_NAN],
		[Color(0.0, 0.0, NAN, 1.0), 8, BinaryWriter.F32_NAN],
		[Color(0.0, 0.0, 0.0, NAN), 12, BinaryWriter.F32_NAN],
		[Color(INF, 0.0, 0.0, 1.0), 0, BinaryWriter.F32_INF],
		[Color(0.0, -INF, 0.0, 1.0), 4, BinaryWriter.F32_INF],
	]
	for case in cases:
		var writer = memory_writer(64)
		writer.write_color(case[0])
		assert_error(writer, case[2], "color %s" % str(case[0]))
		assert_eq(writer.get_total_bytes(), case[1])
		assert_eq(writer.get_bytes_pending(), case[1])
		assert_eq(writer.get_bytes_written(), 0)

func test_write_color_error_is_sticky() -> void:
	var writer = memory_writer(64)
	writer.write_color(Color(0.0, NAN, 0.0, 1.0))
	assert_error(writer, BinaryWriter.F32_NAN)
	writer.write_color(Color(1.0, 1.0, 1.0, 1.0))
	writer.write_u8(1)
	assert_error(writer, BinaryWriter.F32_NAN)
	assert_eq(writer.get_total_bytes(), 4)

func test_write_color_buffering_and_accounting() -> void:
	var color := Color(0.25, 0.5, 0.75, 1.0)
	var writer = memory_writer(64)
	writer.write_color(color)
	assert_no_error(writer)
	assert_eq(writer.get_bytes_pending(), 16)
	assert_eq(writer.get_bytes_written(), 0)
	assert_eq(writer.get_total_bytes(), 16)

	var tiny = memory_writer(4)
	tiny.write_color(color)
	assert_no_error(tiny)
	assert_eq(tiny.get_bytes_pending(), 4)
	assert_eq(tiny.get_bytes_written(), 12)
	assert_eq(tiny.get_total_bytes(), 16)

	var zero = memory_writer(0)
	zero.write_color(color)
	assert_no_error(zero)
	assert_eq(zero.get_bytes_pending(), 0)
	assert_eq(zero.get_total_bytes(), 16)
	assert_bytes_eq(finalize(zero), _bytes([_color_bytes(color)]))

func test_write_color_interleaves_with_other_writes() -> void:
	var color := Color(1.0, 0.0, 0.5, 1.0)
	var writer = memory_writer(64)
	writer.write_u8(0xAA)
	writer.write_color(color)
	writer.write_int(300, (BinaryWriter.LENGTH_U16) | BinaryWriter.INT_NO_TRUNCATE)
	assert_no_error(writer)
	var expected := _bytes([
		[0xAA], _color_bytes(color), _le(300, 2),
	])
	assert_bytes_eq(finalize(writer), expected)



# variant forms
func test_variant_color_matches_direct_payload() -> void:
	var color := Color(0.25, 0.5, 0.75, 1.0)
	var direct = memory_writer(64)
	direct.write_color(color)
	var tagged = memory_writer(64)
	tagged.write_variant(color)
	var untagged = memory_writer(64)
	untagged.write_variant_untagged(color)
	assert_no_error(direct)
	assert_no_error(tagged)
	assert_no_error(untagged)
	var payload := finalize(direct)
	assert_bytes_eq(finalize(tagged), _bytes([[TAG_COLOR], Array(payload)]))
	assert_bytes_eq(finalize(untagged), payload)

func test_variant_color_big_endian() -> void:
	var color := Color(0.25, 0.5, 0.75, 1.0)
	var direct = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	direct.write_color(color)
	var tagged = BinaryWriter.create_to_memory(64, BinaryWriter.BIG)
	tagged.write_variant(color)
	assert_bytes_eq(
		finalize(tagged),
		_bytes([[TAG_COLOR], Array(finalize(direct))])
	)

func test_variant_color_float_format_is_ignored() -> void:
	var color := Color(0.25, 0.5, 0.75, 1.0)
	var default_writer = memory_writer(64)
	default_writer.write_variant(color)
	var f64_writer = memory_writer(64)
	f64_writer.write_variant(color, BinaryWriter.LENGTH_U64, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_no_error(default_writer)
	assert_no_error(f64_writer)
	assert_bytes_eq(finalize(default_writer), finalize(f64_writer))
	assert_eq(finalize(f64_writer).size(), 1 + 16)

func test_variant_color_error_after_tag() -> void:
	var writer = memory_writer(64)
	writer.write_variant(Color(NAN, 0.0, 0.0, 1.0))
	assert_error(writer, BinaryWriter.F32_NAN)
	assert_eq(writer.get_total_bytes(), 1, "variant tag is written first")
	assert_bytes_eq(finalize(writer), [TAG_COLOR])

	var later = memory_writer(64)
	later.write_variant(Color(0.0, NAN, 0.0, 1.0))
	assert_error(later, BinaryWriter.F32_NAN)
	assert_eq(later.get_total_bytes(), 1 + 4)

func test_color_in_homogeneous_array_matches_direct_payload() -> void:
	var color := Color(0.25, 0.5, 0.75, 1.0)
	var direct = memory_writer(64)
	direct.write_color(color)
	var writer = memory_writer(64)
	writer.write_array([color], BinaryWriter.LENGTH_U8)
	assert_no_error(writer)
	var data := finalize(writer)
	assert_eq(data[0], 1)
	assert_eq(data[1], TAG_COLOR | ARRAY_HOMOGENEOUS_MASK)
	assert_bytes_eq(data.slice(2), finalize(direct))

func test_color_in_typed_array_matches_direct_payload() -> void:
	var colors: Array[Color] = [Color(0.25, 0.5, 0.75, 1.0), Color(0.0, 1.0, 0.0, 0.5)]
	var direct = memory_writer(64)
	for color in colors:
		direct.write_color(color)
	var writer = memory_writer(64)
	writer.write_array(colors)
	assert_no_error(writer)
	var data := finalize(writer)
	assert_eq(data[4], TAG_COLOR | ARRAY_TYPED_MASK)
	# typed array writes each color payload directly after the masked tag
	var expected_payload := _bytes([])
	for color in colors:
		expected_payload.append_array(PackedByteArray(_color_bytes(color)))
	assert_bytes_eq(data.slice(5), expected_payload)
	assert_eq(data.size(), 5 + 32)

func test_color_in_mixed_array_carries_unknown_tag() -> void:
	var color := Color(0.25, 0.5, 0.75, 1.0)
	var writer = memory_writer(64)
	writer.write_array([1, color], BinaryWriter.LENGTH_U8)
	assert_no_error(writer)
	var expected := _bytes([
		[2], [ARRAY_UNKNOWN_TYPE], [2], _le(1, 8), [TAG_COLOR],
		_color_bytes(color),
	])
	assert_bytes_eq(finalize(writer), expected)
