// bridges to godot so enums work
#include "binary_writer.hpp"

using namespace binot;

int64_t BinaryWriter::get_error_bound() const noexcept {
  return static_cast<int64_t>(this->get_error());
}

godot::Ref<BinaryWriter> BinaryWriter::create_from_access_bound(
  const godot::Ref<godot::FileAccess> file,
  const int64_t _buffer_size,
  const int64_t _endian
) {
  if (is_valid_buffer_size(_buffer_size) == false)
    return make_failed(Error::InvalidBufferSize);
  if (is_valid_endian(_endian) == false)
    return make_failed(Error::InvalidEndian);

  return create_to_access(
    file,
    static_cast<size_t>(_buffer_size),
    static_cast<Endian>(_endian)
  );
}

godot::Ref<BinaryWriter> BinaryWriter::create_with_sink_bound(
  const int64_t _buffer_size,
  const int64_t _endian,
  const godot::Ref<Sink> sink
) {
  if (is_valid_buffer_size(_buffer_size) == false)
    return make_failed(Error::InvalidBufferSize);
  if (is_valid_endian(_endian) == false)
    return make_failed(Error::InvalidEndian);

  return create(
    static_cast<size_t>(_buffer_size),
    static_cast<Endian>(_endian),
    sink
  );
}

godot::Ref<BinaryWriter> BinaryWriter::create_to_memory_bound(
  const int64_t _buffer_size,
  const int64_t _endian
) {
  if (is_valid_buffer_size(_buffer_size) == false)
    return make_failed(Error::InvalidBufferSize);
  if (is_valid_endian(_endian) == false)
    return make_failed(Error::InvalidEndian);

  return create_to_memory(
    static_cast<size_t>(_buffer_size),
    static_cast<Endian>(_endian)
  );
}

godot::Ref<BinaryWriter> BinaryWriter::create_to_file_bound(
  const godot::String& path,
  const int64_t _buffer_size,
  const int64_t _endian,
  const bool append
) {
  if (is_valid_buffer_size(_buffer_size) == false)
    return make_failed(Error::InvalidBufferSize);
  if (is_valid_endian(_endian) == false)
    return make_failed(Error::InvalidEndian);

  return create_to_file(
    path,
    static_cast<size_t>(_buffer_size),
    static_cast<Endian>(_endian),
    append
  );
}


// bridges
static bool is_valid_length_kind(const int64_t kind) {
  switch (static_cast<LengthKind>(kind)) {
    case LengthKind::LENGTH_U8:
    case LengthKind::LENGTH_U16:
    case LengthKind::LENGTH_U32:
    case LengthKind::LENGTH_U64:
      return true;
    default:
      return false;
  }
}

bool BinaryWriter::validate_formats(
  const int64_t length_kind,
  const int64_t int_format,
  const int64_t float_format
) {
  if (is_valid_length_kind(length_kind) == false) {
    this->set_error(Error::UnknownLengthKind);
    return false;
  }

  if (int_format < 0 || int_format > 15) {
    this->set_error(Error::UnknownIntFormat);
    return false;
  }

  if (float_format < 0 || float_format > 7) {
    this->set_error(Error::UnknownFloatFormat);
    return false;
  }

  return true;
}

void BinaryWriter::write_string_utf8_bound(
  const godot::String& value,
  const int64_t length_kind
) {
  if (this->validate_formats(length_kind, static_cast<int64_t>(DEFAULT_INT_FORMAT), static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)) == false)
    return;

  this->write_string_utf8(value, static_cast<LengthKind>(length_kind));
}

void BinaryWriter::write_int_bound(
  const int64_t value,
  const int64_t int_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), int_format, static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)) == false)
    return;

  this->write_int(value, static_cast<unsigned char>(int_format));
}

void BinaryWriter::write_float_bound(
  const double value,
  const int64_t float_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), static_cast<int64_t>(DEFAULT_INT_FORMAT), float_format) == false)
    return;

  this->write_float(value, static_cast<unsigned char>(float_format));
}

