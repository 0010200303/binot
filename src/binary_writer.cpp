#include "binary_writer.hpp"

#include <cmath>

#include <godot_cpp/core/class_db.hpp>

#include "bridges/enum_bindings.hpp"
#include "schema/binary_base.hpp"

using namespace binot;

BinaryWriter::BinaryWriter(
  const size_t _buffer_size,
  const Endian _endian,
  const godot::Ref<Sink> _sink
) : buffer_size(_buffer_size),
    endian(_endian),
    sink(_sink.is_valid() ? _sink : godot::Ref<Sink>(MemorySink::create())),
    swap_bytes(
      ((_endian == Endian::Little) ||
       (_endian == Endian::Native && binot::host_is_little())) !=
        binot::host_is_little()
    ) {
  // explicitly unuseable sink marks the writer as failed
  if (_sink.is_valid() && _sink->is_valid() == false)
    this->set_error(Error::SinkInvalid);
}

godot::Ref<BinaryWriter> BinaryWriter::make_failed(
  const Error _error,
  const Endian _endian
) {
  godot::Ref<BinaryWriter> writer(memnew(BinaryWriter(0, _endian)));
  writer->error = _error;
  return writer;
}

godot::Ref<BinaryWriter> BinaryWriter::create(
  const size_t buffer_size,
  const Endian endian,
  const godot::Ref<Sink> sink
) {
  return godot::Ref<BinaryWriter>(
    memnew(BinaryWriter(buffer_size, endian, sink))
  );
}

godot::Ref<BinaryWriter> BinaryWriter::create(
  const size_t buffer_size,
  const Endian endian,
  const godot::Ref<godot::FileAccess> file
) {
  return create(
    buffer_size,
    endian,
    godot::Ref<Sink>(FileAccessSink::create(file))
  );
}

godot::Ref<BinaryWriter> BinaryWriter::create_to_access(
  const godot::Ref<godot::FileAccess> file,
  const size_t buffer_size,
  const Endian endian
) {
  return create(buffer_size, endian, file);
}

godot::Ref<BinaryWriter> BinaryWriter::create_to_memory(
  const size_t buffer_size,
  const Endian endian
) {
  return create(buffer_size, endian, godot::Ref<Sink>(MemorySink::create()));
}

godot::Ref<BinaryWriter> BinaryWriter::create_to_file(
  const godot::String& path,
  const size_t buffer_size,
  const Endian endian,
  const bool append
) {
  godot::Ref<godot::FileAccess> file;

  if (append == true) {
    file = godot::FileAccess::open(path, godot::FileAccess::READ_WRITE);
    if (file.is_valid())
      file->seek_end();
    else
      file = godot::FileAccess::open(path, godot::FileAccess::WRITE);
  }
  else {
    file = godot::FileAccess::open(path, godot::FileAccess::WRITE);
  }

  if (file.is_null())
    return make_failed(Error::SinkInvalid, endian);

  return create(buffer_size, endian, file);
}

void BinaryWriter::set_sink(const godot::Ref<Sink> sink) {
  if (sink == this->sink)
    return;

  // validate target before touching current sink or its pending bytes
  if (sink.is_valid() && sink->is_valid() == false) {
    this->set_error(Error::SinkInvalid);
    return;
  }

  // flush current sink first, if failed swap is aborted so pending bytes
  // never silently move to different sink
  if (this->flush_internal() == false)
    return;

  this->sink = sink.is_valid() ? sink : godot::Ref<Sink>(MemorySink::create());

  if (this->sink->is_valid() == false)
    this->error = Error::SinkInvalid;
}

bool BinaryWriter::flush_internal() {
  if (this->pending == 0)
    return true;

  if (this->sink.is_null()) {
    this->set_error(Error::SinkWriteFailed);
    return false;
  }

  if (this->sink->write(this->buffer.data(), this->pending) == false) {
    this->set_error(Error::SinkWriteFailed);
    return false;
  }

  this->written += this->pending;
  this->pending = 0;
  return true;
}

void BinaryWriter::flush() {
  (void)this->flush_internal();
}

void BinaryWriter::close() {
  (void)this->flush_internal();

  if (this->sink.is_valid() == false)
    return;

  // give the sink a chance to flush its own backend (FileAccess, peer, ...)
  if (this->sink->flush() == false)
    this->set_error(Error::SinkWriteFailed);

  this->sink->close();
}

void BinaryWriter::append(const void* data, const size_t size) {
  if (this->has_error() == true || size == 0)
    return;

  // larger than whole -> flush and write data immediately
  if (size > this->buffer_size) {
    if (this->flush_internal() == false)
      return;

    if (this->sink.is_null() ||
        this->sink->write(static_cast<const uint8_t*>(data), size) == false) {
      this->set_error(Error::SinkWriteFailed);
      return;
    }

    this->written += size;
    return;
  }

  if (this->pending + size > this->buffer_size) {
    if (this->flush_internal() == false)
      return;
  }

  this->ensure_buffer_capacity(this->pending + size);
  std::memcpy(buffer.data() + this->pending, data, size);
  this->pending += size;
}

