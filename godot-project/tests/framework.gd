# each test suite extends this file and the
# runner (run_tests.gd) runs the test functions
extends RefCounted

# array type tag masks (see BinaryWriter TYPED_MASK/HOMOGENEOUS_MASK)
const ARRAY_TYPED_MASK := 0x80
const ARRAY_HOMOGENEOUS_MASK := 0x40

var current_test: String = ""

var _failures: Array[Dictionary] = []
var _assertions: int = 0

func before_each() -> void:
	pass

func after_each() -> void:
	pass



# assertions
func fail(message: String) -> bool:
	_failures.append({
		"test": current_test,
		"message": message,
	})
	return false

func get_failures() -> Array[Dictionary]:
	return _failures

func get_assertion_count() -> int:
	return _assertions

func _record(condition: bool, message: String) -> bool:
	_assertions += 1
	if condition:
		return true
	fail(message)
	return false

func assert_true(condition: bool, message: String = "") -> bool:
	return _record(condition, _msg(message, "expected true, got false"))

func assert_false(condition: bool, message: String = "") -> bool:
	return _record(not condition, _msg(message, "expected false, got true"))

func assert_eq(actual: Variant, expected: Variant, message: String = "") -> bool:
	return _record(
		actual == expected,
		_msg(message, "expected %s, got %s" % [_fmt(expected), _fmt(actual)])
	)

func assert_ne(actual: Variant, unexpected: Variant, message: String = "") -> bool:
	return _record(
		actual != unexpected,
		_msg(message, "expected value to differ from %s" % _fmt(unexpected))
	)

func assert_is_null(value: Variant, message: String = "") -> bool:
	return _record(value == null, _msg(message, "expected null, got %s" % _fmt(value)))

func assert_not_null(value: Variant, message: String = "") -> bool:
	return _record(value != null, _msg(message, "expected non-null value"))

func assert_almost_eq(actual: float, expected: float, epsilon: float = 0.000001, message: String = "") -> bool:
	return _record(
		absf(actual - expected) <= epsilon,
		_msg(message, "expected %s +/- %s, got %s" % [expected, epsilon, actual])
	)

func assert_bytes_eq(actual: PackedByteArray, expected: Variant, message: String = "") -> bool:
	var wanted := _to_bytes(expected)
	if actual == wanted:
		_assertions += 1
		return true
	return fail(_msg(message, "expected bytes [%s], got [%s]" % [_hex(wanted), _hex(actual)]))

func assert_bytes_ne(actual: PackedByteArray, unexpected: Variant, message: String = "") -> bool:
	var not_wanted := _to_bytes(unexpected)
	return _record(actual != not_wanted, _msg(message, "expected bytes to differ from [%s]" % _hex(not_wanted)))

func assert_no_error(writer, message: String = "") -> bool:
	return _record(
		writer.has_error() == false,
		_msg(message, "expected no error, got %s" % _error_name(writer.get_error()))
	)

func assert_error(writer, expected: int, message: String = "") -> bool:
	if writer.get_error() == expected:
		_assertions += 1
		return true
	return fail(_msg(
		message,
		"expected error %s, got %s" % [_error_name(expected), _error_name(writer.get_error())]
	))



# helpers
# writes pending buffer to the sink and return sinks bytes
func finalize(writer) -> PackedByteArray:
	writer.close()
	return writer.get_sink().get_data()

# creates BinaryWriter backed by MemorySink
func memory_writer(buffer_size: int = 1024, endian: int = 0):
	return BinaryWriter.create_to_memory(buffer_size, endian)

# write_float, write_variant, write_array and the vector writers default to
# DEFAULT_FLOAT_FORMAT, which follows the engine's real_t precision
func default_float_is_f32() -> bool:
	return (BinaryWriter.DEFAULT_FLOAT_FORMAT & BinaryWriter.F64) == 0

func default_float_width() -> int:
	return 4 if default_float_is_f32() else 8

