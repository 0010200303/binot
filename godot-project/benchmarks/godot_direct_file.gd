extends "res://benchmarks/framework.gd"

const Data = preload("res://benchmarks/data.gd")

func benchmark_priority() -> int:
	return 12

class GodotFileWriter:
	var file: FileAccess

	func _init(f: FileAccess) -> void:
		file = f

	func write_u8(value: int) -> void: file.store_8(value)
	func write_u16(value: int) -> void: file.store_16(value)
	func write_u32(value: int) -> void: file.store_32(value)
	func write_u64(value: int) -> void: file.store_64(value)

	func write_float(value: float, _format: int = 0) -> void:
		file.store_float(value)

	func write_vector2(value: Vector2) -> void:
		file.store_float(value.x); file.store_float(value.y)

	func write_vector2i(value: Vector2i) -> void:
		file.store_64(value.x); file.store_64(value.y)

	func write_vector3(value: Vector3) -> void:
		file.store_float(value.x); file.store_float(value.y); file.store_float(value.z)

	func write_vector3i(value: Vector3i) -> void:
		file.store_64(value.x); file.store_64(value.y); file.store_64(value.z)

	func write_quaternion(value: Quaternion) -> void:
		file.store_float(value.x); file.store_float(value.y)
		file.store_float(value.z); file.store_float(value.w)

	func write_rect2i(value: Rect2i) -> void:
		file.store_64(value.position.x); file.store_64(value.position.y)
		file.store_64(value.size.x); file.store_64(value.size.y)

	func write_color(value: Color) -> void:
		file.store_float(value.r); file.store_float(value.g)
		file.store_float(value.b); file.store_float(value.a)

	func write_string_utf8(value: String, _kind: int = 0) -> void:
		var bytes := value.to_utf8_buffer()
		file.store_32(bytes.size())
		file.store_buffer(bytes)

	func write_packed_byte_array(value: PackedByteArray, _kind: int = 0) -> void:
		file.store_32(value.size()); file.store_buffer(value)

	func write_packed_int32_array(value: PackedInt32Array, _kind: int = 0) -> void:
		file.store_32(value.size()); file.store_buffer(value.to_byte_array())

	func write_packed_float32_array(value: PackedFloat32Array, _kind: int = 0) -> void:
		file.store_32(value.size()); file.store_buffer(value.to_byte_array())

	func write_packed_string_utf8_array(value: PackedStringArray, _kind: int = 0) -> void:
		file.store_32(value.size())
		for text in value:
			var bytes := text.to_utf8_buffer()
			file.store_32(bytes.size())
			file.store_buffer(bytes)

	func write_packed_vector3_array(value: PackedVector3Array, _kind: int = 0) -> void:
		file.store_32(value.size()); file.store_buffer(value.to_byte_array())

func bench_godot_file_primitives() -> void:
	var data = Data.new()
	for size_mib in sizes:
		var save = Data.get_save(size_mib)
		var n := 1 if size_mib >= 256 else 2
		
		var result := best_of_n(func():
			return file_godot("godot_primitives", size_mib, func(file):
				var writer = GodotFileWriter.new(file)
				data._write_save(writer, save)
				), n)
		
		record_plain("Godot direct FileAccess", size_mib, result, save.entity_count)
