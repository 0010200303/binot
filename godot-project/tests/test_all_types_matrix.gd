extends "res://tests/framework.gd"

const HMASK := 0x40
const TMASK := 0x80
const ARRAY_UNKNOWN := 39
const PACKED_BYTE := 40
const PACKED_INT32 := 41
const PACKED_INT64 := 42
const PACKED_FLOAT32 := 43
const PACKED_FLOAT64 := 44
const PACKED_STRING := 45
const PACKED_VECTOR2 := 46
const PACKED_VECTOR3 := 47
const PACKED_COLOR := 48
const PACKED_VECTOR4 := 49



# helpers
func _bytes(parts: Array) -> PackedByteArray:
	var out := PackedByteArray()
	for part in parts:
		out.append_array(PackedByteArray(part))
	return out

func _le(value: int, width: int) -> Array:
	var out: Array = []
	for i in width:
		out.append((value >> (8 * i)) & 0xFF)
	return out

func _be(value: int, width: int) -> Array:
	var out := _le(value, width)
	out.reverse()
	return out

func _prefix(count: int, kind: int = BinaryWriter.LENGTH_U32, big: bool = false) -> Array:
	var width := 0
	match kind:
		BinaryWriter.LENGTH_U8: width = 1
		BinaryWriter.LENGTH_U16: width = 2
		BinaryWriter.LENGTH_U32: width = 4
		BinaryWriter.LENGTH_U64: width = 8
	if big:
		return _be(count, width)
	return _le(count, width)

func _f32(value: float) -> Array:
	return Array(PackedFloat32Array([value]).to_byte_array())

func _f64(value: float) -> Array:
	return Array(PackedFloat64Array([value]).to_byte_array())

func _f32_values(values: Array) -> Array:
	var out: Array = []
	for value in values:
		out.append_array(_f32(value))
	return out

func _f64_values(values: Array) -> Array:
	var out: Array = []
	for value in values:
		out.append_array(_f64(value))
	return out

func _i64_values(values: Array) -> Array:
	var out: Array = []
	for value in values:
		out.append_array(_le(value, 8))
	return out

func _utf8(text: String) -> Array:
	return Array(text.to_utf8_buffer())

func _raw(packed) -> Array:
	if packed is PackedByteArray:
		return Array(packed)
	return Array(packed.to_byte_array())

func _basis_from_rows(rows: Array) -> Basis:
	return Basis(
		Vector3(rows[0], rows[3], rows[6]),
		Vector3(rows[1], rows[4], rows[7]),
		Vector3(rows[2], rows[5], rows[8])
	)

func _finish(writer) -> PackedByteArray:
	writer.close()
	return writer.get_sink().get_data()

func _direct(callable: Callable) -> PackedByteArray:
	var writer = memory_writer(8192)
	callable.call(writer)
	assert_no_error(writer)
	return _finish(writer)

func _untagged(value, kind: int = BinaryWriter.LENGTH_U32) -> PackedByteArray:
	var writer = memory_writer(8192)
	writer.write_variant_untagged(value, kind)
	assert_no_error(writer)
	return _finish(writer)

func _tagged(value, kind: int = BinaryWriter.LENGTH_U32) -> PackedByteArray:
	var writer = memory_writer(8192)
	writer.write_variant(value, kind)
	assert_no_error(writer)
	return _finish(writer)

func _array_bytes(
	arr: Array,
	kind: int = BinaryWriter.LENGTH_U32,
	truncate: bool = false,
	int_format: int = BinaryWriter.DEFAULT_INT_FORMAT,
	float_format: int = BinaryWriter.DEFAULT_FLOAT_FORMAT,
	allow_homogeneous: bool = true
) -> PackedByteArray:
	var writer = memory_writer(8192)
	writer.write_array(arr, kind, int_format_with_truncate(int_format, truncate), float_format, allow_homogeneous)
	assert_no_error(writer)
	return _finish(writer)

