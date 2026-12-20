#include "binary_reader.hpp"

#include <algorithm>
#include <cmath>

#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/script.hpp>
#include <godot_cpp/classes/global_constants.hpp>
#include <godot_cpp/core/class_db.hpp>

#include "bridges/enum_bindings.hpp"
#include "schema/binary_base.hpp"

using namespace binot;

BinaryReader::BinaryReader(
  const size_t _buffer_size,
  const Endian _endian,
  const godot::Ref<Source>& _source
) : buffer_size(_buffer_size),
    endian(_endian),
    swap_bytes(
      ((_endian == Endian::Little) ||
       (_endian == Endian::Native && binot::host_is_little())) !=
        binot::host_is_little()
    ),
    source(_source) {
  if (this->source.is_null() || this->source->is_valid() == false)
    this->set_error(Error::SourceInvalid);
}

godot::Ref<BinaryReader> BinaryReader::make_failed(
  const Error _error,
  const Endian _endian
) {
  godot::Ref<BinaryReader> reader(memnew(BinaryReader(0, _endian)));
  reader->error = _error;
  return reader;
}

godot::Ref<BinaryReader> BinaryReader::create(
  const size_t _buffer_size,
  const Endian _endian,
  const godot::Ref<Source>& _source
) {
  return godot::Ref<BinaryReader>(
    memnew(BinaryReader(_buffer_size, _endian, _source))
  );
}

godot::Ref<BinaryReader> BinaryReader::create_to_memory(
  const godot::PackedByteArray& data,
  const size_t _buffer_size,
  const Endian _endian
) {
  return create(
    _buffer_size, _endian, godot::Ref<Source>(MemorySource::create(data))
  );
}

godot::Ref<BinaryReader> BinaryReader::create_to_file(
  const godot::String& path,
  const size_t _buffer_size,
  const Endian _endian
) {
  godot::Ref<FileAccessSource> file_source = FileAccessSource::open(
    path, godot::FileAccess::READ
  );
  if (file_source.is_null())
    return make_failed(Error::SourceInvalid, _endian);

  return create(
    _buffer_size, _endian, godot::Ref<Source>(file_source)
  );
}

godot::Ref<BinaryReader> BinaryReader::create(
  const godot::Ref<godot::FileAccess>& file,
  const size_t _buffer_size,
  const Endian _endian
) {
  return create(
    _buffer_size, _endian,
    godot::Ref<Source>(FileAccessSource::create(file))
  );
}

godot::Ref<BinaryReader> BinaryReader::create_to_access(
  const godot::Ref<godot::FileAccess>& file,
  const size_t _buffer_size,
  const Endian _endian
) {
  return create(file, _buffer_size, _endian);
}

void BinaryReader::set_source(const godot::Ref<Source> new_source) {
  this->source = new_source;
  this->buffer.clear();
  this->buffer_position = 0;
  this->buffer_length = 0;
  this->position = 0;

  if (this->source.is_null() || this->source->is_valid() == false)
    this->set_error(Error::SourceInvalid);
}

void BinaryReader::close() {
  if (this->source.is_valid())
    this->source->close();
}

bool BinaryReader::refill() {
  if (this->buffer_size == 0 || this->source.is_null())
    return false;

  if (this->buffer.size() < this->buffer_size)
    this->buffer.resize(this->buffer_size);

  this->buffer_position = 0;
  this->buffer_length = 0;

  const int64_t read_count = this->source->read(
    this->buffer.data(),
    static_cast<int64_t>(this->buffer_size)
  );
  if (read_count < 0) {
    this->set_error(Error::SourceReadFailed);
    return false;
  }

  this->buffer_length = static_cast<size_t>(read_count);
  return read_count > 0;
}

bool BinaryReader::read_raw(void* dst, const size_t size) {
  if (this->has_error() == true)
    return false;
  if (this->source.is_null()) {
    this->set_error(Error::SourceInvalid);
    return false;
  }
  if (size == 0)
    return true;

  uint8_t* out = static_cast<uint8_t*>(dst);
  size_t out_read = 0;

  while (out_read < size) {
    const size_t available = this->buffer_length - this->buffer_position;
    if (available > 0) {
      const size_t count = std::min(available, size - out_read);
      
      std::memcpy(out + out_read, this->buffer.data() + this->buffer_position, count);
      this->buffer_position += count;
      this->position += static_cast<int64_t>(count);
      out_read += count;

      continue;
    }

    if (this->buffer_size == 0) {
      const int64_t read_count = this->source->read(
        out + out_read, static_cast<int64_t>(size - out_read)
      );
      if (read_count < 0) {
        this->set_error(Error::SourceReadFailed);
        return false;
      }
      if (read_count == 0) {
        this->set_error(Error::UnexpectedEnd);
        return false;
      }

      out_read += static_cast<size_t>(read_count);
      this->position += read_count;

      continue;
    }

    if (this->refill() == false) {
      this->set_error(Error::UnexpectedEnd);
      return false;
    }
  }
  return true;
}

int64_t BinaryReader::get_remaining() const {
  if (this->source.is_null())
    return -1;

  const int64_t length = this->source->get_length();
  if (length < 0)
    return -1;
  return length - this->position;
}

bool BinaryReader::is_eof() const {
  if (this->has_error() == true)
    return false;
  if (this->buffer_position < this->buffer_length)
    return false;

  return this->get_remaining() == 0;
}

bool BinaryReader::seek(const int64_t new_position) {
  if (this->has_error() == true || this->source.is_null())
    return false;
  if (new_position < 0)
    return false;

  if (this->source->seek(new_position) == false) {
    this->set_error(Error::SourceReadFailed);
    return false;
  }

  this->buffer_position = 0;
  this->buffer_length = 0;
  this->position = new_position;
  return true;
}

bool BinaryReader::skip(const int64_t byte_count) {
  if (byte_count < 0)
    return false;
  if (byte_count == 0)
    return true;

  // easier path for small skip
  if (this->buffer_position == this->buffer_length && this->source.is_valid() &&
      this->source->seek(this->position + byte_count) == true) {
    this->position += byte_count;
    return true;     
  }

  uint8_t scratch[256];
  int64_t remaining = byte_count;
  while (remaining > 0) {
    const size_t chunk = static_cast<size_t>(std::min<int64_t>(remaining, sizeof(scratch)));
    if (this->read_raw(scratch, chunk) == false)
      return false;
    remaining -= static_cast<int64_t>(chunk);
  }

  return true;
}

