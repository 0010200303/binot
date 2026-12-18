extends "res://tests/framework.gd"

func test_memory_source_reads_and_seeks() -> void:
	var source = MemorySource.create(PackedByteArray([1, 2, 3, 4]))
	assert_true(source.is_valid())
	assert_eq(source.get_length(), 4)
	assert_eq(source.get_remaining(), 4)
	assert_eq(source.tell(), 0)
	assert_bytes_eq(source.read_bytes(2), [1, 2])
	assert_eq(source.tell(), 2)
	assert_eq(source.get_remaining(), 2)
	assert_true(source.seek(1))
	assert_bytes_eq(source.read_bytes(1), [2])
	assert_false(source.seek(5))
	assert_false(source.seek(-1))
	assert_bytes_eq(source.read_bytes(10), [3, 4])
	assert_eq(source.get_remaining(), 0)

func test_memory_source_data_and_clear() -> void:
	var source = MemorySource.create()
	assert_eq(source.get_size(), 0)
	assert_bytes_eq(source.read_bytes(1), [])
	source.set_data(PackedByteArray([9, 8]))
	assert_eq(source.get_size(), 2)
	assert_eq(source.get_length(), 2)
	assert_bytes_eq(source.read_bytes(1), [9])
	assert_eq(source.get_position(), 1)
	source.clear()
	assert_eq(source.get_length(), 0)
	assert_eq(source.tell(), 0)
	assert_bytes_eq(source.read_bytes(1), [])

func test_memory_source_seek_bounds() -> void:
	var source = MemorySource.create(PackedByteArray([1, 2, 3]))
	assert_true(source.seek(0))
	assert_true(source.seek(3))
	assert_eq(source.get_remaining(), 0)
	assert_false(source.seek(4))
	assert_eq(source.tell(), 3)

func test_file_access_source_reads_and_seeks() -> void:
	var path := "user://binot_source_test.bin"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(PackedByteArray([10, 20, 30, 40]))
	file.close()

	var source = FileAccessSource.open(path)
	assert_not_null(source)
	assert_true(source.is_valid())
	assert_true(source.is_open())
	assert_eq(source.get_length(), 4)
	assert_eq(source.get_remaining(), 4)
	assert_bytes_eq(source.read_bytes(2), [10, 20])
	assert_eq(source.tell(), 2)
	assert_true(source.seek(3))
	assert_bytes_eq(source.read_bytes(1), [40])
	assert_bytes_eq(source.read_bytes(1), [])
	source.close()
	assert_false(source.is_open())

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func test_file_access_source_missing_file() -> void:
	var source = FileAccessSource.open("user://binot_source_missing.bin")
	assert_true(source == null)

func test_file_access_source_from_file_access() -> void:
	var path := "user://binot_source_access.bin"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(PackedByteArray([0xAA, 0xBB]))
	file.close()

	var access := FileAccess.open(path, FileAccess.READ)
	var source = FileAccessSource.create(access)
	assert_eq(source.get_length(), 2)
	assert_bytes_eq(source.read_bytes(2), [0xAA, 0xBB])
	assert_eq(source.tell(), 2)
	source.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func test_stream_peer_source_reads() -> void:
	var peer := StreamPeerBuffer.new()
	peer.data_array = PackedByteArray([7, 8, 9])
	var source = StreamPeerSource.create(peer)
	assert_true(source.is_valid())
	assert_eq(source.get_length(), -1)
	assert_eq(source.tell(), -1)
	assert_eq(source.get_available_bytes(), 3)
	assert_bytes_eq(source.read_bytes(2), [7, 8])
	assert_eq(source.get_available_bytes(), 1)
	assert_false(source.seek(0))
	assert_bytes_eq(source.read_bytes(1), [9])
	assert_bytes_eq(source.read_bytes(1), [])

func test_stream_peer_source_invalid_peer() -> void:
	var source := StreamPeerSource.new()
	assert_false(source.is_valid())
	assert_eq(source.get_available_bytes(), -1)
	assert_bytes_eq(source.read_bytes(1), [])

func test_source_base_helpers() -> void:
	var source = MemorySource.create(PackedByteArray([1, 2, 3]))
	assert_true(source.is_valid())
	assert_eq(source.get_remaining(), 3)
	assert_bytes_eq(source.read_bytes(1), [1])
	assert_eq(source.get_remaining(), 2)
	assert_true(source.seek(0))
	assert_true(source.seek(0))
	source.close()
	assert_eq(source.tell(), 0)