func _cases() -> Array:
	var cases: Array = []

	var c = {"name": "nil", "value": null, "id": TYPE_NIL, "payload": []}
	c["direct"] = func(w): pass
	cases.append(c)

	c = {"name": "bool", "value": true, "id": TYPE_BOOL, "payload": [0x01]}
	c["direct"] = func(w): w.write_u8(1)
	cases.append(c)

	c = {"name": "int", "value": -42, "id": TYPE_INT, "payload": _le(-42, 8)}
	c["direct"] = func(w): w.write_int(-42)
	cases.append(c)

	c = {"name": "float", "value": 1.5, "id": TYPE_FLOAT, "payload": _f32(1.5)}
	c["direct"] = func(w): w.write_float(1.5)
	cases.append(c)

	var string_payload: Array = _prefix(_utf8("hé").size(), BinaryWriter.LENGTH_U32) + _utf8("hé")
	c = {"name": "string", "value": "hé", "id": TYPE_STRING, "payload": string_payload}
	c["direct"] = func(w): w.write_string_utf8("hé", BinaryWriter.LENGTH_U32)
	cases.append(c)

	c = {"name": "vector2", "value": Vector2(1.5, -2.5), "id": TYPE_VECTOR2,
		"payload": _f32_values([1.5, -2.5])}
	c["direct"] = func(w): w.write_vector2(Vector2(1.5, -2.5))
	cases.append(c)

	c = {"name": "vector2i", "value": Vector2i(1, -2), "id": TYPE_VECTOR2I,
		"payload": _i64_values([1, -2])}
	c["direct"] = func(w): w.write_vector2i(Vector2i(1, -2))
	cases.append(c)

	c = {"name": "rect2", "value": Rect2(1.5, -2.5, 3.5, -4.5), "id": TYPE_RECT2,
		"payload": _f32_values([1.5, -2.5, 3.5, -4.5])}
	c["direct"] = func(w): w.write_rect2(Rect2(1.5, -2.5, 3.5, -4.5))
	cases.append(c)

	c = {"name": "rect2i", "value": Rect2i(1, -2, 3, -4), "id": TYPE_RECT2I,
		"payload": _i64_values([1, -2, 3, -4])}
	c["direct"] = func(w): w.write_rect2i(Rect2i(1, -2, 3, -4))
	cases.append(c)

	c = {"name": "vector3", "value": Vector3(1.5, -2.5, 3.5), "id": TYPE_VECTOR3,
		"payload": _f32_values([1.5, -2.5, 3.5])}
	c["direct"] = func(w): w.write_vector3(Vector3(1.5, -2.5, 3.5))
	cases.append(c)

	c = {"name": "vector3i", "value": Vector3i(1, -2, 3), "id": TYPE_VECTOR3I,
		"payload": _i64_values([1, -2, 3])}
	c["direct"] = func(w): w.write_vector3i(Vector3i(1, -2, 3))
	cases.append(c)

	c = {"name": "transform2d",
		"value": Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5)),
		"id": TYPE_TRANSFORM2D, "payload": _f32_values([1.5, 2.5, 3.5, 4.5, 5.5, 6.5])}
	c["direct"] = func(w):
		w.write_transform2d(
			Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5))
		)
	cases.append(c)

	c = {"name": "vector4", "value": Vector4(1.5, -2.5, 3.5, -4.5), "id": TYPE_VECTOR4,
		"payload": _f32_values([1.5, -2.5, 3.5, -4.5])}
	c["direct"] = func(w): w.write_vector4(Vector4(1.5, -2.5, 3.5, -4.5))
	cases.append(c)

	c = {"name": "vector4i", "value": Vector4i(1, -2, 3, -4), "id": TYPE_VECTOR4I,
		"payload": _i64_values([1, -2, 3, -4])}
	c["direct"] = func(w): w.write_vector4i(Vector4i(1, -2, 3, -4))
	cases.append(c)

	c = {"name": "plane", "value": Plane(Vector3(1.5, 2.5, 3.5), 4.5), "id": TYPE_PLANE,
		"payload": _f32_values([1.5, 2.5, 3.5, 4.5])}
	c["direct"] = func(w): w.write_plane(Plane(Vector3(1.5, 2.5, 3.5), 4.5))
	cases.append(c)

	c = {"name": "quaternion", "value": Quaternion(1.5, -2.5, 3.5, -4.5),
		"id": TYPE_QUATERNION, "payload": _f32_values([1.5, -2.5, 3.5, -4.5])}
	c["direct"] = func(w): w.write_quaternion(Quaternion(1.5, -2.5, 3.5, -4.5))
	cases.append(c)

	c = {"name": "aabb",
		"value": AABB(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5)),
		"id": TYPE_AABB, "payload": _f32_values([1.5, 2.5, 3.5, 4.5, 5.5, 6.5])}
	c["direct"] = func(w): w.write_aabb(AABB(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5)))
	cases.append(c)

	var rows := [1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5, 8.5, 9.5]
	c = {"name": "basis", "value": _basis_from_rows(rows), "id": TYPE_BASIS,
		"payload": _f32_values(rows)}
	c["direct"] = func(w): w.write_basis(_basis_from_rows(rows))
	cases.append(c)

	var origin := [10.5, 11.5, 12.5]
	c = {"name": "transform3d", "value": Transform3D(_basis_from_rows(rows), Vector3(10.5, 11.5, 12.5)),
		"id": TYPE_TRANSFORM3D, "payload": _f32_values(rows + origin)}
	c["direct"] = func(w):
		w.write_transform3d(Transform3D(_basis_from_rows(rows), Vector3(10.5, 11.5, 12.5)))
	cases.append(c)

	var proj := [1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5, 8.5, 9.5, 10.5, 11.5, 12.5, 13.5, 14.5, 15.5, 16.5]
	c = {"name": "projection", "value": Projection(
			Vector4(proj[0], proj[1], proj[2], proj[3]),
			Vector4(proj[4], proj[5], proj[6], proj[7]),
			Vector4(proj[8], proj[9], proj[10], proj[11]),
			Vector4(proj[12], proj[13], proj[14], proj[15])
		), "id": TYPE_PROJECTION, "payload": _f32_values(proj)}
	c["direct"] = func(w):
		w.write_projection(Projection(
			Vector4(proj[0], proj[1], proj[2], proj[3]),
			Vector4(proj[4], proj[5], proj[6], proj[7]),
			Vector4(proj[8], proj[9], proj[10], proj[11]),
			Vector4(proj[12], proj[13], proj[14], proj[15])
		))
	cases.append(c)

	c = {"name": "color", "value": Color(0.25, 0.5, 0.75, 1.0), "id": TYPE_COLOR,
		"payload": _f32_values([0.25, 0.5, 0.75, 1.0])}
	c["direct"] = func(w): w.write_color(Color(0.25, 0.5, 0.75, 1.0))
	cases.append(c)

	var inner_array: Array = [1, 2]
	var array_payload: Array = _prefix(2, BinaryWriter.LENGTH_U32) + [TYPE_INT | HMASK] + _i64_values([1, 2])
	c = {"name": "array", "value": inner_array, "id": TYPE_ARRAY, "payload": array_payload}
	c["direct"] = func(w): w.write_array([1, 2], BinaryWriter.LENGTH_U32)
	cases.append(c)

	var pb := PackedByteArray([0, 1, 255])
	c = {"name": "packed_byte", "value": pb, "id": TYPE_PACKED_BYTE_ARRAY,
		"payload": _prefix(pb.size(), BinaryWriter.LENGTH_U32) + _raw(pb)}
	c["direct"] = func(w): w.write_packed_byte_array(pb, BinaryWriter.LENGTH_U32)
	cases.append(c)

	var pi32 := PackedInt32Array([1, -2])
	c = {"name": "packed_int32", "value": pi32, "id": TYPE_PACKED_INT32_ARRAY,
		"payload": _prefix(pi32.size(), BinaryWriter.LENGTH_U32) + _raw(pi32)}
	c["direct"] = func(w): w.write_packed_int32_array(pi32, BinaryWriter.LENGTH_U32)
	cases.append(c)

	var pi64 := PackedInt64Array([1, -2])
	c = {"name": "packed_int64", "value": pi64, "id": TYPE_PACKED_INT64_ARRAY,
		"payload": _prefix(pi64.size(), BinaryWriter.LENGTH_U32) + _raw(pi64)}
	c["direct"] = func(w): w.write_packed_int64_array(pi64, BinaryWriter.LENGTH_U32)
	cases.append(c)

	var pf32 := PackedFloat32Array([1.5, -2.5])
	c = {"name": "packed_float32", "value": pf32, "id": TYPE_PACKED_FLOAT32_ARRAY,
		"payload": _prefix(pf32.size(), BinaryWriter.LENGTH_U32) + _raw(pf32)}
	c["direct"] = func(w): w.write_packed_float32_array(pf32, BinaryWriter.LENGTH_U32)
	cases.append(c)

	var pf64 := PackedFloat64Array([1.5, -2.5])
	c = {"name": "packed_float64", "value": pf64, "id": TYPE_PACKED_FLOAT64_ARRAY,
		"payload": _prefix(pf64.size(), BinaryWriter.LENGTH_U32) + _raw(pf64)}
	c["direct"] = func(w): w.write_packed_float64_array(pf64, BinaryWriter.LENGTH_U32)
	cases.append(c)

	var pstr := PackedStringArray(["a", "hé"])
	var str_payload: Array = _prefix(pstr.size(), BinaryWriter.LENGTH_U32)
	for text in pstr:
		str_payload.append_array(_prefix(_utf8(text).size(), BinaryWriter.LENGTH_U32))
		str_payload.append_array(_utf8(text))
	c = {"name": "packed_string", "value": pstr, "id": TYPE_PACKED_STRING_ARRAY,
		"payload": str_payload}
	c["direct"] = func(w): w.write_packed_string_utf8_array(pstr, BinaryWriter.LENGTH_U32)
	cases.append(c)

	var pv2 := PackedVector2Array([Vector2(1.5, -2.5)])
	c = {"name": "packed_vector2", "value": pv2, "id": TYPE_PACKED_VECTOR2_ARRAY,
		"payload": _prefix(pv2.size(), BinaryWriter.LENGTH_U32) + _raw(pv2)}
	c["direct"] = func(w): w.write_packed_vector2_array(pv2, BinaryWriter.LENGTH_U32)
	cases.append(c)

	var pv3 := PackedVector3Array([Vector3(1.5, 2.5, 3.5)])
	c = {"name": "packed_vector3", "value": pv3, "id": TYPE_PACKED_VECTOR3_ARRAY,
		"payload": _prefix(pv3.size(), BinaryWriter.LENGTH_U32) + _raw(pv3)}
	c["direct"] = func(w): w.write_packed_vector3_array(pv3, BinaryWriter.LENGTH_U32)
	cases.append(c)

	var pcol := PackedColorArray([Color(0.25, 0.5, 0.75, 1.0)])
	c = {"name": "packed_color", "value": pcol, "id": TYPE_PACKED_COLOR_ARRAY,
		"payload": _prefix(pcol.size(), BinaryWriter.LENGTH_U32) + _raw(pcol)}
	c["direct"] = func(w): w.write_packed_color_array(pcol, BinaryWriter.LENGTH_U32)
	cases.append(c)

	var pv4 := PackedVector4Array([Vector4(1.5, -2.5, 3.5, -4.5)])
	c = {"name": "packed_vector4", "value": pv4, "id": TYPE_PACKED_VECTOR4_ARRAY,
		"payload": _prefix(pv4.size(), BinaryWriter.LENGTH_U32) + _raw(pv4)}
	c["direct"] = func(w): w.write_packed_vector4_array(pv4, BinaryWriter.LENGTH_U32)
	cases.append(c)

	return cases