void BinaryWriter::write_i8_bound(const int64_t value, const bool truncate) {
  this->write_int(
    value, static_cast<unsigned char>(I8 | (truncate ? 0 : INT_NO_TRUNCATE))
  );
}
void BinaryWriter::write_u8_bound(const int64_t value, const bool truncate) {
  this->write_int(
    value, static_cast<unsigned char>(U8 | (truncate ? 0 : INT_NO_TRUNCATE))
  );
}
void BinaryWriter::write_i16_bound(const int64_t value, const bool truncate) {
  this->write_int(
    value, static_cast<unsigned char>(I16 | (truncate ? 0 : INT_NO_TRUNCATE))
  );
}
void BinaryWriter::write_u16_bound(const int64_t value, const bool truncate) {
  this->write_int(
    value, static_cast<unsigned char>(U16 | (truncate ? 0 : INT_NO_TRUNCATE))
  );
}
void BinaryWriter::write_i32_bound(const int64_t value, const bool truncate) {
  this->write_int(
    value, static_cast<unsigned char>(I32 | (truncate ? 0 : INT_NO_TRUNCATE))
  );
}
void BinaryWriter::write_u32_bound(const int64_t value, const bool truncate) {
  this->write_int(
    value, static_cast<unsigned char>(U32 | (truncate ? 0 : INT_NO_TRUNCATE))
  );
}
void BinaryWriter::write_i64_bound(const int64_t value, const bool truncate) {
  this->write_int(
    value, static_cast<unsigned char>(I64 | (truncate ? 0 : INT_NO_TRUNCATE))
  );
}
void BinaryWriter::write_u64_bound(const int64_t value, const bool truncate) {
  this->write_int(
    static_cast<int64_t>(value),
    static_cast<unsigned char>(U64 | (truncate ? 0 : INT_NO_TRUNCATE))
  );
}

void BinaryWriter::write_f32_bound(const double value) {
  this->write_float(value, F32 | FLOAT_ERR_NAN | FLOAT_ERR_INF);
}
void BinaryWriter::write_f32_inf_bound(const double value) {
  this->write_float(value, F32 | FLOAT_ERR_NAN);
}
void BinaryWriter::write_f32_nan_bound(const double value) {
  this->write_float(value, F32 | FLOAT_ERR_INF);
}
void BinaryWriter::write_f32_inf_nan_bound(const double value) {
  this->write_float(value, F32);
}
void BinaryWriter::write_f64_bound(const double value) {
  this->write_float(value, F64 | FLOAT_ERR_NAN | FLOAT_ERR_INF);
}
void BinaryWriter::write_f64_inf_bound(const double value) {
  this->write_float(value, F64 | FLOAT_ERR_NAN);
}
void BinaryWriter::write_f64_nan_bound(const double value) {
  this->write_float(value, F64 | FLOAT_ERR_INF);
}
void BinaryWriter::write_f64_inf_nan_bound(const double value) {
  this->write_float(value, F64);
}

void BinaryWriter::write_vector2_bound(
  const godot::Vector2& value,
  const int64_t float_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), static_cast<int64_t>(DEFAULT_INT_FORMAT), float_format) == false)
    return;

  this->write_vector2(value, static_cast<unsigned char>(float_format));
}

void BinaryWriter::write_vector3_bound(
  const godot::Vector3& value,
  const int64_t float_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), static_cast<int64_t>(DEFAULT_INT_FORMAT), float_format) == false)
    return;

  this->write_vector3(value, static_cast<unsigned char>(float_format));
}

void BinaryWriter::write_vector4_bound(
  const godot::Vector4& value,
  const int64_t float_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), static_cast<int64_t>(DEFAULT_INT_FORMAT), float_format) == false)
    return;

  this->write_vector4(value, static_cast<unsigned char>(float_format));
}

void BinaryWriter::write_rect2_bound(
  const godot::Rect2& value,
  const int64_t float_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), static_cast<int64_t>(DEFAULT_INT_FORMAT), float_format) == false)
    return;

  this->write_rect2(value, static_cast<unsigned char>(float_format));
}

void BinaryWriter::write_basis_bound(
  const godot::Basis& value,
  const int64_t float_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), static_cast<int64_t>(DEFAULT_INT_FORMAT), float_format) == false)
    return;

  this->write_basis(value, static_cast<unsigned char>(float_format));
}