void BinaryWriter::ensure_buffer_capacity(const size_t required) {
  if (required <= this->buffer.size())
    return;

  size_t target = this->buffer.size() == 0 ? 256 : this->buffer.size();
  while (target < required) {
    if (target > std::numeric_limits<size_t>::max() / 2) {
      target = required;
      break;
    }
    target *= 2;
  }

  if (target > this->buffer_size)
    target = this->buffer_size;

  this->buffer.resize(target);
}

void BinaryWriter::write_length_prefix(const size_t byte_length, const LengthKind length_kind) {
  if (length_kind == LengthKind::LENGTH_U64) {
    this->write_int(static_cast<uint64_t>(byte_length), U64);
  }
  else {
    const int64_t length = static_cast<int64_t>(byte_length);
    switch (length_kind) {
      case LengthKind::LENGTH_U8:
        this->write_int(length, U8 | INT_NO_TRUNCATE);
        break;
      case LengthKind::LENGTH_U16:
        this->write_int(length, U16 | INT_NO_TRUNCATE);
        break;
      case LengthKind::LENGTH_U32:
        this->write_int(length, U32 | INT_NO_TRUNCATE);
        break;
      case LengthKind::LENGTH_U64:
        // handled above
        break;
      default:
        this->set_error(Error::UnknownLengthKind);
        break;
    }
  }
}

void BinaryWriter::write_string_utf8(const godot::String& value, const LengthKind length_kind) {
  const godot::CharString utf8 = value.utf8();
  const size_t byte_length = static_cast<size_t>(utf8.length());

  this->write_length_prefix(byte_length, length_kind);
  if (this->has_error() == true)
    return;
  
  this->append(utf8.get_data(), byte_length);
}

void BinaryWriter::write_string_utf8_null(const godot::String& value) {
  const godot::CharString utf8 = value.utf8();
  const size_t byte_length = static_cast<size_t>(utf8.length());
  
  this->append(utf8.get_data(), byte_length);
  this->write_int(0x00, U8 | INT_NO_TRUNCATE);
}

void BinaryWriter::write_float(
  const double value,
  const unsigned char format
) {
  if (this->is_float_valid(value, format) == false)
    return;

  if ((format & F64) != 0)
    this->raw(value);
  else
    this->raw(static_cast<float>(value));
}

void BinaryWriter::write_int(
  const int64_t value,
  const unsigned char format
) {
  if (this->is_int_valid(value, format) == false)
    return;

  // get first 3 flags (type flags)
  switch (format & 7) {
    case I8:
      this->raw(static_cast<int8_t>(value));
      break;
    case U8:
      this->raw(static_cast<uint8_t>(value));
      break;
    case I16:
      this->raw(static_cast<int16_t>(value));
      break;
    case U16:
      this->raw(static_cast<uint16_t>(value));
      break;
    case I32:
      this->raw(static_cast<int32_t>(value));
      break;
    case U32:
      this->raw(static_cast<uint32_t>(value));
      break;
    case I64:
      this->raw(static_cast<int64_t>(value));
      break;
    case U64:
      this->raw(static_cast<uint64_t>(value));
      break;
  }
}

// TODO: isn't this the same as raw?
namespace {
  template<typename T>
  inline void encode_wire(uint8_t* out, T value, const bool swap) {
    using U = typename binot::wire_uint<T>::type;
    U bits;
    std::memcpy(&bits, &value, sizeof(T));

    if (swap == true)
      bits = binot::bswap(bits);
    std::memcpy(out, &bits, sizeof(T));
  }
} // namespace

inline bool BinaryWriter::is_float_valid(const double value, const unsigned char format) {
  if (format > (F64 | FLOAT_ERR_NAN | FLOAT_ERR_INF)) {
    this->set_error(Error::UnknownFloatFormat);
    return false;
  }

  // validate the value that will actually be encoded
  const double checked_value = (format & F64)
    ? value
    : static_cast<double>(static_cast<float>(value));

  if ((format & FLOAT_ERR_NAN) && std::isnan(checked_value)) {
    if (format & F64)
      this->set_error(Error::F64IsNaN);
    else
      this->set_error(Error::F32IsNaN);
    return false;
  }
  if ((format & FLOAT_ERR_INF) && std::isinf(checked_value)) {
    if (format & F64)
      this->set_error(Error::F64IsInf);
    else
      this->set_error(Error::F32IsInf);
    return false;
  }
  return true;
}