func _typed_cases() -> Array:
	var base := {}
	for case in _cases():
		base[case.name] = case
	var typed_cases: Array = []

	var v_bool: Array[bool] = [true]
	typed_cases.append({"name": "bool", "builtin": TYPE_BOOL, "value": true,
		"payload": base["bool"].payload, "typed": v_bool})
	var v_int: Array[int] = [-42]
	typed_cases.append({"name": "int", "builtin": TYPE_INT, "value": -42,
		"payload": base["int"].payload, "typed": v_int})
	var v_float: Array[float] = [1.5]
	typed_cases.append({"name": "float", "builtin": TYPE_FLOAT, "value": 1.5,
		"payload": base["float"].payload, "typed": v_float})
	var v_string: Array[String] = ["hé"]
	typed_cases.append({"name": "string", "builtin": TYPE_STRING, "value": "hé",
		"payload": base["string"].payload, "typed": v_string})
	var v_v2: Array[Vector2] = [Vector2(1.5, -2.5)]
	typed_cases.append({"name": "vector2", "builtin": TYPE_VECTOR2, "value": Vector2(1.5, -2.5),
		"payload": base["vector2"].payload, "typed": v_v2})
	var v_v2i: Array[Vector2i] = [Vector2i(1, -2)]
	typed_cases.append({"name": "vector2i", "builtin": TYPE_VECTOR2I, "value": Vector2i(1, -2),
		"payload": base["vector2i"].payload, "typed": v_v2i})
	var v_rect2: Array[Rect2] = [Rect2(1.5, -2.5, 3.5, -4.5)]
	typed_cases.append({"name": "rect2", "builtin": TYPE_RECT2,
		"value": Rect2(1.5, -2.5, 3.5, -4.5), "payload": base["rect2"].payload, "typed": v_rect2})
	var v_rect2i: Array[Rect2i] = [Rect2i(1, -2, 3, -4)]
	typed_cases.append({"name": "rect2i", "builtin": TYPE_RECT2I, "value": Rect2i(1, -2, 3, -4),
		"payload": base["rect2i"].payload, "typed": v_rect2i})
	var v_v3: Array[Vector3] = [Vector3(1.5, -2.5, 3.5)]
	typed_cases.append({"name": "vector3", "builtin": TYPE_VECTOR3, "value": Vector3(1.5, -2.5, 3.5),
		"payload": base["vector3"].payload, "typed": v_v3})
	var v_v3i: Array[Vector3i] = [Vector3i(1, -2, 3)]
	typed_cases.append({"name": "vector3i", "builtin": TYPE_VECTOR3I, "value": Vector3i(1, -2, 3),
		"payload": base["vector3i"].payload, "typed": v_v3i})
	var v_t2: Array[Transform2D] = [Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5))]
	typed_cases.append({"name": "transform2d", "builtin": TYPE_TRANSFORM2D,
		"value": Transform2D(Vector2(1.5, 2.5), Vector2(3.5, 4.5), Vector2(5.5, 6.5)),
		"payload": base["transform2d"].payload, "typed": v_t2})
	var v_v4: Array[Vector4] = [Vector4(1.5, -2.5, 3.5, -4.5)]
	typed_cases.append({"name": "vector4", "builtin": TYPE_VECTOR4, "value": Vector4(1.5, -2.5, 3.5, -4.5),
		"payload": base["vector4"].payload, "typed": v_v4})
	var v_v4i: Array[Vector4i] = [Vector4i(1, -2, 3, -4)]
	typed_cases.append({"name": "vector4i", "builtin": TYPE_VECTOR4I, "value": Vector4i(1, -2, 3, -4),
		"payload": base["vector4i"].payload, "typed": v_v4i})
	var v_plane: Array[Plane] = [Plane(Vector3(1.5, 2.5, 3.5), 4.5)]
	typed_cases.append({"name": "plane", "builtin": TYPE_PLANE,
		"value": Plane(Vector3(1.5, 2.5, 3.5), 4.5), "payload": base["plane"].payload,
		"typed": v_plane})
	var v_quat: Array[Quaternion] = [Quaternion(1.5, -2.5, 3.5, -4.5)]
	typed_cases.append({"name": "quaternion", "builtin": TYPE_QUATERNION,
		"value": Quaternion(1.5, -2.5, 3.5, -4.5), "payload": base["quaternion"].payload,
		"typed": v_quat})
	var v_aabb: Array[AABB] = [AABB(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5))]
	typed_cases.append({"name": "aabb", "builtin": TYPE_AABB,
		"value": AABB(Vector3(1.5, 2.5, 3.5), Vector3(4.5, 5.5, 6.5)),
		"payload": base["aabb"].payload, "typed": v_aabb})
	var rows := [1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5, 8.5, 9.5]
	var v_basis: Array[Basis] = [_basis_from_rows(rows)]
	typed_cases.append({"name": "basis", "builtin": TYPE_BASIS, "value": _basis_from_rows(rows),
		"payload": base["basis"].payload, "typed": v_basis})
	var v_t3: Array[Transform3D] = [Transform3D(_basis_from_rows(rows), Vector3(10.5, 11.5, 12.5))]
	typed_cases.append({"name": "transform3d", "builtin": TYPE_TRANSFORM3D,
		"value": Transform3D(_basis_from_rows(rows), Vector3(10.5, 11.5, 12.5)),
		"payload": base["transform3d"].payload, "typed": v_t3})
	var proj := [1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5, 8.5, 9.5, 10.5, 11.5, 12.5, 13.5, 14.5, 15.5, 16.5]
	var projection_value := Projection(
		Vector4(proj[0], proj[1], proj[2], proj[3]),
		Vector4(proj[4], proj[5], proj[6], proj[7]),
		Vector4(proj[8], proj[9], proj[10], proj[11]),
		Vector4(proj[12], proj[13], proj[14], proj[15])
	)
	var v_proj: Array[Projection] = [projection_value]
	typed_cases.append({"name": "projection", "builtin": TYPE_PROJECTION,
		"value": projection_value, "payload": base["projection"].payload, "typed": v_proj})
	var v_color: Array[Color] = [Color(0.25, 0.5, 0.75, 1.0)]
	typed_cases.append({"name": "color", "builtin": TYPE_COLOR,
		"value": Color(0.25, 0.5, 0.75, 1.0), "payload": base["color"].payload,
		"typed": v_color})
	var v_array: Array[Array] = [[1, 2]]
	typed_cases.append({"name": "array", "builtin": TYPE_ARRAY, "value": [1, 2],
		"payload": base["array"].payload, "typed": v_array})

	var pb := PackedByteArray([0, 1, 255])
	var v_pb: Array[PackedByteArray] = [pb]
	typed_cases.append({"name": "packed_byte", "builtin": TYPE_PACKED_BYTE_ARRAY,
		"value": pb, "payload": base["packed_byte"].payload, "typed": v_pb})
	var pi32 := PackedInt32Array([1, -2])
	var v_pi32: Array[PackedInt32Array] = [pi32]
	typed_cases.append({"name": "packed_int32", "builtin": TYPE_PACKED_INT32_ARRAY,
		"value": pi32, "payload": base["packed_int32"].payload, "typed": v_pi32})
	var pi64 := PackedInt64Array([1, -2])
	var v_pi64: Array[PackedInt64Array] = [pi64]
	typed_cases.append({"name": "packed_int64", "builtin": TYPE_PACKED_INT64_ARRAY,
		"value": pi64, "payload": base["packed_int64"].payload, "typed": v_pi64})
	var pf32 := PackedFloat32Array([1.5, -2.5])
	var v_pf32: Array[PackedFloat32Array] = [pf32]
	typed_cases.append({"name": "packed_float32", "builtin": TYPE_PACKED_FLOAT32_ARRAY,
		"value": pf32, "payload": base["packed_float32"].payload, "typed": v_pf32})
	var pf64 := PackedFloat64Array([1.5, -2.5])
	var v_pf64: Array[PackedFloat64Array] = [pf64]
	typed_cases.append({"name": "packed_float64", "builtin": TYPE_PACKED_FLOAT64_ARRAY,
		"value": pf64, "payload": base["packed_float64"].payload, "typed": v_pf64})
	var pstr := PackedStringArray(["a", "hé"])
	var v_pstr: Array[PackedStringArray] = [pstr]
	typed_cases.append({"name": "packed_string", "builtin": TYPE_PACKED_STRING_ARRAY,
		"value": pstr, "payload": base["packed_string"].payload, "typed": v_pstr})
	var pv2 := PackedVector2Array([Vector2(1.5, -2.5)])
	var v_pv2: Array[PackedVector2Array] = [pv2]
	typed_cases.append({"name": "packed_vector2", "builtin": TYPE_PACKED_VECTOR2_ARRAY,
		"value": pv2, "payload": base["packed_vector2"].payload, "typed": v_pv2})
	var pv3 := PackedVector3Array([Vector3(1.5, 2.5, 3.5)])
	var v_pv3: Array[PackedVector3Array] = [pv3]
	typed_cases.append({"name": "packed_vector3", "builtin": TYPE_PACKED_VECTOR3_ARRAY,
		"value": pv3, "payload": base["packed_vector3"].payload, "typed": v_pv3})
	var pcol := PackedColorArray([Color(0.25, 0.5, 0.75, 1.0)])
	var v_pcol: Array[PackedColorArray] = [pcol]
	typed_cases.append({"name": "packed_color", "builtin": TYPE_PACKED_COLOR_ARRAY,
		"value": pcol, "payload": base["packed_color"].payload, "typed": v_pcol})
	var pv4 := PackedVector4Array([Vector4(1.5, -2.5, 3.5, -4.5)])
	var v_pv4: Array[PackedVector4Array] = [pv4]
	typed_cases.append({"name": "packed_vector4", "builtin": TYPE_PACKED_VECTOR4_ARRAY,
		"value": pv4, "payload": base["packed_vector4"].payload, "typed": v_pv4})

	return typed_cases