bool BinaryReader::is_int_valid(const int64_t value, const unsigned char format) {
  if (format > (U64 | INT_NO_TRUNCATE)) {
    this->set_error(Error::UnknownIntFormat);
    return false;
  }

  switch (format & 7) {
    case I8:
      if (value >= INT8_MIN && value <= INT8_MAX) return true;
      this->set_error(Error::OutOfRangeI8);
      return false;
    case U8:
      if (value >= 0 && value <= UINT8_MAX) return true;
      this->set_error(Error::OutOfRangeU8);
      return false;
    case I16:
      if (value >= INT16_MIN && value <= INT16_MAX) return true;
      this->set_error(Error::OutOfRangeI16);
      return false;
    case U16:
      if (value >= 0 && value <= UINT16_MAX) return true;
      this->set_error(Error::OutOfRangeU16);
      return false;
    case I32:
      if (value >= INT32_MIN && value <= INT32_MAX) return true;
      this->set_error(Error::OutOfRangeI32);
      return false;
    case U32:
      if (value >= 0 && value <= static_cast<int64_t>(UINT32_MAX)) return true;
      this->set_error(Error::OutOfRangeU32);
      return false;
    case I64:
    case U64:
      return true;
    default:
      this->set_error(Error::UnknownIntFormat);
      return false;
  }
}

bool BinaryReader::is_float_valid(const double value, const unsigned char format) {
  if (format > (F64 | FLOAT_ERR_NAN | FLOAT_ERR_INF)) {
    this->set_error(Error::UnknownFloatFormat);
    return false;
  }

  if ((format & FLOAT_ERR_NAN) && std::isnan(value)) {
    if (format & F64)
      this->set_error(Error::F64IsNaN);
    else
      this->set_error(Error::F32IsNaN);
    return false;
  }
  if ((format & FLOAT_ERR_INF) && std::isinf(value)) {
    if (format & F64)
      this->set_error(Error::F64IsInf);
    else
      this->set_error(Error::F32IsInf);
    return false;
  }
  return true;
}

godot::PackedByteArray BinaryReader::read_bytes(const int64_t byte_count) {
  godot::PackedByteArray out;
  if (byte_count <= 0)
    return out;
  if (out.resize(byte_count) != godot::OK) {
    this->set_error(Error::OutOfMemory);
    return out;
  }

  if (this->read_raw(out.ptrw(), static_cast<size_t>(byte_count)) == false)
    out.clear();
  return out;
}

float BinaryReader::read_f32() {
  const uint32_t bits = this->read_scalar<uint32_t>();
  float value;
  std::memcpy(&value, &bits, sizeof(value));
  return value;
}

double BinaryReader::read_f64() {
  const uint64_t bits = this->read_scalar<uint64_t>();
  double value;
  std::memcpy(&value, &bits, sizeof(value));
  return value;
}

void BinaryReader::read_float_components(
  double* values,
  const size_t count,
  const unsigned char format
) {
  if (this->has_error() == true)
    return;
  if (format > (F64 | FLOAT_ERR_NAN | FLOAT_ERR_INF)) {
    this->set_error(Error::UnknownFloatFormat);
    return;
  }
  if (count == 0)
    return;

  const bool is_f64 = (format & F64) != 0;
  const size_t component_size = is_f64 ? sizeof(double) : sizeof(float);
  const size_t total_size = component_size * count;

  uint8_t stack_buffer[16 * sizeof(double)];
  uint8_t* raw = stack_buffer;

  // bigger buffer if needed
  std::vector<uint8_t> heap_buffer;
  if (total_size > sizeof(stack_buffer)) {
    heap_buffer.resize(total_size);
    raw = heap_buffer.data();
  }

  if (this->read_raw(raw, total_size) == false)
    return;

  for (size_t i = 0; i < count; ++i) {
    const uint8_t* source = raw + i * component_size;
    if (is_f64) {
      uint64_t bits;
      std::memcpy(&bits, source, sizeof(bits));
      if (this->swap_bytes == true)
        bits = binot::bswap(bits);

      double value;
      std::memcpy(&value, &bits, sizeof(value));
      values[i] = value;
    }
    else {
      uint32_t bits;
      std::memcpy(&bits, source, sizeof(bits));
      if (this->swap_bytes == true)
        bits = binot::bswap(bits);

      float value;
      std::memcpy(&value, &bits, sizeof(value));
      values[i] = static_cast<double>(value);
    }

    if (this->is_float_valid(values[i], format) == false)
      return;
  }
}

void BinaryReader::read_int_components(
  int64_t* values,
  const size_t count,
  const unsigned char format
) {
  if (this->has_error() == true)
    return;
  if (format > (U64 | INT_NO_TRUNCATE)) {
    this->set_error(Error::UnknownIntFormat);
    return;
  }
  if (count == 0)
    return;

  const unsigned char type = format & 7;
  size_t component_size = 0;
  switch (type) {
    case I8:
    case U8:
      component_size = sizeof(int8_t);
      break;
    case I16:
    case U16:
      component_size = sizeof(int16_t);
      break;
    case I32:
    case U32:
      component_size = sizeof(int32_t);
      break;
    case I64:
    case U64:
      component_size = sizeof(int64_t);
      break;
  }
  const size_t total_size = component_size * count;
  
  uint8_t stack_buffer[16 * sizeof(int64_t)];
  uint8_t* raw = stack_buffer;

  // bigger buffer if needed
  std::vector<uint8_t> heap_buffer;
  if (total_size > sizeof(stack_buffer)) {
    heap_buffer.resize(total_size);
    raw = heap_buffer.data();
  }

  if (this->read_raw(raw, total_size) == false)
    return;

  for (size_t i = 0; i < count; ++i) {
    const uint8_t* source = raw + i * component_size;
    int64_t value = 0;

    switch (type) {
      case I8: {
        int8_t v;
        std::memcpy(&v, source, sizeof(v));
        value = v;
        break;
      }
      case U8: {
        uint8_t v;
        std::memcpy(&v, source, sizeof(v));
        value = v;
        break;
      }
      case I16: {
        uint16_t bits;
        std::memcpy(&bits, source, sizeof(bits));
        if (this->swap_bytes == true)
          bits = binot::bswap(bits);
        
        int16_t v;
        std::memcpy(&v, &bits, sizeof(v));
        value = v;
        break;
      }
      case U16: {
        uint16_t bits; std::memcpy(&bits, source, sizeof(bits));
        if (this->swap_bytes == true)
          bits = binot::bswap(bits);
        
        value = bits;
        break;
      }
      case I32: {
        uint32_t bits;
        std::memcpy(&bits, source, sizeof(bits));
        if (this->swap_bytes == true)
          bits = binot::bswap(bits);
        
        int32_t v;
        std::memcpy(&v, &bits, sizeof(v));
        value = v;
        break;
      }
      case U32: {
        uint32_t bits;
        std::memcpy(&bits, source, sizeof(bits));
        if (this->swap_bytes == true)
          bits = binot::bswap(bits);
        
        value = bits;
        break;
      }
      case I64: {
        uint64_t bits;
        std::memcpy(&bits, source, sizeof(bits));
        if (this->swap_bytes == true)
          bits = binot::bswap(bits);
        
        int64_t v;
        std::memcpy(&v, &bits, sizeof(v));
        value = v;
        break;
      }
      case U64: {
        uint64_t bits;
        std::memcpy(&bits, source, sizeof(bits));
        if (this->swap_bytes == true)
          bits = binot::bswap(bits);
        
        value = static_cast<int64_t>(bits);
        break;
      }
    }

    if (this->is_int_valid(value, format) == false)
      return;
    values[i] = value;
  }
}