void BinaryWriter::write_transform2d_bound(
  const godot::Transform2D& value,
  const int64_t float_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), static_cast<int64_t>(DEFAULT_INT_FORMAT), float_format) == false)
    return;

  this->write_transform2d(value, static_cast<unsigned char>(float_format));
}

void BinaryWriter::write_transform3d_bound(
  const godot::Transform3D& value,
  const int64_t float_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), static_cast<int64_t>(DEFAULT_INT_FORMAT), float_format) == false)
    return;

  this->write_transform3d(value, static_cast<unsigned char>(float_format));
}

void BinaryWriter::write_plane_bound(
  const godot::Plane& value,
  const int64_t float_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), static_cast<int64_t>(DEFAULT_INT_FORMAT), float_format) == false)
    return;

  this->write_plane(value, static_cast<unsigned char>(float_format));
}

void BinaryWriter::write_quaternion_bound(
  const godot::Quaternion& value,
  const int64_t float_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), static_cast<int64_t>(DEFAULT_INT_FORMAT), float_format) == false)
    return;

  this->write_quaternion(value, static_cast<unsigned char>(float_format));
}

void BinaryWriter::write_aabb_bound(
  const godot::AABB& value,
  const int64_t float_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), static_cast<int64_t>(DEFAULT_INT_FORMAT), float_format) == false)
    return;

  this->write_aabb(value, static_cast<unsigned char>(float_format));
}

void BinaryWriter::write_projection_bound(
  const godot::Projection& value,
  const int64_t float_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), static_cast<int64_t>(DEFAULT_INT_FORMAT), float_format) == false)
    return;

  this->write_projection(value, static_cast<unsigned char>(float_format));
}

void BinaryWriter::write_vector2i_bound(
  const godot::Vector2i& value,
  const int64_t int_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), int_format, static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)) == false)
    return;

  this->write_vector2i(value, static_cast<unsigned char>(int_format));
}

void BinaryWriter::write_vector3i_bound(
  const godot::Vector3i& value,
  const int64_t int_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), int_format, static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)) == false)
    return;

  this->write_vector3i(value, static_cast<unsigned char>(int_format));
}

void BinaryWriter::write_vector4i_bound(
  const godot::Vector4i& value,
  const int64_t int_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), int_format, static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)) == false)
    return;

  this->write_vector4i(value, static_cast<unsigned char>(int_format));
}

void BinaryWriter::write_rect2i_bound(
  const godot::Rect2i& value,
  const int64_t int_format
) {
  if (this->validate_formats(static_cast<int64_t>(DEFAULT_LENGTH_KIND), int_format, static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)) == false)
    return;

  this->write_rect2i(value, static_cast<unsigned char>(int_format));
}

void BinaryWriter::write_variant_bound(
  const godot::Variant& value,
  const int64_t length_kind,
  const int64_t int_format,
  const int64_t float_format,
  const bool allow_homogeneous
) {
  if (this->validate_formats(length_kind, int_format, float_format) == false)
    return;

  this->write_variant(
    value,
    static_cast<LengthKind>(length_kind),
    static_cast<unsigned char>(int_format),
    static_cast<unsigned char>(float_format),
    allow_homogeneous
  );
}

void BinaryWriter::write_packed_byte_array_bound(
  const godot::PackedByteArray& value,
  const int64_t length_kind
) {
  if (this->validate_formats(length_kind, static_cast<int64_t>(DEFAULT_INT_FORMAT), static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)) == false)
    return;

  this->write_packed_byte_array(
    value, static_cast<LengthKind>(length_kind)
  );
}

void BinaryWriter::write_packed_int32_array_bound(
  const godot::PackedInt32Array& value,
  const int64_t length_kind
) {
  if (this->validate_formats(length_kind, static_cast<int64_t>(DEFAULT_INT_FORMAT), static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)) == false)
    return;

  this->write_packed_int32_array(
    value, static_cast<LengthKind>(length_kind)
  );
}

void BinaryWriter::write_packed_int64_array_bound(
  const godot::PackedInt64Array& value,
  const int64_t length_kind
) {
  if (this->validate_formats(length_kind, static_cast<int64_t>(DEFAULT_INT_FORMAT), static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)) == false)
    return;

  this->write_packed_int64_array(
    value, static_cast<LengthKind>(length_kind)
  );
}