func _values(cases: Array) -> Array:
	var out: Array = []
	for case in cases:
		out.append(case.value)
	return out

func _all_mixed_expected(cases: Array, kind: int = BinaryWriter.LENGTH_U32) -> Array:
	var expected: Array = _prefix(cases.size(), kind)
	expected.append(ARRAY_UNKNOWN)
	for case in cases:
		expected.append(case.id)
		expected.append_array(case.payload)
	return expected



# defaults and type table
func test_default_formats() -> void:
	assert_eq(BinaryWriter.DEFAULT_FLOAT_FORMAT, BinaryWriter.F32 if default_float_is_f32() else BinaryWriter.F64)
	assert_eq(BinaryWriter.DEFAULT_INT_FORMAT, BinaryWriter.I64)
	assert_true(default_float_is_f32())
	assert_eq(default_float_width(), 4)

func test_type_table_is_complete() -> void:
	var cases := _cases()
	assert_eq(cases.size(), 32)
	var expected_ids := [
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING,
		TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_RECT2, TYPE_RECT2I, TYPE_VECTOR3, TYPE_VECTOR3I,
		TYPE_TRANSFORM2D, TYPE_VECTOR4, TYPE_VECTOR4I, TYPE_PLANE, TYPE_QUATERNION,
		TYPE_AABB, TYPE_BASIS, TYPE_TRANSFORM3D, TYPE_PROJECTION, TYPE_COLOR, TYPE_ARRAY,
		TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY,
		TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_STRING_ARRAY,
		TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_COLOR_ARRAY,
		TYPE_PACKED_VECTOR4_ARRAY,
	]
	var seen: Array = []
	for case in cases:
		assert_eq(typeof(case.value), case.id, "typeof %s" % case.name)
		assert_false(seen.has(case.id), "duplicate id %d" % case.id)
		seen.append(case.id)
	assert_eq(seen.size(), expected_ids.size())
	seen.sort()
	expected_ids.sort()
	assert_eq(seen, expected_ids)