int64_t BinaryReader::read_int(const unsigned char format) {
  int64_t value = 0;
  this->read_int_components(&value, 1, format);
  if (this->has_error() == true)
    return 0;
  return value;
}

double BinaryReader::read_float(const unsigned char format) {
  double value = 0.0;
  this->read_float_components(&value, 1, format);
  if (this->has_error() == true)
    return 0.0;
  return value;
}

godot::Variant BinaryReader::read_variant_untagged(
  const Type type,
  const LengthKind length_kind,
  const unsigned char int_format,
  const unsigned char float_format
) {
  switch (type) {
    case Type::NIL:
      return godot::Variant();
    case Type::BOOL:
      return godot::Variant(this->read_bool());
    case Type::INT:
      return godot::Variant(this->read_int(int_format));
    case Type::FLOAT:
      return godot::Variant(this->read_float(float_format));
    case Type::STRING:
      return godot::Variant(this->read_string_utf8(length_kind));
    case Type::VECTOR2:
      return godot::Variant(this->read_vector2(float_format));
    case Type::VECTOR2I:
      return godot::Variant(this->read_vector2i(int_format));
    case Type::VECTOR3:
      return godot::Variant(this->read_vector3(float_format));
    case Type::VECTOR3I:
      return godot::Variant(this->read_vector3i(int_format));
    case Type::VECTOR4:
      return godot::Variant(this->read_vector4(float_format));
    case Type::VECTOR4I:
      return godot::Variant(this->read_vector4i(int_format));
    case Type::RECT2:
      return godot::Variant(this->read_rect2(float_format));
    case Type::RECT2I:
      return godot::Variant(this->read_rect2i(int_format));
    case Type::BASIS:
      return godot::Variant(this->read_basis(float_format));
    case Type::TRANSFORM2D:
      return godot::Variant(this->read_transform2d(float_format));
    case Type::TRANSFORM3D:
      return godot::Variant(this->read_transform3d(float_format));
    case Type::PLANE:
      return godot::Variant(this->read_plane(float_format));
    case Type::QUATERNION:
      return godot::Variant(this->read_quaternion(float_format));
    case Type::AABB:
      return godot::Variant(this->read_aabb(float_format));
    case Type::PROJECTION:
      return godot::Variant(this->read_projection(float_format));
    case Type::COLOR:
      return godot::Variant(this->read_color());
    case Type::ARRAY:
      return godot::Variant(this->read_array(length_kind, int_format, float_format));
    case Type::PACKED_BYTE_ARRAY:
      return godot::Variant(this->read_packed_byte_array(length_kind));
    case Type::PACKED_INT32_ARRAY:
      return godot::Variant(this->read_packed_int32_array(length_kind));
    case Type::PACKED_INT64_ARRAY:
      return godot::Variant(this->read_packed_int64_array(length_kind));
    case Type::PACKED_FLOAT32_ARRAY:
      return godot::Variant(this->read_packed_float32_array(length_kind));
    case Type::PACKED_FLOAT64_ARRAY:
      return godot::Variant(this->read_packed_float64_array(length_kind));
    case Type::PACKED_STRING_ARRAY:
      return godot::Variant(this->read_packed_string_utf8_array(length_kind));
    case Type::PACKED_VECTOR2_ARRAY:
      return godot::Variant(this->read_packed_vector2_array(length_kind, float_format));
    case Type::PACKED_VECTOR3_ARRAY:
      return godot::Variant(this->read_packed_vector3_array(length_kind, float_format));
    case Type::PACKED_VECTOR4_ARRAY:
      return godot::Variant(this->read_packed_vector4_array(length_kind, float_format));
    case Type::PACKED_COLOR_ARRAY:
      return godot::Variant(this->read_packed_color_array(length_kind));
    default:
      this->set_error(Error::UnsupportedVariantType);
      return godot::Variant();
  }
}

godot::Vector2 BinaryReader::read_vector2(const unsigned char float_format) {
  double v[2] = { 0.0, 0.0 };
  this->read_float_components(v, 2, float_format);
  if (this->has_error() == true)
    return godot::Vector2();
  return godot::Vector2(v[0], v[1]);
}

godot::Vector2i BinaryReader::read_vector2i(const unsigned char int_format) {
  int64_t v[2] = { 0, 0 };
  this->read_int_components(v, 2, int_format);
  if (this->has_error() == true)
    return godot::Vector2i();
  return godot::Vector2i(v[0], v[1]);
}

godot::Vector3 BinaryReader::read_vector3(const unsigned char float_format) {
  double v[3] = { 0.0, 0.0, 0.0 };
  this->read_float_components(v, 3, float_format);
  if (this->has_error() == true)
    return godot::Vector3();
  return godot::Vector3(v[0], v[1], v[2]);
}

godot::Vector3i BinaryReader::read_vector3i(const unsigned char int_format) {
  int64_t v[3] = { 0, 0, 0 };
  this->read_int_components(v, 3, int_format);
  if (this->has_error() == true)
    return godot::Vector3i();
  return godot::Vector3i(v[0], v[1], v[2]);
}

godot::Vector4 BinaryReader::read_vector4(const unsigned char float_format) {
  double v[4] = { 0.0, 0.0, 0.0, 0.0 };
  this->read_float_components(v, 4, float_format);
  if (this->has_error() == true)
    return godot::Vector4();
  return godot::Vector4(v[0], v[1], v[2], v[3]);
}

godot::Vector4i BinaryReader::read_vector4i(const unsigned char int_format) {
  int64_t v[4] = { 0, 0, 0, 0 };
  this->read_int_components(v, 4, int_format);
  if (this->has_error() == true)
    return godot::Vector4i();
  return godot::Vector4i(v[0], v[1], v[2], v[3]);
}