void BinaryWriter::write_packed_float32_array_bound(
  const godot::PackedFloat32Array& value,
  const int64_t length_kind
) {
  if (this->validate_formats(length_kind, static_cast<int64_t>(DEFAULT_INT_FORMAT), static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)) == false)
    return;

  this->write_packed_float32_array(
    value, static_cast<LengthKind>(length_kind)
  );
}

void BinaryWriter::write_packed_float64_array_bound(
  const godot::PackedFloat64Array& value,
  const int64_t length_kind
) {
  if (this->validate_formats(length_kind, static_cast<int64_t>(DEFAULT_INT_FORMAT), static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)) == false)
    return;

  this->write_packed_float64_array(
    value, static_cast<LengthKind>(length_kind)
  );
}

void BinaryWriter::write_packed_string_utf8_array_bound(
  const godot::PackedStringArray& value,
  const int64_t length_kind
) {
  if (this->validate_formats(length_kind, static_cast<int64_t>(DEFAULT_INT_FORMAT), static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)) == false)
    return;

  this->write_packed_string_utf8_array(
    value, static_cast<LengthKind>(length_kind)
  );
}

void BinaryWriter::write_packed_vector2_array_bound(
  const godot::PackedVector2Array& value,
  const int64_t length_kind,
  const int64_t float_format
) {
  if (this->validate_formats(length_kind, static_cast<int64_t>(DEFAULT_INT_FORMAT), float_format) == false)
    return;

  this->write_packed_vector2_array(
    value,
    static_cast<LengthKind>(length_kind),
    static_cast<unsigned char>(float_format)
  );
}

void BinaryWriter::write_packed_vector3_array_bound(
  const godot::PackedVector3Array& value,
  const int64_t length_kind,
  const int64_t float_format
) {
  if (this->validate_formats(length_kind, static_cast<int64_t>(DEFAULT_INT_FORMAT), float_format) == false)
    return;

  this->write_packed_vector3_array(
    value,
    static_cast<LengthKind>(length_kind),
    static_cast<unsigned char>(float_format)
  );
}

void BinaryWriter::write_packed_vector4_array_bound(
  const godot::PackedVector4Array& value,
  const int64_t length_kind,
  const int64_t float_format
) {
  if (this->validate_formats(length_kind, static_cast<int64_t>(DEFAULT_INT_FORMAT), float_format) == false)
    return;

  this->write_packed_vector4_array(
    value,
    static_cast<LengthKind>(length_kind),
    static_cast<unsigned char>(float_format)
  );
}

void BinaryWriter::write_packed_color_array_bound(
  const godot::PackedColorArray& value,
  const int64_t length_kind
) {
  if (this->validate_formats(length_kind, static_cast<int64_t>(DEFAULT_INT_FORMAT), static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)) == false)
    return;

  this->write_packed_color_array(
    value, static_cast<LengthKind>(length_kind)
  );
}

void BinaryWriter::write_color_bound(const godot::Color& value) {
  this->write_color(value);
}

void BinaryWriter::write_variant_untagged_bound(
  const godot::Variant& value,
  const int64_t length_kind,
  const int64_t int_format,
  const int64_t float_format,
  const bool allow_homogeneous
) {
  if (this->validate_formats(length_kind, int_format, float_format) == false)
    return;

  this->write_variant_untagged(
    value,
    static_cast<LengthKind>(length_kind),
    static_cast<unsigned char>(int_format),
    static_cast<unsigned char>(float_format),
    allow_homogeneous
  );
}

void BinaryWriter::write_array_bound(
  const godot::Array& arr,
  const int64_t length_kind,
  const int64_t int_format,
  const int64_t float_format,
  const bool allow_homogeneous
) {
  if (this->validate_formats(length_kind, int_format, float_format) == false)
    return;

  this->write_array(
    arr,
    static_cast<LengthKind>(length_kind),
    static_cast<unsigned char>(int_format),
    static_cast<unsigned char>(float_format),
    allow_homogeneous
  );
}