# direct, untagged and tagged paths
func test_direct_untagged_tagged_bytes() -> void:
	for case in _cases():
		assert_bytes_eq(_direct(case.direct), case.payload, "%s direct" % case.name)
		assert_bytes_eq(_untagged(case.value), case.payload, "%s untagged" % case.name)
		var tagged := _tagged(case.value)
		assert_eq(tagged[0], case.id, "%s variant tag" % case.name)
		assert_bytes_eq(tagged.slice(1), case.payload, "%s tagged payload" % case.name)

func test_homogeneous_pair_layout() -> void:
	for case in _cases():
		var expected: Array = _prefix(2, BinaryWriter.LENGTH_U32)
		expected.append(case.id | HMASK)
		expected.append_array(case.payload)
		expected.append_array(case.payload)
		assert_bytes_eq(_array_bytes([case.value, case.value]), expected, "%s pair" % case.name)

func test_mixed_pair_layout() -> void:
	for case in _cases():
		var expected: Array = _prefix(2, BinaryWriter.LENGTH_U32)
		if case.id == TYPE_INT:
			expected.append(TYPE_INT | HMASK)
			expected.append_array(_le(1, 8))
			expected.append_array(case.payload)
		else:
			expected.append(ARRAY_UNKNOWN)
			expected.append(TYPE_INT)
			expected.append_array(_le(1, 8))
			expected.append(case.id)
			expected.append_array(case.payload)
		assert_bytes_eq(_array_bytes([1, case.value]), expected, "%s mixed" % case.name)

