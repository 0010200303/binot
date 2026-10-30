extends Node

func _ready() -> void:
	var heterogeneous_arr := [28.07, 13, "12"]
	var homogeneous_arr := [2807, 13, 12]
	var typed_arr: Array[int] = [2807, 13, 12]
	
	var writer := BinaryWriter.create_to_memory()
	
	writer.write_array(heterogeneous_arr)
	print()
	
	writer.write_array(homogeneous_arr)
	print()
	
	writer.write_array(typed_arr)
	
	writer.close()
