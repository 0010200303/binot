// bridges to godot so enums work
#include "binary_reader.hpp"

using namespace binot;

int64_t BinaryReader::get_error_bound() const noexcept {
  return static_cast<int64_t>(this->get_error());
}

int64_t BinaryReader::get_endian_bound() const noexcept {
  return static_cast<int64_t>(this->get_endian());
}

godot::Ref<BinaryReader> BinaryReader::create_with_source_bound(
  const int64_t _buffer_size,
  const int64_t _endian,
  const godot::Ref<Source> _source
) {
  if (is_valid_buffer_size(_buffer_size) == false)
    return make_failed(Error::InvalidBufferSize);
  if (is_valid_endian(_endian) == false)
    return make_failed(Error::InvalidEndian);

  return create(
    static_cast<size_t>(_buffer_size),
    static_cast<Endian>(_endian),
    _source
  );
}

godot::Ref<BinaryReader> BinaryReader::create_to_memory_bound(
  const godot::PackedByteArray& data,
  const int64_t _buffer_size,
  const int64_t _endian
) {
  if (is_valid_buffer_size(_buffer_size) == false)
    return make_failed(Error::InvalidBufferSize);
  if (is_valid_endian(_endian) == false)
    return make_failed(Error::InvalidEndian);

  return create_to_memory(
    data, static_cast<size_t>(_buffer_size), static_cast<Endian>(_endian)
  );
}

godot::Ref<BinaryReader> BinaryReader::create_to_file_bound(
  const godot::String& path,
  const int64_t _buffer_size,
  const int64_t _endian
) {
  if (is_valid_buffer_size(_buffer_size) == false)
    return make_failed(Error::InvalidBufferSize);
  if (is_valid_endian(_endian) == false)
    return make_failed(Error::InvalidEndian);

  return create_to_file(
    path, static_cast<size_t>(_buffer_size), static_cast<Endian>(_endian)
  );
}

godot::Ref<BinaryReader> BinaryReader::create_from_access_bound(
  const godot::Ref<godot::FileAccess> file,
  const int64_t _buffer_size,
  const int64_t _endian
) {
  if (is_valid_buffer_size(_buffer_size) == false)
    return make_failed(Error::InvalidBufferSize);
  if (is_valid_endian(_endian) == false)
    return make_failed(Error::InvalidEndian);

  return create(
    file, static_cast<size_t>(_buffer_size), static_cast<Endian>(_endian)
  );
}

godot::String BinaryReader::read_string_utf8_bound(const int64_t length_kind) {
  switch (static_cast<LengthKind>(length_kind)) {
    case LengthKind::LENGTH_U8:
    case LengthKind::LENGTH_U16:
    case LengthKind::LENGTH_U32:
    case LengthKind::LENGTH_U64:
      break;
    default:
      this->set_error(Error::UnknownLengthKind);
      return godot::String();
  }
  return this->read_string_utf8(static_cast<LengthKind>(length_kind));
}