func test_single_nested_value_layout() -> void:
	for case in _cases():
		var expected: Array = _prefix(1, BinaryWriter.LENGTH_U32)
		expected.append(TYPE_ARRAY | HMASK)
		expected.append_array(_prefix(1, BinaryWriter.LENGTH_U32))
		expected.append(case.id | HMASK)
		expected.append_array(case.payload)
		var nested: Array = [[case.value]]
		assert_bytes_eq(_array_bytes(nested), expected, "%s nested" % case.name)
		var tagged := _tagged(nested)
		assert_eq(tagged[0], TYPE_ARRAY)
		assert_bytes_eq(tagged.slice(1), expected, "%s nested tagged" % case.name)
		assert_bytes_eq(_untagged(nested), expected, "%s nested untagged" % case.name)



# all supported types in one mixed array
func test_all_types_single_mixed_array() -> void:
	var cases := _cases()
	var values := _values(cases)
	var expected := _all_mixed_expected(cases, BinaryWriter.LENGTH_U32)
	assert_bytes_eq(_array_bytes(values), expected, "all types array")
	var tagged := _tagged(values)
	assert_eq(tagged[0], TYPE_ARRAY)
	assert_bytes_eq(tagged.slice(1), expected, "all types tagged array")
	assert_bytes_eq(_untagged(values), expected, "all types untagged array")
	var payload_total := 0
	for case in cases:
		payload_total += 1 + case.payload.size()
	assert_eq(expected.size(), 4 + 1 + payload_total)

func test_typed_arrays_every_builtin() -> void:
	var typed_cases := _typed_cases()
	assert_eq(typed_cases.size(), 31)
	for case in typed_cases:
		assert_true(case.typed.is_typed(), "%s typed" % case.name)
		assert_eq(case.typed.get_typed_builtin(), case.builtin, "%s builtin" % case.name)
		var expected: Array = _prefix(1, BinaryWriter.LENGTH_U32)
		expected.append(case.builtin | TMASK)
		expected.append_array(case.payload)
		assert_bytes_eq(_array_bytes(case.typed), expected, "%s typed bytes" % case.name)
		var tagged := _tagged(case.typed)
		assert_eq(tagged[0], TYPE_ARRAY)
		assert_bytes_eq(tagged.slice(1), expected, "%s typed tagged" % case.name)
		assert_bytes_eq(_untagged(case.typed), expected, "%s typed untagged" % case.name)



