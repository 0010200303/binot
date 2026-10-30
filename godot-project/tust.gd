extends Node

func _ready() -> void:
	var writer := BinaryWriter.create_to_file("tust", 1024, BinaryWriter.LITTLE, false)
	writer.write_u8(17)
	writer.write_u8(17)
	writer.write_u8(11)
	writer.write_u8(17)
	writer.write_u8(0)
	writer.write_string_utf8("Tust", 0)
	writer.close()