godot::Rect2 BinaryReader::read_rect2(const unsigned char float_format) {
  double v[4] = { 0.0, 0.0, 0.0, 0.0 };
  this->read_float_components(v, 4, float_format);
  if (this->has_error() == true)
    return godot::Rect2();
  return godot::Rect2(v[0], v[1], v[2], v[3]);
}

godot::Rect2i BinaryReader::read_rect2i(const unsigned char int_format) {
  int64_t v[4] = { 0, 0, 0, 0 };
  this->read_int_components(v, 4, int_format);
  if (this->has_error() == true)
    return godot::Rect2i();
  return godot::Rect2i(v[0], v[1], v[2], v[3]);
}

godot::Basis BinaryReader::read_basis(const unsigned char float_format) {
  double v[9] = { 0.0 };
  this->read_float_components(v, 9, float_format);
  if (this->has_error() == true)
    return godot::Basis();
  return godot::Basis(
    v[0], v[1], v[2],
    v[3], v[4], v[5],
    v[6], v[7], v[8]
  );
}

godot::Transform2D BinaryReader::read_transform2d(const unsigned char float_format) {
  double v[6] = { 0.0 };
  this->read_float_components(v, 6, float_format);
  if (this->has_error() == true)
    return godot::Transform2D();
  return godot::Transform2D(
    v[0], v[1],
    v[2], v[3],
    v[4], v[5]
  );
}

godot::Transform3D BinaryReader::read_transform3d(const unsigned char float_format) {
  double v[12] = { 0.0 };
  this->read_float_components(v, 12, float_format);
  if (this->has_error() == true)
    return godot::Transform3D();
  return godot::Transform3D(
    v[ 0], v[ 1], v[ 2],
    v[ 3], v[ 4], v[ 5],
    v[ 6], v[ 7], v[ 8],
    v[ 9], v[10], v[11]
  );
}

godot::Plane BinaryReader::read_plane(const unsigned char float_format) {
  double v[4] = { 0.0 };
  this->read_float_components(v, 4, float_format);
  if (this->has_error() == true)
    return godot::Plane();
  return godot::Plane(v[0], v[1], v[2], v[3]);
}

godot::Quaternion BinaryReader::read_quaternion(const unsigned char float_format) {
  double v[4] = { 0.0 };
  this->read_float_components(v, 4, float_format);
  if (this->has_error() == true)
    return godot::Quaternion();
  return godot::Quaternion(v[0], v[1], v[2], v[3]);
}

godot::AABB BinaryReader::read_aabb(const unsigned char float_format) {
  double v[6] = { 0.0 };
  this->read_float_components(v, 6, float_format);
  if (this->has_error() == true)
    return godot::AABB();
  return godot::AABB(
    v[0], v[1], v[2],
    v[3], v[4], v[5]
  );
}

godot::Projection BinaryReader::read_projection(const unsigned char float_format) {
  double v[16] = { 0.0 };
  this->read_float_components(v, 16, float_format);
  if (this->has_error() == true)
    return godot::Projection();
  return godot::Projection(
    v[ 0], v[ 1], v[ 2], v[ 3],
    v[ 4], v[ 5], v[ 6], v[ 7],
    v[ 8], v[ 9], v[10], v[11],
    v[12], v[13], v[14], v[15]
  );
}

godot::Color BinaryReader::read_color() {
  double v[4] = { 0.0 };
  this->read_float_components(v, 4, F32);
  if (this->has_error() == true)
    return godot::Color();
  return godot::Color(v[0], v[1], v[2], v[3]);
}

int64_t BinaryReader::read_packed_count(
  const LengthKind length_kind,
  const size_t element_size
) {
  const int64_t count = this->read_length_prefix(length_kind);
  if (this->has_error() == true || count <= 0)
    return count;

  const int64_t remaining = this->get_remaining();
  if (remaining >= 0 && static_cast<uint64_t>(count) * element_size > static_cast<uint64_t>(remaining)) {
    this->set_error(Error::UnexpectedEnd);
    return -1;
  }
  return count;
}

godot::PackedByteArray BinaryReader::read_packed_byte_array(const LengthKind length_kind) {
  const int64_t count = this->read_packed_count(length_kind, 1);
  godot::PackedByteArray out;
  if (count <= 0)
    return out;

  return this->read_bytes(count);
}

godot::PackedInt32Array BinaryReader::read_packed_int32_array(const LengthKind length_kind) {
  const int64_t count = this->read_packed_count(length_kind, sizeof(int32_t));
  godot::PackedInt32Array out;
  if (count <= 0)
    return out;

  if (out.resize(count) != 0) {
    this->set_error(Error::OutOfMemory);
    return godot::PackedInt32Array();
  }

  if (this->read_raw(out.ptrw(), static_cast<size_t>(count) * sizeof(int32_t)) == false) {
    out.clear();
    return out;
  }
  return out;
}

godot::PackedInt64Array BinaryReader::read_packed_int64_array(const LengthKind length_kind) {
  const int64_t count = this->read_packed_count(length_kind, sizeof(int64_t));
  godot::PackedInt64Array out;
  if (count <= 0)
    return out;

  if (out.resize(count) != 0) {
    this->set_error(Error::OutOfMemory);
    return godot::PackedInt64Array();
  }

  if (this->read_raw(out.ptrw(), static_cast<size_t>(count) * sizeof(int64_t)) == false) {
    out.clear();
    return out;
  }
  return out;
}

godot::PackedFloat32Array BinaryReader::read_packed_float32_array(const LengthKind length_kind) {
  const int64_t count = this->read_packed_count(length_kind, sizeof(float));
  godot::PackedFloat32Array out;
  if (count <= 0)
    return out;

  if (out.resize(count) != 0) {
    this->set_error(Error::OutOfMemory);
    return godot::PackedFloat32Array();
  }

  if (this->read_raw(out.ptrw(), static_cast<size_t>(count) * sizeof(float)) == false) {
    out.clear();
    return out;
  }
  return out;
}

godot::PackedFloat64Array BinaryReader::read_packed_float64_array(const LengthKind length_kind) {
  const int64_t count = this->read_packed_count(length_kind, sizeof(double));
  godot::PackedFloat64Array out;
  if (count <= 0)
    return out;

  if (out.resize(count) != 0) {
    this->set_error(Error::OutOfMemory);
    return godot::PackedFloat64Array();
  }

  if (this->read_raw(out.ptrw(), static_cast<size_t>(count) * sizeof(double)) == false) {
    out.clear();
    return out;
  }
  return out;
}