# deep nesting
func test_deep_int_nesting_structure() -> void:
	for depth in [1, 2, 5, 10, 20]:
		var nested: Array = [1]
		for level in depth - 1:
			nested = [nested]
		var expected: Array = []
		for level in depth - 1:
			expected.append_array(_prefix(1, BinaryWriter.LENGTH_U32))
			expected.append(TYPE_ARRAY | HMASK)
		expected.append_array(_prefix(1, BinaryWriter.LENGTH_U32))
		expected.append(TYPE_INT | HMASK)
		expected.append_array(_le(1, 8))
		var bytes := _array_bytes(nested)
		assert_bytes_eq(bytes, expected, "depth %d bytes" % depth)
		assert_eq(bytes.size(), depth * 5 + 8, "depth %d size" % depth)
		var tagged := _tagged(nested)
		assert_eq(tagged[0], TYPE_ARRAY)
		assert_bytes_eq(tagged.slice(1), expected, "depth %d tagged" % depth)
		assert_bytes_eq(_untagged(nested), expected, "depth %d untagged" % depth)



# nested containers with every type
func test_nested_containers_every_type() -> void:
	var cases := _cases()
	for case in cases:
		var inner: Array = _prefix(1, BinaryWriter.LENGTH_U32)
		inner.append(case.id | HMASK)
		inner.append_array(case.payload)
		var expected: Array = _prefix(2, BinaryWriter.LENGTH_U32)
		expected.append(TYPE_ARRAY | HMASK)
		expected.append_array(inner)
		expected.append_array(inner)
		assert_bytes_eq(_array_bytes([[case.value], [case.value]]), expected, "%s tree" % case.name)

	var all_values := _values(cases)
	var all_expected := _all_mixed_expected(cases, BinaryWriter.LENGTH_U32)
	var tree_expected: Array = _prefix(1, BinaryWriter.LENGTH_U32)
	tree_expected.append(TYPE_ARRAY | HMASK)
	tree_expected.append_array(_prefix(1, BinaryWriter.LENGTH_U32))
	tree_expected.append(TYPE_ARRAY | HMASK)
	tree_expected.append_array(all_expected)
	assert_bytes_eq(_array_bytes([[all_values]]), tree_expected, "all types in nested tree")
	assert_eq(_array_bytes([[all_values]]).size(), 10 + all_expected.size())

	for case in cases:
		var inner: Array = _prefix(1, BinaryWriter.LENGTH_U32)
		inner.append(case.id | HMASK)
		inner.append_array(case.payload)
		var mixed_expected: Array = _prefix(2, BinaryWriter.LENGTH_U32)
		mixed_expected.append(ARRAY_UNKNOWN)
		mixed_expected.append(TYPE_ARRAY)
		mixed_expected.append_array(inner)
		mixed_expected.append(TYPE_INT)
		mixed_expected.append_array(_le(1, 8))
		assert_bytes_eq(_array_bytes([[case.value], 1]), mixed_expected, "%s mixed tree" % case.name)



# empty arrays
func test_empty_array_tags() -> void:
	assert_eq(typeof([]), TYPE_ARRAY)
	var untyped_expected: Array = _prefix(0, BinaryWriter.LENGTH_U32) + [ARRAY_UNKNOWN]
	assert_bytes_eq(_array_bytes([]), untyped_expected)
	assert_bytes_eq(_untagged([], BinaryWriter.LENGTH_U32), untyped_expected)
	var tagged := _tagged([], BinaryWriter.LENGTH_U32)
	assert_eq(tagged[0], TYPE_ARRAY)
	assert_bytes_eq(tagged.slice(1), untyped_expected)

	var typed_empty: Array[Array] = []
	var typed_expected: Array = _prefix(0, BinaryWriter.LENGTH_U32) + [TYPE_ARRAY | TMASK]
	assert_bytes_eq(_array_bytes(typed_empty), typed_expected)