inline bool BinaryWriter::is_int_valid(const int64_t value, const unsigned char format) {
  if (format > (U64 | INT_NO_TRUNCATE)) {
    this->set_error(Error::UnknownIntFormat);
    return false;
  }

  if ((format & INT_NO_TRUNCATE) == 0)
    return true;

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

void BinaryWriter::write_float_components(
  const double* values,
  const unsigned char count,
  const unsigned char format
) {
  for (unsigned char i = 0; i < count; ++i)
    this->is_float_valid(values[i], format);

  if (this->has_error() == true)
    return;

  const size_t component_size = (format & F64) != 0 ? sizeof(double) : sizeof(float);
  const size_t total_size = component_size * count;

  // if fits without flushing
  if (this->pending <= this->buffer_size && total_size <= this->buffer_size - this->pending) {
    // 4 = max component count
    uint8_t encoded[4 * sizeof(double)];
    for (unsigned char i = 0; i < count; ++i) {
      const double value = values[i];
      uint8_t* out_ptr = encoded + i * component_size;

      if ((format & F64) != 0)
        encode_wire<double>(out_ptr, static_cast<double>(value), this->swap_bytes);
      else
        encode_wire<float>(out_ptr, static_cast<float>(value), this->swap_bytes);
    }
    this->append(encoded, total_size);
    return;
  }

  // TODO: check if this fallback is even needed!
  for (unsigned char i = 0; i < count; ++i) {
    this->write_float(values[i], format);
    if (this->has_error() == true)
      return;
  }
}

void BinaryWriter::write_int_components(
  const int64_t* values,
  const unsigned char count,
  const unsigned char format
) {
  if ((format & INT_NO_TRUNCATE) != 0)
    for (unsigned char i = 0; i < count; ++i)
      this->is_int_valid(values[i], format);

  size_t component_size = 0;
  // get first 3 flags (type flags)
  switch (format & 7) {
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
    default:
      this->set_error(Error::UnknownIntFormat);
      break;
  }

  if (this->has_error() == true)
    return;

  const size_t total_size = component_size * count;

  // if fits without flushing
  if (this->pending <= this->buffer_size && total_size <= this->buffer_size - this->pending) {
    // 4 = max component count
    uint8_t encoded[4 * sizeof(int64_t)];
    for (unsigned char i = 0; i < count; ++i) {
      const int64_t value = values[i];
      uint8_t* out_ptr = encoded + i * component_size;

      // get first 3 flags (type flags)
      switch (format & 7) {
        case I8:
          encode_wire<int8_t>(out_ptr, static_cast<int8_t>(value), this->swap_bytes);
          break;
        case U8:
          encode_wire<uint8_t>(out_ptr, static_cast<uint8_t>(value), this->swap_bytes);
          break;
        case I16:
          encode_wire<int16_t>(out_ptr, static_cast<int16_t>(value), this->swap_bytes);
          break;
        case U16:
          encode_wire<uint16_t>(out_ptr, static_cast<uint16_t>(value), this->swap_bytes);
          break;
        case I32:
          encode_wire<int32_t>(out_ptr, static_cast<int32_t>(value), this->swap_bytes);
          break;
        case U32:
          encode_wire<uint32_t>(out_ptr, static_cast<uint32_t>(value), this->swap_bytes);
          break;
        case I64:
          encode_wire<int64_t>(out_ptr, static_cast<int64_t>(value), this->swap_bytes);
          break;
        case U64:
          encode_wire<uint64_t>(out_ptr, static_cast<uint64_t>(value), this->swap_bytes);
          break;
      }
    }
    this->append(encoded, total_size);
    return;
  }

  // TODO: check if this fallback is even needed!
  for (unsigned char i = 0; i < count; ++i) {
    this->write_int(values[i], format);
    if (this->has_error() == true)
      return;
  }
}

void BinaryWriter::write_vector2(
  const godot::Vector2& value,
  const unsigned char float_format
) {
  const double values[2] = { value.x, value.y };
  this->write_float_components(values, 2, float_format);
}

void BinaryWriter::write_vector2i(
  const godot::Vector2i& value,
  const unsigned char int_format
) {
  const int64_t values[2] = { value.x, value.y };
  this->write_int_components(values, 2, int_format);
}

void BinaryWriter::write_vector3(
  const godot::Vector3& value,
  const unsigned char float_format
) {
  const double values[3] = { value.x, value.y, value.z };
  this->write_float_components(values, 3, float_format);
}

void BinaryWriter::write_vector3i(
  const godot::Vector3i& value,
  const unsigned char int_format
) {
  const int64_t values[3] = { value.x, value.y, value.z };
  this->write_int_components(values, 3, int_format);
}

void BinaryWriter::write_vector4(
  const godot::Vector4& value,
  const unsigned char float_format
) {
  const double values[4] = { value.x, value.y, value.z, value.w };
  this->write_float_components(values, 4, float_format);
}

void BinaryWriter::write_vector4i(
  const godot::Vector4i& value,
  const unsigned char int_format
) {
  const int64_t values[4] = { value.x, value.y, value.z, value.w };
  this->write_int_components(values, 4, int_format);
}

void BinaryWriter::write_rect2(
  const godot::Rect2& value,
  const unsigned char float_format
) {
  const double values[4] = { value.position.x, value.position.y, value.size.width, value.size.height };
  this->write_float_components(values, 4, float_format);
}

void BinaryWriter::write_rect2i(
  const godot::Rect2i& value,
  const unsigned char int_format
) {
  const int64_t values[4] = { value.position.x, value.position.y, value.size.width, value.size.height };
  this->write_int_components(values, 4, int_format);
}

void BinaryWriter::write_basis(
  const godot::Basis& value,
  const unsigned char float_format
) {
  this->write_vector3(value.rows[0], float_format);
  this->write_vector3(value.rows[1], float_format);
  this->write_vector3(value.rows[2], float_format);
}

void BinaryWriter::write_transform2d(
  const godot::Transform2D& value,
  const unsigned char float_format
) {
  this->write_vector2(value.columns[0], float_format);
  this->write_vector2(value.columns[1], float_format);
  this->write_vector2(value.columns[2], float_format);
}

void BinaryWriter::write_transform3d(
  const godot::Transform3D& value,
  const unsigned char float_format
) {
  this->write_basis(value.basis, float_format);
  this->write_vector3(value.origin, float_format);
}

void BinaryWriter::write_plane(
  const godot::Plane& value,
  const unsigned char float_format
) {
  this->write_vector3(value.normal, float_format);
  this->write_float(value.d, float_format);
}

void BinaryWriter::write_quaternion(
  const godot::Quaternion& value,
  const unsigned char float_format
) {
  const double values[4] = { value.x, value.y, value.z, value.w };
  this->write_float_components(values, 4, float_format);
}

void BinaryWriter::write_aabb(
  const godot::AABB& value,
  const unsigned char float_format
) {
  this->write_vector3(value.position, float_format);
  this->write_vector3(value.size, float_format);
}

void BinaryWriter::write_projection(
  const godot::Projection& value,
  const unsigned char float_format
) {
  this->write_vector4(value.columns[0], float_format);
  this->write_vector4(value.columns[1], float_format);
  this->write_vector4(value.columns[2], float_format);
  this->write_vector4(value.columns[3], float_format);
}

void BinaryWriter::write_color(const godot::Color& value) {
  const double values[4] = { value.r, value.g, value.b, value.a };
  this->write_float_components(values, 4, F32);
}

void BinaryWriter::write_packed_byte_array(
  const godot::PackedByteArray& arr,
  const LengthKind length_kind
) {
  const size_t count = static_cast<size_t>(arr.size());
  this->write_length_prefix(count, length_kind);

  this->append(arr.ptr(), count);
}

void BinaryWriter::write_packed_int32_array(
  const godot::PackedInt32Array& arr,
  const LengthKind length_kind
) {
  const size_t count = static_cast<size_t>(arr.size());
  this->write_length_prefix(count, length_kind);

  this->append(arr.ptr(), count * sizeof(int32_t));
}

void BinaryWriter::write_packed_int64_array(
  const godot::PackedInt64Array& arr,
  const LengthKind length_kind
) {
  const size_t count = static_cast<size_t>(arr.size());
  this->write_length_prefix(count, length_kind);

  this->append(arr.ptr(), count * sizeof(int64_t));
}

void BinaryWriter::write_packed_float32_array(
  const godot::PackedFloat32Array& arr,
  const LengthKind length_kind
) {
  const size_t count = static_cast<size_t>(arr.size());
  this->write_length_prefix(count, length_kind);

  this->append(arr.ptr(), count * sizeof(float));
}

void BinaryWriter::write_packed_float64_array(
  const godot::PackedFloat64Array& arr,
  const LengthKind length_kind
) {
  const size_t count = static_cast<size_t>(arr.size());
  this->write_length_prefix(count, length_kind);

  this->append(arr.ptr(), count * sizeof(double));
}

void BinaryWriter::write_packed_string_utf8_array(
  const godot::PackedStringArray& arr,
  const LengthKind length_kind
) {
  const size_t count = static_cast<size_t>(arr.size());
  this->write_length_prefix(count, length_kind);

  for (size_t i = 0; i < count && this->has_error() == false; ++i)
    this->write_string_utf8(arr[i], length_kind);
}

void BinaryWriter::write_packed_vector2_array(
  const godot::PackedVector2Array& arr,
  const LengthKind length_kind,
  const unsigned char float_format
) {
  if (this->is_float_valid(0.0, float_format) == false)
    return;
  for (int64_t i = 0; i < arr.size(); ++i) {
    if (this->is_float_valid(arr[i].x, float_format) == false ||
        this->is_float_valid(arr[i].y, float_format) == false)
      return;
  }

  const size_t count = static_cast<size_t>(arr.size());
  this->write_length_prefix(count, length_kind);

  this->append(arr.ptr(), count * sizeof(real_t) * 2);
}

void BinaryWriter::write_packed_vector3_array(
  const godot::PackedVector3Array& arr,
  const LengthKind length_kind,
  const unsigned char float_format
) {
  if (this->is_float_valid(0.0, float_format) == false)
    return;
  for (int64_t i = 0; i < arr.size(); ++i) {
    if (this->is_float_valid(arr[i].x, float_format) == false ||
        this->is_float_valid(arr[i].y, float_format) == false ||
        this->is_float_valid(arr[i].z, float_format) == false)
      return;
  }

  const size_t count = static_cast<size_t>(arr.size());
  this->write_length_prefix(count, length_kind);

  this->append(arr.ptr(), count * sizeof(real_t) * 3);
}

void BinaryWriter::write_packed_vector4_array(
  const godot::PackedVector4Array& arr,
  const LengthKind length_kind,
  const unsigned char float_format
) {
  if (this->is_float_valid(0.0, float_format) == false)
    return;
  for (int64_t i = 0; i < arr.size(); ++i) {
    if (this->is_float_valid(arr[i].x, float_format) == false ||
        this->is_float_valid(arr[i].y, float_format) == false ||
        this->is_float_valid(arr[i].z, float_format) == false ||
        this->is_float_valid(arr[i].w, float_format) == false)
      return;
  }

  const size_t count = static_cast<size_t>(arr.size());
  this->write_length_prefix(count, length_kind);

  this->append(arr.ptr(), count * sizeof(real_t) * 4);
}

void BinaryWriter::write_packed_color_array(
  const godot::PackedColorArray& arr,
  const LengthKind length_kind
) {
  const size_t count = static_cast<size_t>(arr.size());
  this->write_length_prefix(count, length_kind);

  this->append(arr.ptr(), count * sizeof(float) * 4);
}

void BinaryWriter::write_variant_untagged(
  const godot::Variant& value,
  const LengthKind length_kind,
  const unsigned char int_format,
  const unsigned char float_format,
  const bool allow_homogeneous
) {
  switch (value.get_type()) {
    case godot::Variant::Type::NIL:
      break;
    case godot::Variant::Type::BOOL:
      this->write_int(value, U8);
      break;
    case godot::Variant::Type::INT:
      this->write_int(value, int_format);
      break;
    case godot::Variant::Type::FLOAT:
      this->write_float(value, float_format);
      break;
    case godot::Variant::Type::STRING:
      this->write_string_utf8(value, length_kind);
      break;
    case godot::Variant::Type::VECTOR2:
      this->write_vector2(value, float_format);
      break;
    case godot::Variant::Type::VECTOR2I:
      this->write_vector2i(value, int_format);
      break;
    case godot::Variant::Type::VECTOR3:
      this->write_vector3(value, float_format);
      break;
    case godot::Variant::Type::VECTOR3I:
      this->write_vector3i(value, int_format);
      break;
    case godot::Variant::Type::VECTOR4:
      this->write_vector4(value, float_format);
      break;
    case godot::Variant::Type::VECTOR4I:
      this->write_vector4i(value, int_format);
      break;
    case godot::Variant::Type::RECT2:
      this->write_rect2(value, float_format);
      break;
    case godot::Variant::Type::RECT2I:
      this->write_rect2i(value, int_format);
      break;
    case godot::Variant::Type::BASIS:
      this->write_basis(value, float_format);
      break;
    case godot::Variant::Type::TRANSFORM2D:
      this->write_transform2d(value, float_format);
      break;
    case godot::Variant::Type::TRANSFORM3D:
      this->write_transform3d(value, float_format);
      break;
    case godot::Variant::Type::PLANE:
      this->write_plane(value, float_format);
      break;
    case godot::Variant::Type::QUATERNION:
      this->write_quaternion(value, float_format);
      break;
    case godot::Variant::Type::AABB:
      this->write_aabb(value, float_format);
      break;
    case godot::Variant::Type::PROJECTION:
      this->write_projection(value, float_format);
      break;

    case godot::Variant::Type::COLOR:
      this->write_color(value);
      break;
    case godot::Variant::Type::ARRAY:
      this->write_array(value, length_kind, int_format, float_format, allow_homogeneous);
      break;

    case godot::Variant::Type::PACKED_BYTE_ARRAY:
      this->write_packed_byte_array(value, length_kind);
      break;
    case godot::Variant::Type::PACKED_INT32_ARRAY:
      this->write_packed_int32_array(value, length_kind);
      break;
    case godot::Variant::Type::PACKED_INT64_ARRAY:
      this->write_packed_int64_array(value, length_kind);
      break;
    case godot::Variant::Type::PACKED_FLOAT32_ARRAY:
      this->write_packed_float32_array(value, length_kind);
      break;
    case godot::Variant::Type::PACKED_FLOAT64_ARRAY:
      this->write_packed_float64_array(value, length_kind);
      break;
    case godot::Variant::Type::PACKED_STRING_ARRAY:
      this->write_packed_string_utf8_array(value, length_kind);
      break;
    case godot::Variant::Type::PACKED_VECTOR2_ARRAY:
      this->write_packed_vector2_array(value, length_kind, float_format);
      break;
    case godot::Variant::Type::PACKED_VECTOR3_ARRAY:
      this->write_packed_vector3_array(value, length_kind, float_format);
      break;
    case godot::Variant::Type::PACKED_VECTOR4_ARRAY:
      this->write_packed_vector4_array(value, length_kind, float_format);
      break;
    case godot::Variant::Type::PACKED_COLOR_ARRAY:
      this->write_packed_color_array(value, length_kind);
      break;
    default:
      this->set_error(Error::UnsupportedVariantType);
      break;
  }
}

void BinaryWriter::write_variant(
  const godot::Variant& value,
  const LengthKind length_kind,
  const unsigned char int_format,
  const unsigned char float_format,
  const bool allow_homogeneous
) {
  if (is_supported_variant_type(static_cast<Type>(value.get_type())) == false) {
    this->set_error(Error::UnsupportedVariantType);
    return;
  }

  this->write_int(value.get_type(), U8);

  this->write_variant_untagged(
    value, length_kind, int_format, float_format, allow_homogeneous
  );
}

void BinaryWriter::write_array(
  const godot::Array& arr,
  const LengthKind length_kind,
  const unsigned char int_format,
  const unsigned char float_format,
  const bool allow_homogeneous
) {
  const size_t count = static_cast<size_t>(arr.size());

  // because this supports typed arrays, empty arrays still need to carry
  // a type tag or a ARRAY_UNKNOWN_TYPE tag for non-typed arrays
  if (count == 0) {
    this->write_length_prefix(count, length_kind);

    if (arr.is_typed() == true)
      this->write_int(arr.get_typed_builtin() | TYPED_MASK, U8);
    else
      this->write_int(static_cast<int64_t>(Type::ARRAY_UNKNOWN_TYPE), U8);

    return;
  }

  // prescan to reject unsupported element types before writing anything
  bool homogeneous = true;
  const godot::Variant::Type first_type = arr[0].get_type();
  for (size_t i = 0; i < count; ++i) {
    const godot::Variant::Type current_type = arr[i].get_type();

    if (is_supported_variant_type(static_cast<Type>(current_type)) == false) {
      this->set_error(Error::UnsupportedVariantType);
      return;
    }

    if (homogeneous == true && current_type != first_type)
      homogeneous = false;
  }

  // if array is typed or homogeneous only write type once
  const bool tag_once = arr.is_typed() == true ||
    (allow_homogeneous == true && homogeneous == true);

  this->write_length_prefix(count, length_kind);
  if (tag_once == true) {
    const int64_t mask = arr.is_typed() == true
      ? TYPED_MASK
      : HOMOGENEOUS_MASK;

    this->write_int(static_cast<int64_t>(first_type) | mask, U8 | INT_NO_TRUNCATE);
  }
  else {
    // flag so reader knows to read per element type tags
    this->write_int(static_cast<int64_t>(Type::ARRAY_UNKNOWN_TYPE), U8 | INT_NO_TRUNCATE);
  }
  if (this->has_error() == true)
    return;

  for (size_t i = 0; i < count && this->has_error() == false; ++i) {
    if (tag_once == true) {
      this->write_variant_untagged(
        arr[i], length_kind, int_format, float_format
      );
    }
    else {
      this->write_variant(
        arr[i], length_kind, int_format, float_format
      );
    }
  }
}

void BinaryWriter::write_object(
  const godot::Object* object,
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

  // check if object extends BinaryBase to use fast path
  const BinaryBase* binary_base = godot::Object::cast_to<BinaryBase>(object);
  if (binary_base != nullptr)
    binary_base->write(*this);
  else
    schema->write(*this, object);
}

void BinaryWriter::write_object_bound(
  const godot::Variant& object,
  const godot::Ref<ObjectSchema>& schema
) {
  if (object.get_type() != godot::Variant::Type::OBJECT) {
    this->write_object(nullptr, schema);
    return;
  }

  const godot::Object* pointer = static_cast<const godot::Object*>(object);
  if (pointer == nullptr) {
    this->write_object(nullptr, schema);
    return;
  }
  this->write_object(pointer, schema);
}

void BinaryWriter::write_objects(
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
    if (value.get_type() == godot::Variant::Type::NIL) {
      this->set_error(Error::ObjectIsNull);
      return;
    }
    if (value.get_type() != godot::Variant::Type::OBJECT) {
      this->set_error(Error::ObjectIsNull);
      return;
    }

    const godot::Object* object = static_cast<godot::Object*>(value);
    if (object == nullptr) {
      this->set_error(Error::ObjectIsNull);
      return;
    }

    const BinaryBase* binary_base = godot::Object::cast_to<BinaryBase>(object);
    if (binary_base != nullptr)
      binary_base->write(*this);
    else
      schema->write(*this, object);
  }
}

