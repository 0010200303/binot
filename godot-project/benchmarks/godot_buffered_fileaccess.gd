extends "res://benchmarks/framework.gd"

const Data = preload("res://benchmarks/data.gd")

const BUFFER_SIZE := 8 * 1024 * 1024

func benchmark_priority() -> int:
	return 13

# mirrors GodotFileWriter, but collects bytes in an 8 MiB buffer
# and flushes to FileAccess in large blocks for fairer comparison
class GodotBufferedFileWriter:
	const BUFFER_SIZE := 8 * 1024 * 1024

	var file: FileAccess
	var buffer: StreamPeerBuffer = StreamPeerBuffer.new()

	func _init(f: FileAccess) -> void:
		file = f

	func flush() -> void:
		if buffer.get_size() == 0:
			return
		file.store_buffer(buffer.data_array)
		buffer.clear()

	func _write_bytes(bytes: PackedByteArray) -> void:
		if bytes.size() > BUFFER_SIZE:
			flush()
			file.store_buffer(bytes)
			return
		if buffer.get_size() + bytes.size() > BUFFER_SIZE:
			flush()
		buffer.put_data(bytes)

	func write_u8(value: int) -> void: buffer.put_8(value)
	func write_u16(value: int) -> void: buffer.put_16(value)
	func write_u32(value: int) -> void: buffer.put_32(value)
	func write_u64(value: int) -> void: buffer.put_64(value)

	func write_float(value: float, _format: int = 0) -> void:
		buffer.put_float(value)

	func write_vector2(value: Vector2) -> void:
		buffer.put_float(value.x); buffer.put_float(value.y)

	func write_vector2i(value: Vector2i) -> void:
		buffer.put_64(value.x); buffer.put_64(value.y)

	func write_vector3(value: Vector3) -> void:
		buffer.put_float(value.x); buffer.put_float(value.y); buffer.put_float(value.z)

	func write_vector3i(value: Vector3i) -> void:
		buffer.put_64(value.x); buffer.put_64(value.y); buffer.put_64(value.z)

	func write_quaternion(value: Quaternion) -> void:
		buffer.put_float(value.x); buffer.put_float(value.y)
		buffer.put_float(value.z); buffer.put_float(value.w)

	func write_rect2i(value: Rect2i) -> void:
		buffer.put_64(value.position.x); buffer.put_64(value.position.y)
		buffer.put_64(value.size.x); buffer.put_64(value.size.y)

	func write_color(value: Color) -> void:
		buffer.put_float(value.r); buffer.put_float(value.g)
		buffer.put_float(value.b); buffer.put_float(value.a)

	func write_string_utf8(value: String, _kind: int = 0) -> void:
		var bytes := value.to_utf8_buffer()
		buffer.put_32(bytes.size())
		_write_bytes(bytes)

	func write_packed_byte_array(value: PackedByteArray, _kind: int = 0) -> void:
		buffer.put_32(value.size())
		_write_bytes(value)

	func write_packed_int32_array(value: PackedInt32Array, _kind: int = 0) -> void:
		buffer.put_32(value.size())
		_write_bytes(value.to_byte_array())

	func write_packed_float32_array(value: PackedFloat32Array, _kind: int = 0) -> void:
		buffer.put_32(value.size())
		_write_bytes(value.to_byte_array())

	func write_packed_string_utf8_array(value: PackedStringArray, _kind: int = 0) -> void:
		buffer.put_32(value.size())
		for text in value:
			var bytes := text.to_utf8_buffer()
			buffer.put_32(bytes.size())
			_write_bytes(bytes)

	func write_packed_vector3_array(value: PackedVector3Array, _kind: int = 0) -> void:
		buffer.put_32(value.size())
		_write_bytes(value.to_byte_array())


func bench_godot_file_primitives_buffered() -> void:
	var data = Data.new()
	for size_mib in sizes:
		var save = Data.get_save(size_mib)
		var n := 1 if size_mib >= 256 else 2
		
		var result := best_of_n(func(): return file_godot("godot_primitives_buffered", size_mib, func(file):
			var writer := GodotBufferedFileWriter.new(file)
			data._write_save(writer, save)
			writer.flush()
		), n)
		
		record_plain("Godot buffered FileAccess", size_mib, result, save.entity_count)