# unsupported types in every path
func test_unsupported_types_all_paths() -> void:
	var rid: RID
	var signal_value: Signal
	var callable: Callable
	var timer := Timer.new()
	var unsupported: Array = [
		StringName("x"), NodePath("a/b"), rid, RefCounted.new(),
		callable, timer.timeout, Dictionary(),
	]
	assert_eq(unsupported.size(), 7)
	for value in unsupported:
		var tagged_writer = memory_writer(128)
		tagged_writer.write_variant(value)
		assert_error(tagged_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
		assert_eq(tagged_writer.get_total_bytes(), 0)
		assert_bytes_eq(_finish(tagged_writer), [])

		var untagged_writer = memory_writer(128)
		untagged_writer.write_variant_untagged(value)
		assert_error(untagged_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
		assert_eq(untagged_writer.get_total_bytes(), 0)
		assert_bytes_eq(_finish(untagged_writer), [])

		var array_writer = memory_writer(128)
		array_writer.write_array([value])
		assert_error(array_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
		assert_eq(array_writer.get_total_bytes(), 0)
		assert_bytes_eq(_finish(array_writer), [])

		# format validation runs before the prescan
		var format_writer = memory_writer(128)
		format_writer.write_array([value], BinaryWriter.LENGTH_U8, 16)
		assert_error(format_writer, BinaryWriter.UNKNOWN_INT_FORMAT)
		assert_eq(format_writer.get_total_bytes(), 0)
		_finish(format_writer)

		# nested levels already wrote the outer head before the inner prescan fails
		var nested_writer = memory_writer(128)
		nested_writer.write_array([[value]])
		assert_error(nested_writer, BinaryWriter.UNSUPPORTED_VARIANT_TYPE)
		assert_bytes_eq(
			_finish(nested_writer),
			_prefix(1, BinaryWriter.DEFAULT_LENGTH_KIND) + [TYPE_ARRAY | HMASK]
		)

	# empty typed arrays of unsupported builtins still write a masked tag
	var empty_nodes: Array[Node] = []
	assert_bytes_eq(
		_array_bytes(empty_nodes, BinaryWriter.DEFAULT_LENGTH_KIND),
		_prefix(0, BinaryWriter.DEFAULT_LENGTH_KIND) + [TYPE_OBJECT | TMASK]
	)
	var empty_names: Array[StringName] = []
	assert_bytes_eq(
		_array_bytes(empty_names, BinaryWriter.DEFAULT_LENGTH_KIND),
		_prefix(0, BinaryWriter.DEFAULT_LENGTH_KIND) + [TYPE_STRING_NAME | TMASK]
	)
	timer.free()



# formats and endianness across nesting
func test_nested_format_and_endian_variations() -> void:
	# u8 counts and int8 payload inside a homogeneous nested int array
	var int_nested: Array = [[42]]
	var int_expected: Array = [0x01, TYPE_ARRAY | HMASK, 0x01, TYPE_INT | HMASK, 0x2A]
	assert_bytes_eq(
		_array_bytes(
			int_nested, BinaryWriter.LENGTH_U8, false, BinaryWriter.LENGTH_U8,
			BinaryWriter.DEFAULT_FLOAT_FORMAT
		),
		int_expected
	)
	var int_tagged = memory_writer(128)
	int_tagged.write_variant(int_nested, BinaryWriter.LENGTH_U8, BinaryWriter.LENGTH_U8, BinaryWriter.DEFAULT_FLOAT_FORMAT)
	assert_no_error(int_tagged)
	var int_tagged_bytes := _finish(int_tagged)
	assert_eq(int_tagged_bytes[0], TYPE_ARRAY)
	assert_bytes_eq(int_tagged_bytes.slice(1), int_expected)

	# u16 big endian prefixes with f64 components inside a nested float array
	var float_nested: Array = [[1.5]]
	var float_payload := _f64(1.5)
	float_payload.reverse()
	var float_expected: Array = _prefix(1, BinaryWriter.LENGTH_U16, true) + [TYPE_ARRAY | HMASK]
	float_expected.append_array(_prefix(1, BinaryWriter.LENGTH_U16, true))
	float_expected.append(TYPE_FLOAT | HMASK)
	float_expected.append_array(float_payload)
	var big_writer = BinaryWriter.create_to_memory(256, BinaryWriter.BIG)
	big_writer.write_array(float_nested, BinaryWriter.LENGTH_U16, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE), (BinaryWriter.F64 | BinaryWriter.FLOAT_ERR_NAN | BinaryWriter.FLOAT_ERR_INF))
	assert_no_error(big_writer)
	assert_bytes_eq(_finish(big_writer), float_expected)

	# u64 prefixes propagate into every nested level
	var u64_nested: Array = [[1]]
	var u64_expected: Array = []
	u64_expected.append_array(_prefix(1, BinaryWriter.LENGTH_U64))
	u64_expected.append(TYPE_ARRAY | HMASK)
	u64_expected.append_array(_prefix(1, BinaryWriter.LENGTH_U64))
	u64_expected.append(TYPE_INT | HMASK)
	u64_expected.append_array(_le(1, 8))
	assert_bytes_eq(_array_bytes(u64_nested, BinaryWriter.LENGTH_U64), u64_expected)

	# opt out at the top leaves nested homogeneous layout intact
	var opt_out_expected: Array = _prefix(2, BinaryWriter.LENGTH_U32) + [ARRAY_UNKNOWN]
	opt_out_expected.append(TYPE_ARRAY)
	opt_out_expected.append_array(_prefix(1, BinaryWriter.LENGTH_U32))
	opt_out_expected.append(TYPE_INT | HMASK)
	opt_out_expected.append_array(_le(1, 8))
	opt_out_expected.append(TYPE_ARRAY)
	opt_out_expected.append_array(_prefix(1, BinaryWriter.LENGTH_U32))
	opt_out_expected.append(TYPE_INT | HMASK)
	opt_out_expected.append_array(_le(2, 8))
	assert_bytes_eq(
		_array_bytes([[1], [2]], BinaryWriter.LENGTH_U32, false, (BinaryWriter.I64 | BinaryWriter.INT_NO_TRUNCATE),
			BinaryWriter.DEFAULT_FLOAT_FORMAT, false),
		opt_out_expected
	)