godot::PackedStringArray BinaryReader::read_packed_string_utf8_array(const LengthKind length_kind) {
  size_t prefix_size = 1;
  switch (length_kind) {
    case LengthKind::LENGTH_U8: prefix_size = 1; break;
    case LengthKind::LENGTH_U16: prefix_size = 2; break;
    case LengthKind::LENGTH_U32: prefix_size = 4; break;
    case LengthKind::LENGTH_U64: prefix_size = 8; break;
    default: prefix_size = 1; break;
  }

  const int64_t count = this->read_packed_count(length_kind, prefix_size);
  godot::PackedStringArray out;
  if (count <= 0)
    return out;

  for (int64_t i = 0; i < count; ++i) {
    const godot::String value = this->read_string_utf8(length_kind);
    if (this->has_error() == true) {
      out.clear();
      return out;
    }
    out.append(value);
  }
  return out;
}

godot::PackedVector2Array BinaryReader::read_packed_vector2_array(
  const LengthKind length_kind,
  const unsigned char float_format
) {
  if (this->is_float_valid(0.0, float_format) == false)
    return godot::PackedVector2Array();
  const int64_t count = this->read_packed_count(
    length_kind, sizeof(godot::real_t) * 2
  );
  godot::PackedVector2Array out;
  if (count <= 0)
    return out;
  if (out.resize(count) != 0) {
    this->set_error(Error::OutOfMemory);
    return godot::PackedVector2Array();
  }
  if (this->read_raw(
        reinterpret_cast<uint8_t*>(out.ptrw()),
        static_cast<size_t>(count) * sizeof(godot::real_t) * 2
      ) == false) {
    out.clear();
    return out;
  }
  for (int64_t i = 0; i < count; ++i) {
    if (this->is_float_valid(out[i].x, float_format) == false ||
        this->is_float_valid(out[i].y, float_format) == false) {
      out.clear();
      return out;
    }
  }
  return out;
}

godot::PackedVector3Array BinaryReader::read_packed_vector3_array(
  const LengthKind length_kind,
  const unsigned char float_format
) {
  if (this->is_float_valid(0.0, float_format) == false)
    return godot::PackedVector3Array();
  const int64_t count = this->read_packed_count(
    length_kind, sizeof(godot::real_t) * 3
  );
  godot::PackedVector3Array out;
  if (count <= 0)
    return out;
  if (out.resize(count) != 0) {
    this->set_error(Error::OutOfMemory);
    return godot::PackedVector3Array();
  }
  if (this->read_raw(
        reinterpret_cast<uint8_t*>(out.ptrw()),
        static_cast<size_t>(count) * sizeof(godot::real_t) * 3
      ) == false) {
    out.clear();
    return out;
  }
  for (int64_t i = 0; i < count; ++i) {
    if (this->is_float_valid(out[i].x, float_format) == false ||
        this->is_float_valid(out[i].y, float_format) == false ||
        this->is_float_valid(out[i].z, float_format) == false) {
      out.clear();
      return out;
    }
  }
  return out;
}

godot::PackedVector4Array BinaryReader::read_packed_vector4_array(
  const LengthKind length_kind,
  const unsigned char float_format
) {
  if (this->is_float_valid(0.0, float_format) == false)
    return godot::PackedVector4Array();
  const int64_t count = this->read_packed_count(
    length_kind, sizeof(godot::real_t) * 4
  );
  godot::PackedVector4Array out;
  if (count <= 0)
    return out;
  if (out.resize(count) != 0) {
    this->set_error(Error::OutOfMemory);
    return godot::PackedVector4Array();
  }
  if (this->read_raw(
        reinterpret_cast<uint8_t*>(out.ptrw()),
        static_cast<size_t>(count) * sizeof(godot::real_t) * 4
      ) == false) {
    out.clear();
    return out;
  }
  for (int64_t i = 0; i < count; ++i) {
    if (this->is_float_valid(out[i].x, float_format) == false ||
        this->is_float_valid(out[i].y, float_format) == false ||
        this->is_float_valid(out[i].z, float_format) == false ||
        this->is_float_valid(out[i].w, float_format) == false) {
      out.clear();
      return out;
    }
  }
  return out;
}

godot::PackedColorArray BinaryReader::read_packed_color_array(
  const LengthKind length_kind
) {
  const int64_t count = this->read_packed_count(length_kind, sizeof(float) * 4);
  godot::PackedColorArray out;
  if (count <= 0)
    return out;
  if (out.resize(count) != 0) {
    this->set_error(Error::OutOfMemory);
    return godot::PackedColorArray();
  }
  if (this->read_raw(
        reinterpret_cast<uint8_t*>(out.ptrw()),
        static_cast<size_t>(count) * sizeof(float) * 4
      ) == false) {
    out.clear();
    return out;
  }
  return out;
}

int64_t BinaryReader::read_length_prefix(const LengthKind length_kind) {
  if (this->has_error() == true)
    return 0;

  switch (length_kind) {
    case LengthKind::LENGTH_U8:
      return this->read_u8();
    case LengthKind::LENGTH_U16:
      return this->read_u16();
    case LengthKind::LENGTH_U32:
      return this->read_u32();
    case LengthKind::LENGTH_U64:
      return static_cast<int64_t>(this->read_u64());
    default:
      this->set_error(Error::UnknownLengthKind);
      return 0;
  }
}

godot::String BinaryReader::read_string_utf8(const LengthKind length_kind) {
  const int64_t byte_length = this->read_length_prefix(length_kind);
  if (this->has_error() == true || byte_length <= 0)
    return godot::String();

  const int64_t remaining = this->get_remaining();
  if (remaining >= 0 && byte_length > remaining) {
    this->set_error(Error::UnexpectedEnd);
    return godot::String();
  }

  const godot::PackedByteArray bytes = this->read_bytes(byte_length);
  if (this->has_error() == true || bytes.size() != byte_length)
    return godot::String();

  return godot::String::utf8(reinterpret_cast<const char*>(bytes.ptr()), bytes.size());
}

godot::String BinaryReader::read_string_utf8_null() {
  if (this->has_error() == true)
    return godot::String();

  std::vector<uint8_t> bytes;
  while (true) {
    const int64_t byte = this->read_u8();
    if (this->has_error() == true)
      return godot::String();

    if (byte == 0)
      break;
    bytes.push_back(static_cast<uint8_t>(byte));
  }

  if (bytes.empty())
    return godot::String();
  return godot::String::utf8(
    reinterpret_cast<const char*>(bytes.data()),
    static_cast<int64_t>(bytes.size())
  );
}