# native (little endian on this host) bytes of value in the default float width
func _default_float(value: float) -> Array:
	if default_float_is_f32():
		return Array(PackedFloat32Array([value]).to_byte_array())
	return Array(PackedFloat64Array([value]).to_byte_array())

# maps the old "truncate" boolean argument to the new format flag
func int_format_with_truncate(int_format: int, truncate: bool) -> int:
	if truncate:
		return int_format & ~BinaryWriter.INT_NO_TRUNCATE
	return int_format | BinaryWriter.INT_NO_TRUNCATE

func default_float_nan_error() -> int:
	return BinaryWriter.F32_NAN if default_float_is_f32() else BinaryWriter.F64_NAN

func default_float_inf_error() -> int:
	return BinaryWriter.F32_INF if default_float_is_f32() else BinaryWriter.F64_INF

func _to_bytes(value: Variant) -> PackedByteArray:
	if value is PackedByteArray:
		return value
	if value is Array:
		return PackedByteArray(value)
	return PackedByteArray()

func _hex(data: PackedByteArray) -> String:
	var parts: Array[String] = []
	for byte in data:
		parts.append("%02x" % byte)
	return " ".join(parts)

func _fmt(value: Variant) -> String:
	if value is PackedByteArray:
		return "[%s]" % _hex(value)
	return str(value)

func _msg(message: String, detail: String) -> String:
	if message.is_empty():
		return detail
	return "%s: %s" % [message, detail]

func _error_name(code: int) -> String:
	match code:
		BinaryWriter.NONE: return "NONE"
		BinaryWriter.OUT_OF_RANGE_I8: return "OUT_OF_RANGE_I8"
		BinaryWriter.OUT_OF_RANGE_U8: return "OUT_OF_RANGE_U8"
		BinaryWriter.OUT_OF_RANGE_I16: return "OUT_OF_RANGE_I16"
		BinaryWriter.OUT_OF_RANGE_U16: return "OUT_OF_RANGE_U16"
		BinaryWriter.OUT_OF_RANGE_I32: return "OUT_OF_RANGE_I32"
		BinaryWriter.OUT_OF_RANGE_U32: return "OUT_OF_RANGE_U32"
		BinaryWriter.OUT_OF_RANGE: return "OUT_OF_RANGE"
		BinaryWriter.F32_NAN: return "F32_NAN"
		BinaryWriter.F32_INF: return "F32_INF"
		BinaryWriter.F64_NAN: return "F64_NAN"
		BinaryWriter.F64_INF: return "F64_INF"
		BinaryWriter.UNKNOWN_LENGTH_KIND: return "UNKNOWN_LENGTH_KIND"
		BinaryWriter.UNKNOWN_INT_FORMAT: return "UNKNOWN_INT_FORMAT"
		BinaryWriter.UNKNOWN_FLOAT_FORMAT: return "UNKNOWN_FLOAT_FORMAT"
		BinaryWriter.SINK_WRITE_FAILED: return "SINK_WRITE_FAILED"
		BinaryWriter.SINK_INVALID: return "SINK_INVALID"
		BinaryWriter.INVALID_ENDIAN: return "INVALID_ENDIAN"
		BinaryWriter.INVALID_BUFFER_SIZE: return "INVALID_BUFFER_SIZE"
		BinaryWriter.UNSUPPORTED_VARIANT_TYPE: return "UNSUPPORTED_VARIANT_TYPE"
		BinaryWriter.SCHEMA_IS_NULL: return "SCHEMA_IS_NULL"
		BinaryWriter.SCHEMA_UNKNOWN_FIELD_KIND: return "SCHEMA_UNKNOWN_FIELD_KIND"
		BinaryWriter.OBJECT_IS_NULL: return "OBJECT_IS_NULL"
		BinaryWriter.INVALID_OBJECT: return "INVALID_OBJECT"
		BinaryWriter.UNKNOWN: return "UNKNOWN"
	return str(code)