static bool reader_valid_length_kind(const int64_t kind) {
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

static bool reader_valid_float_format(const int64_t format) {
  return format >= 0 && format <= (F64 | FLOAT_ERR_NAN | FLOAT_ERR_INF);
}

godot::PackedByteArray BinaryReader::read_packed_byte_array_bound(
  const int64_t length_kind
) {
  if (reader_valid_length_kind(length_kind) == false) {
    this->set_error(Error::UnknownLengthKind);
    return godot::PackedByteArray();
  }
  return this->read_packed_byte_array(static_cast<LengthKind>(length_kind));
}
godot::PackedInt32Array BinaryReader::read_packed_int32_array_bound(
  const int64_t length_kind
) {
  if (reader_valid_length_kind(length_kind) == false) {
    this->set_error(Error::UnknownLengthKind);
    return godot::PackedInt32Array();
  }
  return this->read_packed_int32_array(static_cast<LengthKind>(length_kind));
}
godot::PackedInt64Array BinaryReader::read_packed_int64_array_bound(
  const int64_t length_kind
) {
  if (reader_valid_length_kind(length_kind) == false) {
    this->set_error(Error::UnknownLengthKind);
    return godot::PackedInt64Array();
  }
  return this->read_packed_int64_array(static_cast<LengthKind>(length_kind));
}
godot::PackedFloat32Array BinaryReader::read_packed_float32_array_bound(
  const int64_t length_kind
) {
  if (reader_valid_length_kind(length_kind) == false) {
    this->set_error(Error::UnknownLengthKind);
    return godot::PackedFloat32Array();
  }
  return this->read_packed_float32_array(static_cast<LengthKind>(length_kind));
}
godot::PackedFloat64Array BinaryReader::read_packed_float64_array_bound(
  const int64_t length_kind
) {
  if (reader_valid_length_kind(length_kind) == false) {
    this->set_error(Error::UnknownLengthKind);
    return godot::PackedFloat64Array();
  }
  return this->read_packed_float64_array(static_cast<LengthKind>(length_kind));
}
godot::PackedStringArray BinaryReader::read_packed_string_utf8_array_bound(
  const int64_t length_kind
) {
  if (reader_valid_length_kind(length_kind) == false) {
    this->set_error(Error::UnknownLengthKind);
    return godot::PackedStringArray();
  }
  return this->read_packed_string_utf8_array(static_cast<LengthKind>(length_kind));
}
godot::PackedVector2Array BinaryReader::read_packed_vector2_array_bound(
  const int64_t length_kind,
  const int64_t float_format
) {
  if (reader_valid_length_kind(length_kind) == false) {
    this->set_error(Error::UnknownLengthKind);
    return godot::PackedVector2Array();
  }
  if (reader_valid_float_format(float_format) == false) {
    this->set_error(Error::UnknownFloatFormat);
    return godot::PackedVector2Array();
  }
  return this->read_packed_vector2_array(
    static_cast<LengthKind>(length_kind),
    static_cast<unsigned char>(float_format)
  );
}
godot::PackedVector3Array BinaryReader::read_packed_vector3_array_bound(
  const int64_t length_kind,
  const int64_t float_format
) {
  if (reader_valid_length_kind(length_kind) == false) {
    this->set_error(Error::UnknownLengthKind);
    return godot::PackedVector3Array();
  }
  if (reader_valid_float_format(float_format) == false) {
    this->set_error(Error::UnknownFloatFormat);
    return godot::PackedVector3Array();
  }
  return this->read_packed_vector3_array(
    static_cast<LengthKind>(length_kind),
    static_cast<unsigned char>(float_format)
  );
}
godot::PackedVector4Array BinaryReader::read_packed_vector4_array_bound(
  const int64_t length_kind,
  const int64_t float_format
) {
  if (reader_valid_length_kind(length_kind) == false) {
    this->set_error(Error::UnknownLengthKind);
    return godot::PackedVector4Array();
  }
  if (reader_valid_float_format(float_format) == false) {
    this->set_error(Error::UnknownFloatFormat);
    return godot::PackedVector4Array();
  }
  return this->read_packed_vector4_array(
    static_cast<LengthKind>(length_kind),
    static_cast<unsigned char>(float_format)
  );
}
godot::PackedColorArray BinaryReader::read_packed_color_array_bound(
  const int64_t length_kind
) {
  if (reader_valid_length_kind(length_kind) == false) {
    this->set_error(Error::UnknownLengthKind);
    return godot::PackedColorArray();
  }
  return this->read_packed_color_array(static_cast<LengthKind>(length_kind));
}

static bool reader_valid_int_format(const int64_t format) {
  return format >= 0 && format <= (U64 | INT_NO_TRUNCATE);
}

godot::Variant BinaryReader::read_variant_bound(
  const int64_t length_kind,
  const int64_t int_format,
  const int64_t float_format
) {
  if (reader_valid_length_kind(length_kind) == false) {
    this->set_error(Error::UnknownLengthKind);
    return godot::Variant();
  }
  if (reader_valid_int_format(int_format) == false) {
    this->set_error(Error::UnknownIntFormat);
    return godot::Variant();
  }
  if (reader_valid_float_format(float_format) == false) {
    this->set_error(Error::UnknownFloatFormat);
    return godot::Variant();
  }
  return this->read_variant(
    static_cast<LengthKind>(length_kind),
    static_cast<unsigned char>(int_format),
    static_cast<unsigned char>(float_format)
  );
}

godot::Variant BinaryReader::read_variant_untagged_bound(
  const int64_t type,
  const int64_t length_kind,
  const int64_t int_format,
  const int64_t float_format
) {
  if (type < static_cast<int64_t>(Type::NIL) ||
      type > static_cast<int64_t>(Type::PACKED_VECTOR4_ARRAY)) {
    this->set_error(Error::UnsupportedVariantType);
    return godot::Variant();
  }
  if (reader_valid_length_kind(length_kind) == false) {
    this->set_error(Error::UnknownLengthKind);
    return godot::Variant();
  }
  if (reader_valid_int_format(int_format) == false) {
    this->set_error(Error::UnknownIntFormat);
    return godot::Variant();
  }
  if (reader_valid_float_format(float_format) == false) {
    this->set_error(Error::UnknownFloatFormat);
    return godot::Variant();
  }
  return this->read_variant_untagged(
    static_cast<Type>(type),
    static_cast<LengthKind>(length_kind),
    static_cast<unsigned char>(int_format),
    static_cast<unsigned char>(float_format)
  );
}

godot::Array BinaryReader::read_array_bound(
  const int64_t length_kind,
  const int64_t int_format,
  const int64_t float_format
) {
  if (reader_valid_length_kind(length_kind) == false) {
    this->set_error(Error::UnknownLengthKind);
    return godot::Array();
  }
  if (reader_valid_int_format(int_format) == false) {
    this->set_error(Error::UnknownIntFormat);
    return godot::Array();
  }
  if (reader_valid_float_format(float_format) == false) {
    this->set_error(Error::UnknownFloatFormat);
    return godot::Array();
  }
  return this->read_array(
    static_cast<LengthKind>(length_kind),
    static_cast<unsigned char>(int_format),
    static_cast<unsigned char>(float_format)
  );
}