godot::Variant BinaryReader::read_variant(
  const LengthKind length_kind,
  const unsigned char int_format,
  const unsigned char float_format
) {
  if (this->has_error() == true)
    return godot::Variant();
  if (is_valid_length_kind(length_kind) == false) {
    this->set_error(Error::UnknownLengthKind);
    return godot::Variant();
  }
  if (int_format > (U64 | INT_NO_TRUNCATE)) {
    this->set_error(Error::UnknownIntFormat);
    return godot::Variant();
  }
  if (float_format > (F64 | FLOAT_ERR_NAN | FLOAT_ERR_INF)) {
    this->set_error(Error::UnknownFloatFormat);
    return godot::Variant();
  }

  const int64_t tag = this->read_u8();
  if (this->has_error() == true)
    return godot::Variant();

  if (tag < static_cast<int64_t>(Type::NIL) ||
      tag > static_cast<int64_t>(Type::PACKED_VECTOR4_ARRAY)) {
    this->set_error(Error::UnsupportedVariantType);
    return godot::Variant();
  }

  return this->read_variant_untagged(
    static_cast<Type>(tag), length_kind, int_format, float_format
  );
}

godot::Array BinaryReader::read_array(
  const LengthKind length_kind,
  const unsigned char int_format,
  const unsigned char float_format
) {
  if (this->has_error() == true)
    return godot::Array();
  if (int_format > (U64 | INT_NO_TRUNCATE)) {
    this->set_error(Error::UnknownIntFormat);
    return godot::Array();
  }
  if (float_format > (F64 | FLOAT_ERR_NAN | FLOAT_ERR_INF)) {
    this->set_error(Error::UnknownFloatFormat);
    return godot::Array();
  }

  const int64_t count = this->read_length_prefix(length_kind);
  if (this->has_error() == true)
    return godot::Array();
  if (count < 0) {
    this->set_error(Error::UnexpectedEnd);
    return godot::Array();
  }

  const int64_t raw_tag = this->read_u8();
  if (this->has_error() == true)
    return godot::Array();

  const uint8_t tag = static_cast<uint8_t>(raw_tag);
  const bool typed = (tag & TYPED_MASK) != 0;
  const bool homogeneous = (tag & HOMOGENEOUS_MASK) != 0;
  const uint8_t type_id = tag & ~(TYPED_MASK | HOMOGENEOUS_MASK);
  const Type type = static_cast<Type>(type_id);

  if ((typed == true || homogeneous == true) && type == Type::ARRAY_UNKNOWN_TYPE) {
    this->set_error(Error::UnsupportedVariantType);
    return godot::Array();
  }

  godot::Array out;
  if (typed == true)
    out.set_typed(type_id, godot::StringName(), godot::Variant());

  if (count == 0)
    return out;

  if (typed == true || homogeneous == true) {
    for (int64_t i = 0; i < count; ++i) {
      const godot::Variant value = this->read_variant_untagged(
        type, length_kind, int_format, float_format
      );
      if (this->has_error() == true) {
        out.clear();
        return out;
      }

      out.append(value);
    }
    return out;
  }

  if (type != Type::ARRAY_UNKNOWN_TYPE) {
    this->set_error(Error::UnsupportedVariantType);
    return godot::Array();
  }

  for (int64_t i = 0; i < count; ++i) {
    const godot::Variant value = this->read_variant(
      length_kind, int_format, float_format
    );
    if (this->has_error() == true) {
      out.clear();
      return out;
    }

    out.append(value);
  }
  return out;
}

godot::Variant BinaryReader::read_object(
  const godot::Ref<ObjectSchema>& schema,
  const godot::Ref<godot::Script>& script
) {
  if (this->has_error() == true)
    return godot::Variant();
  if (schema.is_null() == true) {
    this->set_error(Error::SchemaIsNull);
    return godot::Variant();
  }

  const godot::Ref<godot::Script> target_script =
    script.is_valid() ? script : schema->get_object_script();
  if (target_script.is_null() == true) {
    this->set_error(Error::ScriptIsNull);
    return godot::Variant();
  }
  if (target_script->can_instantiate() == false) {
    this->set_error(Error::ScriptInstantiationFailed);
    return godot::Variant();
  }

  godot::Variant instance = target_script->call("new");
  if (instance.get_type() != godot::Variant::Type::OBJECT) {
    this->set_error(Error::ScriptInstantiationFailed);
    return godot::Variant();
  }

  godot::Object* object = static_cast<godot::Object*>(instance);
  if (object == nullptr) {
    this->set_error(Error::ScriptInstantiationFailed);
    return godot::Variant();
  }

  BinaryBase* binary_base = godot::Object::cast_to<BinaryBase>(object);
  if (binary_base != nullptr)
    binary_base->read(*this);
  else
    schema->read(*this, object);

  return instance;
}

godot::Array BinaryReader::read_objects(
  const godot::Ref<ObjectSchema>& schema,
  const int64_t count,
  const godot::Ref<godot::Script>& script
) {
  godot::Array objects;
  if (this->has_error() == true)
    return objects;
  if (schema.is_null() == true) {
    this->set_error(Error::SchemaIsNull);
    return objects;
  }

  const godot::Ref<godot::Script> target_script =
    script.is_valid() ? script : schema->get_object_script();
  if (target_script.is_null() == true) {
    this->set_error(Error::ScriptIsNull);
    return objects;
  }
  if (count <= 0)
    return objects;

  for (int64_t i = 0; i < count && this->has_error() == false; ++i) {
    const godot::Variant instance = this->read_object(schema, target_script);
    if (instance.get_type() == godot::Variant::Type::OBJECT)
      objects.append(instance);
  }
  return objects;
}

void BinaryReader::read_object_into(
  godot::Object* object,
  const godot::Ref<ObjectSchema>& schema
) {
  if (this->has_error() == true)
    return;
  if (schema.is_null() == true) {
    this->set_error(Error::SchemaIsNull);
    return;
  }
  if (object == nullptr) {
    this->set_error(Error::ObjectIsNull);
    return;
  }

  BinaryBase* binary_base = godot::Object::cast_to<BinaryBase>(object);
  if (binary_base != nullptr)
    binary_base->read(*this);
  else
    schema->read(*this, object);
}

void BinaryReader::read_objects_into(
  const godot::Array& objects,
  const godot::Ref<ObjectSchema>& schema
) {
  if (this->has_error() == true)
    return;
  if (schema.is_null() == true) {
    this->set_error(Error::SchemaIsNull);
    return;
  }

  for (int64_t i = 0; i < objects.size() && this->has_error() == false; ++i) {
    const godot::Variant& value = objects[i];
    if (value.get_type() != godot::Variant::Type::OBJECT) {
      this->set_error(Error::ObjectIsNull);
      return;
    }

    godot::Object* object = static_cast<godot::Object*>(value);
    if (object == nullptr) {
      this->set_error(Error::ObjectIsNull);
      return;
    }

    BinaryBase* binary_base = godot::Object::cast_to<BinaryBase>(object);
    if (binary_base != nullptr)
      binary_base->read(*this);
    else
      schema->read(*this, object);
  }
}