void BinaryWriter::_bind_methods() {
  using godot::ClassDB;
  using godot::D_METHOD;

  const godot::StringName _class = get_class_static();

  // enums
  binot::bind_endian_enum(_class);
  binot::bind_length_kind_enum(_class);
  binot::bind_int_format_enum(_class);
  binot::bind_float_format_enum(_class);

  ClassDB::bind_integer_constant(
    _class, "Error", "NONE", static_cast<int64_t>(Error::None)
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
    _class, "Error", "OUT_OF_RANGE", static_cast<int64_t>(Error::OutOfRange)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "F32_NAN", static_cast<int64_t>(Error::F32IsNaN)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "F32_INF", static_cast<int64_t>(Error::F32IsInf)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "F64_NAN", static_cast<int64_t>(Error::F64IsNaN)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "F64_INF", static_cast<int64_t>(Error::F64IsInf)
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
    _class, "Error", "SINK_WRITE_FAILED",
    static_cast<int64_t>(Error::SinkWriteFailed)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "SINK_INVALID",
    static_cast<int64_t>(Error::SinkInvalid)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "INVALID_ENDIAN",
    static_cast<int64_t>(Error::InvalidEndian)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "INVALID_BUFFER_SIZE",
    static_cast<int64_t>(Error::InvalidBufferSize)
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
    _class, "Error", "OBJECT_IS_NULL",
    static_cast<int64_t>(Error::ObjectIsNull)
  );
  ClassDB::bind_integer_constant(
    _class, "Error", "UNKNOWN", static_cast<int64_t>(Error::Unknown)
  );

  // factories
  ClassDB::bind_static_method(
    _class,
    D_METHOD("create", "file_access", "buffer_size", "endian"),
    &BinaryWriter::create_from_access_bound,
    static_cast<int64_t>(8 * 1024 * 1024),
    static_cast<int64_t>(Endian::Little)
  );

  ClassDB::bind_static_method(
    _class,
    D_METHOD("create_to_access", "file_access", "buffer_size", "endian"),
    &BinaryWriter::create_from_access_bound,
    static_cast<int64_t>(8 * 1024 * 1024),
    static_cast<int64_t>(Endian::Little)
  );

  ClassDB::bind_static_method(
    _class,
    D_METHOD("create_with_sink", "buffer_size", "endian", "sink"),
    &BinaryWriter::create_with_sink_bound
  );

  ClassDB::bind_static_method(
    _class,
    D_METHOD("create_to_file", "path", "buffer_size", "endian", "append"),
    &BinaryWriter::create_to_file_bound,
    static_cast<int64_t>(8 * 1024 * 1024),
    static_cast<int64_t>(Endian::Little),
    false
  );

  ClassDB::bind_static_method(
    _class,
    D_METHOD("create_to_memory", "buffer_size", "endian"),
    &BinaryWriter::create_to_memory_bound,
    static_cast<int64_t>(0),
    static_cast<int64_t>(Endian::Little)
  );

  // state getters and setters
  ClassDB::bind_method(D_METHOD("flush"), &BinaryWriter::flush);
  ClassDB::bind_method(D_METHOD("close"), &BinaryWriter::close);

  ClassDB::bind_method(D_METHOD("get_sink"), &BinaryWriter::get_sink);
  ClassDB::bind_method(D_METHOD("set_sink", "sink"), &BinaryWriter::set_sink);

  ClassDB::bind_method(D_METHOD("has_error"), &BinaryWriter::has_error);
  ClassDB::bind_method(D_METHOD("get_error"), &BinaryWriter::get_error_bound);
  ClassDB::bind_method(D_METHOD("get_endian"), &BinaryWriter::get_endian);
  ClassDB::bind_method(D_METHOD("get_buffer_size"), &BinaryWriter::get_buffer_size);
  ClassDB::bind_method(D_METHOD("get_bytes_written"), &BinaryWriter::get_bytes_written);
  ClassDB::bind_method(D_METHOD("get_bytes_pending"), &BinaryWriter::get_bytes_pending);
  ClassDB::bind_method(D_METHOD("get_total_bytes"), &BinaryWriter::get_total_bytes);

  // writing
  ClassDB::bind_method(
    D_METHOD("write_string_utf8", "value", "length_kind"),
    &BinaryWriter::write_string_utf8_bound,
    static_cast<int64_t>(LengthKind::LENGTH_U32)
  );
  ClassDB::bind_method(
    D_METHOD("write_string_utf8_null", "value"),
    &BinaryWriter::write_string_utf8_null
  );

  ClassDB::bind_method(
    D_METHOD("write_int", "value", "int_format"),
    &BinaryWriter::write_int_bound,
    DEFAULT_INT_FORMAT
  );
  ClassDB::bind_method(
    D_METHOD("write_float", "value", "float_format"),
    &BinaryWriter::write_float,
    DEFAULT_FLOAT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_i8", "value", "truncate"), &BinaryWriter::write_i8_bound, true
  );
  ClassDB::bind_method(
    D_METHOD("write_u8", "value", "truncate"), &BinaryWriter::write_u8_bound, true
  );
  ClassDB::bind_method(
    D_METHOD("write_i16", "value", "truncate"), &BinaryWriter::write_i16_bound, true
  );
  ClassDB::bind_method(
    D_METHOD("write_u16", "value", "truncate"), &BinaryWriter::write_u16_bound, true
  );
  ClassDB::bind_method(
    D_METHOD("write_i32", "value", "truncate"), &BinaryWriter::write_i32_bound, true
  );
  ClassDB::bind_method(
    D_METHOD("write_u32", "value", "truncate"), &BinaryWriter::write_u32_bound, true
  );
  ClassDB::bind_method(
    D_METHOD("write_i64", "value", "truncate"), &BinaryWriter::write_i64_bound, true
  );
  ClassDB::bind_method(
    D_METHOD("write_u64", "value", "truncate"), &BinaryWriter::write_u64_bound, true
  );

  ClassDB::bind_method(
    D_METHOD("write_f32", "value"), &BinaryWriter::write_f32_bound
  );
  ClassDB::bind_method(
    D_METHOD("write_f32_inf", "value"), &BinaryWriter::write_f32_inf_bound
  );
  ClassDB::bind_method(
    D_METHOD("write_f32_nan", "value"), &BinaryWriter::write_f32_nan_bound
  );
  ClassDB::bind_method(
    D_METHOD("write_f32_inf_nan", "value"), &BinaryWriter::write_f32_inf_nan_bound
  );
  ClassDB::bind_method(
    D_METHOD("write_f64", "value"), &BinaryWriter::write_f64_bound
  );
  ClassDB::bind_method(
    D_METHOD("write_f64_inf", "value"), &BinaryWriter::write_f64_inf_bound
  );
  ClassDB::bind_method(
    D_METHOD("write_f64_nan", "value"), &BinaryWriter::write_f64_nan_bound
  );
  ClassDB::bind_method(
    D_METHOD("write_f64_inf_nan", "value"), &BinaryWriter::write_f64_inf_nan_bound
  );

  ClassDB::bind_method(
    D_METHOD("write_vector2", "value", "float_format"),
    &BinaryWriter::write_vector2,
    DEFAULT_FLOAT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_vector3", "value", "float_format"),
    &BinaryWriter::write_vector3,
    DEFAULT_FLOAT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_vector4", "value", "float_format"),
    &BinaryWriter::write_vector4,
    DEFAULT_FLOAT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_rect2", "value", "float_format"),
    &BinaryWriter::write_rect2,
    DEFAULT_FLOAT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_basis", "value", "float_format"),
    &BinaryWriter::write_basis,
    DEFAULT_FLOAT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_transform2d", "value", "float_format"),
    &BinaryWriter::write_transform2d,
    DEFAULT_FLOAT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_transform3d", "value", "float_format"),
    &BinaryWriter::write_transform3d,
    DEFAULT_FLOAT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_plane", "value", "float_format"),
    &BinaryWriter::write_plane,
    DEFAULT_FLOAT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_quaternion", "value", "float_format"),
    &BinaryWriter::write_quaternion,
    DEFAULT_FLOAT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_aabb", "value", "float_format"),
    &BinaryWriter::write_aabb,
    DEFAULT_FLOAT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_projection", "value", "float_format"),
    &BinaryWriter::write_projection,
    DEFAULT_FLOAT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_vector2i", "value" "int_format"),
    &BinaryWriter::write_vector2i_bound,
    DEFAULT_INT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_vector3i", "value" "int_format"),
    &BinaryWriter::write_vector3i_bound,
    DEFAULT_INT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_vector4i", "value", "int_format"),
    &BinaryWriter::write_vector4i_bound,
    DEFAULT_INT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_rect2i", "value", "int_format"),
    &BinaryWriter::write_rect2i_bound,
    DEFAULT_INT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_packed_byte_array", "value", "length_kind"),
    &BinaryWriter::write_packed_byte_array_bound,
    static_cast<int64_t>(LengthKind::LENGTH_U64)
  );

  ClassDB::bind_method(
    D_METHOD("write_packed_int32_array", "value", "length_kind"),
    &BinaryWriter::write_packed_int32_array_bound,
    static_cast<int64_t>(LengthKind::LENGTH_U64)
  );

  ClassDB::bind_method(
    D_METHOD("write_packed_int64_array", "value", "length_kind"),
    &BinaryWriter::write_packed_int64_array_bound,
    static_cast<int64_t>(LengthKind::LENGTH_U64)
  );

  ClassDB::bind_method(
    D_METHOD("write_packed_float32_array", "value", "length_kind"),
    &BinaryWriter::write_packed_float32_array_bound,
    static_cast<int64_t>(LengthKind::LENGTH_U64)
  );

  ClassDB::bind_method(
    D_METHOD("write_packed_float64_array", "value", "length_kind"),
    &BinaryWriter::write_packed_float64_array_bound,
    static_cast<int64_t>(LengthKind::LENGTH_U64)
  );

  ClassDB::bind_method(
    D_METHOD("write_packed_string_utf8_array", "value", "length_kind"),
    &BinaryWriter::write_packed_string_utf8_array_bound,
    static_cast<int64_t>(LengthKind::LENGTH_U64)
  );

  ClassDB::bind_method(
    D_METHOD("write_packed_vector2_array", "value", "length_kind", "float_format"),
    &BinaryWriter::write_packed_vector2_array_bound,
    static_cast<int64_t>(LengthKind::LENGTH_U64),
    DEFAULT_FLOAT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_packed_vector3_array", "value", "length_kind", "float_format"),
    &BinaryWriter::write_packed_vector3_array_bound,
    static_cast<int64_t>(LengthKind::LENGTH_U64),
    DEFAULT_FLOAT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_packed_vector4_array", "value", "length_kind", "float_format"),
    &BinaryWriter::write_packed_vector4_array_bound,
    static_cast<int64_t>(LengthKind::LENGTH_U64),
    DEFAULT_FLOAT_FORMAT
  );

  ClassDB::bind_method(
    D_METHOD("write_packed_color_array", "value", "length_kind"),
    &BinaryWriter::write_packed_color_array_bound,
    static_cast<int64_t>(LengthKind::LENGTH_U64)
  );

  ClassDB::bind_method(
    D_METHOD("write_color", "value"),
    &BinaryWriter::write_color_bound
  );

  ClassDB::bind_method(
    D_METHOD(
      "write_variant", "value", "length_kind",
      "int_format", "float_format", "allow_homogeneous"
    ),
    &BinaryWriter::write_variant_bound,
    static_cast<int64_t>(LengthKind::LENGTH_U64),
    DEFAULT_INT_FORMAT,
    DEFAULT_FLOAT_FORMAT,
    true
  );

  ClassDB::bind_method(
    D_METHOD(
      "write_variant_untagged", "value", "length_kind",
      "int_format", "float_format", "allow_homogeneous"
    ),
    &BinaryWriter::write_variant_untagged_bound,
    static_cast<int64_t>(LengthKind::LENGTH_U64),
    DEFAULT_INT_FORMAT,
    DEFAULT_FLOAT_FORMAT,
    true
  );

  ClassDB::bind_method(
    D_METHOD(
      "write_array", "value", "length_kind",
      "int_format", "float_format", "allow_homogeneous"
    ),
    &BinaryWriter::write_array_bound,
    static_cast<int64_t>(LengthKind::LENGTH_U32),
    DEFAULT_INT_FORMAT,
    DEFAULT_FLOAT_FORMAT,
    true
  );

  ClassDB::bind_method(
    D_METHOD("write_object", "object", "schema"),
    &BinaryWriter::write_object_bound
  );

  ClassDB::bind_method(
    D_METHOD("write_objects", "objects", "schema"),
    &BinaryWriter::write_objects
  );
}
