extends Node

func _ready() -> void:
	var arr1: Array = ["TUST", 27]
	var arr2: PackedInt32Array = [13]
	
	var writer := BinaryWriter.create_to_file("tust")
	writer.write_array(arr1)
	
	print()
	
	writer.write_array(arr2)
	writer.close()