void BinaryReader::_bind_methods() {
  using godot::ClassDB;
  using godot::D_METHOD;

  const godot::StringName _class = get_class_static();

  binot::bind_endian_enum(_class);
  binot::bind_length_kind_enum(_class);

  ClassDB::bind_integer_constant(
    _class, "Error", "NONE", static_cast<int64_t>(Error::None)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "UNEXPECTED_END",
    static_cast<int64_t>(Error::UnexpectedEnd)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "SOURCE_INVALID",
    static_cast<int64_t>(Error::SourceInvalid)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "SOURCE_READ_FAILED",
    static_cast<int64_t>(Error::SourceReadFailed)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "INVALID_BUFFER_SIZE",
    static_cast<int64_t>(Error::InvalidBufferSize)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "INVALID_ENDIAN",
    static_cast<int64_t>(Error::InvalidEndian)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "UNKNOWN_LENGTH_KIND",
    static_cast<int64_t>(Error::UnknownLengthKind)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "UNKNOWN_INT_FORMAT",
    static_cast<int64_t>(Error::UnknownIntFormat)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "UNKNOWN_FLOAT_FORMAT",
    static_cast<int64_t>(Error::UnknownFloatFormat)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "F32_NAN",
    static_cast<int64_t>(Error::F32IsNaN)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "F32_INF",
    static_cast<int64_t>(Error::F32IsInf)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "F64_NAN",
    static_cast<int64_t>(Error::F64IsNaN)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "F64_INF",
    static_cast<int64_t>(Error::F64IsInf)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "OUT_OF_RANGE_I8",
    static_cast<int64_t>(Error::OutOfRangeI8)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "OUT_OF_RANGE_U8",
    static_cast<int64_t>(Error::OutOfRangeU8)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "OUT_OF_RANGE_I16",
    static_cast<int64_t>(Error::OutOfRangeI16)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "OUT_OF_RANGE_U16",
    static_cast<int64_t>(Error::OutOfRangeU16)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "OUT_OF_RANGE_I32",
    static_cast<int64_t>(Error::OutOfRangeI32)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "OUT_OF_RANGE_U32",
    static_cast<int64_t>(Error::OutOfRangeU32)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "OUT_OF_RANGE",
    static_cast<int64_t>(Error::OutOfRange)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "OUT_OF_MEMORY",
    static_cast<int64_t>(Error::OutOfMemory)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "UNSUPPORTED_VARIANT_TYPE",
    static_cast<int64_t>(Error::UnsupportedVariantType)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "SCHEMA_IS_NULL",
    static_cast<int64_t>(Error::SchemaIsNull)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "SCHEMA_UNKNOWN_FIELD_KIND",
    static_cast<int64_t>(Error::SchemaUnknownFieldKind)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "SCRIPT_IS_NULL",
    static_cast<int64_t>(Error::ScriptIsNull)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "SCRIPT_INSTANTIATION_FAILED",
    static_cast<int64_t>(Error::ScriptInstantiationFailed)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "OBJECT_IS_NULL",
    static_cast<int64_t>(Error::ObjectIsNull)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "UNKNOWN", static_cast<int64_t>(Error::Unknown)
  );

  ClassDB::bind_static_method(
    _class,
    D_METHOD("create_with_source", "buffer_size", "endian", "source"),
    &BinaryReader::create_with_source_bound
  );
  ClassDB::bind_static_method(
    _class,
    D_METHOD("create_to_memory", "data", "buffer_size", "endian"),
    &BinaryReader::create_to_memory_bound,
    static_cast<int64_t>(0),
    static_cast<int64_t>(Endian::Little)
  );
  ClassDB::bind_static_method(
    _class,
    D_METHOD("create_to_file", "path", "buffer_size", "endian"),
    &BinaryReader::create_to_file_bound,
    static_cast<int64_t>(8 * 1024 * 1024),
    static_cast<int64_t>(Endian::Little)
  );
  ClassDB::bind_static_method(
    _class,
    D_METHOD("create", "file_access", "buffer_size", "endian"),
    &BinaryReader::create_from_access_bound,
    static_cast<int64_t>(8 * 1024 * 1024),
    static_cast<int64_t>(Endian::Little)
  );
  ClassDB::bind_static_method(
    _class,
    D_METHOD("create_to_access", "file_access", "buffer_size", "endian"),
    &BinaryReader::create_from_access_bound,
    static_cast<int64_t>(8 * 1024 * 1024),
    static_cast<int64_t>(Endian::Little)
  );

  ClassDB::bind_method(
    D_METHOD("set_source", "source"), &BinaryReader::set_source
  );
  ClassDB::bind_method(D_METHOD("get_source"), &BinaryReader::get_source);
  ClassDB::bind_method(D_METHOD("close"), &BinaryReader::close);

  ClassDB::bind_method(
    D_METHOD("get_buffer_size"), &BinaryReader::get_buffer_size
  );
  ClassDB::bind_method(D_METHOD("has_error"), &BinaryReader::has_error);
  ClassDB::bind_method(D_METHOD("get_error"), &BinaryReader::get_error_bound);
  ClassDB::bind_method(D_METHOD("get_endian"), &BinaryReader::get_endian_bound);
  ClassDB::bind_method(D_METHOD("get_position"), &BinaryReader::get_position);
  ClassDB::bind_method(
    D_METHOD("get_remaining"), &BinaryReader::get_remaining
  );
  ClassDB::bind_method(D_METHOD("is_eof"), &BinaryReader::is_eof);

  ClassDB::bind_method(
    D_METHOD("seek", "position"), &BinaryReader::seek
  );
  ClassDB::bind_method(
    D_METHOD("skip", "byte_count"), &BinaryReader::skip
  );
  ClassDB::bind_method(
    D_METHOD("read_bytes", "byte_count"), &BinaryReader::read_bytes
  );

  ClassDB::bind_method(D_METHOD("read_i8"), &BinaryReader::read_i8);
  ClassDB::bind_method(D_METHOD("read_u8"), &BinaryReader::read_u8);
  ClassDB::bind_method(D_METHOD("read_i16"), &BinaryReader::read_i16);
  ClassDB::bind_method(D_METHOD("read_u16"), &BinaryReader::read_u16);
  ClassDB::bind_method(D_METHOD("read_i32"), &BinaryReader::read_i32);
  ClassDB::bind_method(D_METHOD("read_u32"), &BinaryReader::read_u32);
  ClassDB::bind_method(D_METHOD("read_i64"), &BinaryReader::read_i64);
  ClassDB::bind_method(D_METHOD("read_u64"), &BinaryReader::read_u64);
  ClassDB::bind_method(D_METHOD("read_bool"), &BinaryReader::read_bool);

  ClassDB::bind_method(D_METHOD("read_f32"), &BinaryReader::read_f32);
  ClassDB::bind_method(D_METHOD("read_f64"), &BinaryReader::read_f64);

  ClassDB::bind_method(
    D_METHOD("read_int", "int_format"),
    &BinaryReader::read_int,
    static_cast<int64_t>(DEFAULT_INT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_float", "float_format"),
    &BinaryReader::read_float,
    static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );

  ClassDB::bind_method(
    D_METHOD("read_vector2", "float_format"),
    &BinaryReader::read_vector2, static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_vector3", "float_format"),
    &BinaryReader::read_vector3, static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_vector4", "float_format"),
    &BinaryReader::read_vector4, static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_vector2i", "int_format"),
    &BinaryReader::read_vector2i, static_cast<int64_t>(DEFAULT_INT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_vector3i", "int_format"),
    &BinaryReader::read_vector3i, static_cast<int64_t>(DEFAULT_INT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_vector4i", "int_format"),
    &BinaryReader::read_vector4i, static_cast<int64_t>(DEFAULT_INT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_rect2", "float_format"),
    &BinaryReader::read_rect2, static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_rect2i", "int_format"),
    &BinaryReader::read_rect2i, static_cast<int64_t>(DEFAULT_INT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_basis", "float_format"),
    &BinaryReader::read_basis, static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_transform2d", "float_format"),
    &BinaryReader::read_transform2d, static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_transform3d", "float_format"),
    &BinaryReader::read_transform3d, static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_plane", "float_format"),
    &BinaryReader::read_plane, static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_quaternion", "float_format"),
    &BinaryReader::read_quaternion, static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_aabb", "float_format"),
    &BinaryReader::read_aabb, static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_projection", "float_format"),
    &BinaryReader::read_projection, static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );
  ClassDB::bind_method(D_METHOD("read_color"), &BinaryReader::read_color);

  ClassDB::bind_method(
    D_METHOD("read_string_utf8", "length_kind"),
    &BinaryReader::read_string_utf8_bound,
    static_cast<int64_t>(DEFAULT_LENGTH_KIND)
  );
  ClassDB::bind_method(
    D_METHOD("read_string_utf8_null"),
    &BinaryReader::read_string_utf8_null
  );

  ClassDB::bind_method(
    D_METHOD("read_variant", "length_kind", "int_format", "float_format"),
    &BinaryReader::read_variant_bound,
    static_cast<int64_t>(DEFAULT_LENGTH_KIND),
    static_cast<int64_t>(DEFAULT_INT_FORMAT),
    static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );

  ClassDB::bind_method(
    D_METHOD("read_array", "length_kind", "int_format", "float_format"),
    &BinaryReader::read_array_bound,
    static_cast<int64_t>(DEFAULT_LENGTH_KIND),
    static_cast<int64_t>(DEFAULT_INT_FORMAT),
    static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD(
      "read_variant_untagged", "type", "length_kind",
      "int_format", "float_format"
    ),
    &BinaryReader::read_variant_untagged_bound,
    static_cast<int64_t>(DEFAULT_LENGTH_KIND),
    static_cast<int64_t>(DEFAULT_INT_FORMAT),
    static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );

  ClassDB::bind_method(
    D_METHOD("read_packed_byte_array", "length_kind"),
    &BinaryReader::read_packed_byte_array_bound,
    static_cast<int64_t>(DEFAULT_LENGTH_KIND)
  );
  ClassDB::bind_method(
    D_METHOD("read_packed_int32_array", "length_kind"),
    &BinaryReader::read_packed_int32_array_bound,
    static_cast<int64_t>(DEFAULT_LENGTH_KIND)
  );
  ClassDB::bind_method(
    D_METHOD("read_packed_int64_array", "length_kind"),
    &BinaryReader::read_packed_int64_array_bound,
    static_cast<int64_t>(DEFAULT_LENGTH_KIND)
  );
  ClassDB::bind_method(
    D_METHOD("read_packed_float32_array", "length_kind"),
    &BinaryReader::read_packed_float32_array_bound,
    static_cast<int64_t>(DEFAULT_LENGTH_KIND)
  );
  ClassDB::bind_method(
    D_METHOD("read_packed_float64_array", "length_kind"),
    &BinaryReader::read_packed_float64_array_bound,
    static_cast<int64_t>(DEFAULT_LENGTH_KIND)
  );
  ClassDB::bind_method(
    D_METHOD("read_packed_string_utf8_array", "length_kind"),
    &BinaryReader::read_packed_string_utf8_array_bound,
    static_cast<int64_t>(DEFAULT_LENGTH_KIND)
  );
  ClassDB::bind_method(
    D_METHOD("read_packed_vector2_array", "length_kind", "float_format"),
    &BinaryReader::read_packed_vector2_array_bound,
    static_cast<int64_t>(DEFAULT_LENGTH_KIND),
    static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_packed_vector3_array", "length_kind", "float_format"),
    &BinaryReader::read_packed_vector3_array_bound,
    static_cast<int64_t>(DEFAULT_LENGTH_KIND),
    static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_packed_vector4_array", "length_kind", "float_format"),
    &BinaryReader::read_packed_vector4_array_bound,
    static_cast<int64_t>(DEFAULT_LENGTH_KIND),
    static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
  );
  ClassDB::bind_method(
    D_METHOD("read_packed_color_array", "length_kind"),
    &BinaryReader::read_packed_color_array_bound,
    static_cast<int64_t>(DEFAULT_LENGTH_KIND)
  );

  ClassDB::bind_method(
    D_METHOD("read_object", "schema", "script"),
    &BinaryReader::read_object,
    godot::Ref<godot::Script>()
  );
  ClassDB::bind_method(
    D_METHOD("read_objects", "schema", "count", "script"),
    &BinaryReader::read_objects,
    godot::Ref<godot::Script>()
  );
  ClassDB::bind_method(
    D_METHOD("read_object_into", "object", "schema"),
    &BinaryReader::read_object_into
  );
  ClassDB::bind_method(
    D_METHOD("read_objects_into", "objects", "schema"),
    &BinaryReader::read_objects_into
  );
}
