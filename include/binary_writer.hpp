#ifndef BINOT_BINARY_WRITER_HPP
#define BINOT_BINARY_WRITER_HPP

#include <vector>
#include <cstdint>
#include <cstring>
#include <limits>
#include <type_traits>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/core/binder_common.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/variant.hpp>

#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/vector2i.hpp>
#include <godot_cpp/variant/vector3.hpp>
#include <godot_cpp/variant/vector3i.hpp>
#include <godot_cpp/variant/vector4.hpp>
#include <godot_cpp/variant/vector4i.hpp>
#include <godot_cpp/variant/rect2.hpp>
#include <godot_cpp/variant/rect2i.hpp>
#include <godot_cpp/variant/basis.hpp>
#include <godot_cpp/variant/transform2d.hpp>
#include <godot_cpp/variant/transform3d.hpp>
#include <godot_cpp/variant/plane.hpp>
#include <godot_cpp/variant/quaternion.hpp>
#include <godot_cpp/variant/aabb.hpp>
#include <godot_cpp/variant/projection.hpp>

#include <godot_cpp/variant/color.hpp>

#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/packed_vector4_array.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>

#include <godot_cpp/variant/array.hpp>

#include "endian.hpp"
#include "length_kind.hpp"
#include "int_format.hpp"
#include "float_format.hpp"
#include "sinks/sinks.hpp"

namespace binot {
  class BinaryWriter : public godot::RefCounted {
    GDCLASS(BinaryWriter, RefCounted)

  public:
    static constexpr uint8_t TYPED_MASK             = 128; // 0b1000_0000
    static constexpr uint8_t HOMOGENEOUS_MASK =  64; // 0b0100_0000

    // variant types copied from godot
    enum class Type : uint8_t {
      NIL                  = 0,

      // atomic types
      BOOL                 = 1,
      INT                  = 2,
      FLOAT                = 3,
      STRING               = 4,

      // math types
      VECTOR2              = 5,
      VECTOR2I             = 6,
      RECT2                = 7,
      RECT2I               = 8,
      VECTOR3              = 9,
      VECTOR3I             = 10,
      TRANSFORM2D          = 11,
      VECTOR4              = 12,
      VECTOR4I             = 13,
      PLANE                = 14,
      QUATERNION           = 15,
      AABB                 = 16,
      BASIS                = 17,
      TRANSFORM3D          = 18,
      PROJECTION           = 19,

      // misc types
      COLOR                = 20,
      STRING_NAME          = 21,
      NODE_PATH            = 22,
      RID                  = 23,
      OBJECT               = 24,
      CALLABLE             = 25,
      SIGNAL               = 26,
      DICTIONARY           = 27,
      ARRAY                = 28,

      // typed arrays
      PACKED_BYTE_ARRAY    = 29,
      PACKED_INT32_ARRAY   = 30,
      PACKED_INT64_ARRAY   = 31,
      PACKED_FLOAT32_ARRAY = 32,
      PACKED_FLOAT64_ARRAY = 33,
      PACKED_STRING_ARRAY  = 34,
      PACKED_VECTOR2_ARRAY = 35,
      PACKED_VECTOR3_ARRAY = 36,
      PACKED_COLOR_ARRAY   = 37,
      PACKED_VECTOR4_ARRAY = 38,

      // special added for arrays
      ARRAY_UNKNOWN_TYPE   = 39,
      PACKED_BYTE          = 40,
      PACKED_INT32         = 41,
      PACKED_INT64         = 42,
      PACKED_FLOAT32       = 43,
      PACKED_FLOAT64       = 44,
      PACKED_STRING        = 45,
      PACKED_VECTOR2       = 46,
      PACKED_VECTOR3       = 47,
      PACKED_COLOR         = 48,
      PACKED_VECTOR4       = 49,
    };

    enum Error : unsigned char {
      None                   =  0,
      OutOfRangeI8           =  1,
      OutOfRangeU8           =  2,
      OutOfRangeI16          =  3,
      OutOfRangeU16          =  4,
      OutOfRangeI32          =  5,
      OutOfRangeU32          =  6,
      OutOfRange             =  7,
      F32NaN                 =  8,
      F32Inf                 =  9,
      F64NaN                 = 10,
      F64Inf                 = 11,
      UnknownLengthKind      = 12,
      UnknownIntFormat       = 13,
      UnknownFloatFormat     = 14,
      SinkInvalid            = 15,
      SinkWriteFailed        = 16,
      InvalidEndian          = 17,
      InvalidBufferSize      = 18,
      UnsupportedVariantType = 19,
      Unknown    = std::numeric_limits<unsigned char>::max(),
    };

    private:
      static bool is_supported_variant_type(const Type type) {
        if (type >= Type::STRING_NAME && type <= Type::DICTIONARY)
          return false;
        return type != Type::ARRAY_UNKNOWN_TYPE;
      }

      std::vector<uint8_t> buffer;
      Error error = Error::None;

      size_t written = 0;
      size_t pending = 0;

      // settings
      const size_t buffer_size;
      const Endian endian;
      const bool swap_bytes;

      godot::Ref<Sink> sink;

      void append(const void* data, const size_t size);

      // buffer is allocated lazily and grown as needed
      void ensure_buffer_capacity(const size_t required);

      // later errors should not mask first error
      inline void set_error(const Error _error) noexcept {
        if (this->error == Error::None)
          this->error = _error;
      }

      bool flush_internal();

      // builds a failed writer so callers get usable object to query errors from
      static godot::Ref<BinaryWriter> make_failed(
        const Error _error,
        const Endian _endian = Endian::Little
      );

      static bool is_valid_endian(const int64_t _endian) noexcept {
        return _endian >= static_cast<int64_t>(Endian::Little) &&
               _endian <= static_cast<int64_t>(Endian::Native);
      }

      static bool is_valid_buffer_size(const int64_t _buffer_size) noexcept {
        return _buffer_size >= 0 &&
               static_cast<uint64_t>(_buffer_size) <=
                 static_cast<uint64_t>(std::numeric_limits<size_t>::max());
      }

      bool validate_formats(
        const int64_t length_kind,
        const int64_t int_format,
        const int64_t float_format
      );

      template <typename T>
      inline void raw(T value) {
        static_assert(std::is_arithmetic<T>::value, "arithmetic only");

        using U = typename binot::wire_uint<T>::type;
        U bits;
        std::memcpy(&bits, &value, sizeof(T));

        if (this->swap_bytes == true)
          bits = binot::bswap(bits);
        this->append(&bits, sizeof(bits));
      }

      // checks value against the range of T and records the error that
      // belongs to T (OutOfRangeI8, OutOfRangeU8, ...), so the bounds and the
      // error can never be paired with the wrong type
      template <typename T>
      inline bool check_i(const int64_t value) noexcept {
        if (value < std::numeric_limits<T>::min() ||
            value > std::numeric_limits<T>::max()) {
          if constexpr (std::is_same<T, int8_t>::value)
            this->set_error(Error::OutOfRangeI8);
          else if constexpr (std::is_same<T, uint8_t>::value)
            this->set_error(Error::OutOfRangeU8);
          else if constexpr (std::is_same<T, int16_t>::value)
            this->set_error(Error::OutOfRangeI16);
          else if constexpr (std::is_same<T, uint16_t>::value)
            this->set_error(Error::OutOfRangeU16);
          else if constexpr (std::is_same<T, int32_t>::value)
            this->set_error(Error::OutOfRangeI32);
          else if constexpr (std::is_same<T, uint32_t>::value)
            this->set_error(Error::OutOfRangeU32);
          else
            this->set_error(Error::OutOfRange);

          return false;
        }
        return true;
      }

      template <typename T>
      inline void write_int(const int64_t value, const bool truncate) {
        if (truncate == false && this->check_i<T>(value) == false)
          return;

        this->raw(static_cast<T>(value));
      }

      void write_length_prefix(const size_t byte_length, const LengthKind length_kind);

    protected:
      static void _bind_methods();

    public:
      BinaryWriter(
        const size_t _buffer_size = 8 * 1024 * 1024,
        const Endian _endian = Endian::Little,
        const godot::Ref<Sink> _sink = godot::Ref<Sink>()
      );

      // factories
      static godot::Ref<BinaryWriter> create(
        const size_t _buffer_size = 8 * 1024 * 1024,
        const Endian _endian = Endian::Little,
        const godot::Ref<Sink> _sink = godot::Ref<Sink>()
      );

      // TODO: rename this maybe?
      static godot::Ref<BinaryWriter> create(
        const size_t _buffer_size,
        const Endian _endian,
        const godot::Ref<godot::FileAccess> file
      );

      static godot::Ref<BinaryWriter> create_to_access(
        const godot::Ref<godot::FileAccess> file,
        const size_t _buffer_size = 8 * 1024 * 1024,
        const Endian _endian = Endian::Little
      );

      static godot::Ref<BinaryWriter> create_to_memory(
        const size_t _buffer_size = 0,
        const Endian _endian = Endian::Little
      );

      static godot::Ref<BinaryWriter> create_to_file(
        const godot::String& path,
        const size_t _buffer_size = 8 * 1024 * 1024,
        const Endian _endian = Endian::Little,
        const bool append = false
      );

      // godot bridge so enums work as arguments
      // also validates values before converting to C++ types
      static godot::Ref<BinaryWriter> create_from_access_bound(
        const godot::Ref<godot::FileAccess> file,
        const int64_t _buffer_size,
        const int64_t _endian
      );

      static godot::Ref<BinaryWriter> create_with_sink_bound(
        const int64_t _buffer_size,
        const int64_t _endian,
        const godot::Ref<Sink> sink
      );

      static godot::Ref<BinaryWriter> create_to_memory_bound(
        const int64_t _buffer_size,
        const int64_t _endian
      );

      static godot::Ref<BinaryWriter> create_to_file_bound(
        const godot::String& path,
        const int64_t _buffer_size,
        const int64_t _endian,
        const bool append
      );

      inline godot::Ref<Sink> get_sink() const noexcept { return this->sink; }
      void set_sink(const godot::Ref<Sink> sink);

      void flush();
      void close();

      inline Endian get_endian() const noexcept { return this->endian; }
      inline size_t get_buffer_size() const noexcept { return this->buffer_size; }
      inline bool has_error() const noexcept { return this->error != Error::None; }
      inline Error get_error() const noexcept { return this->error; }
      inline size_t get_bytes_written() const noexcept { return this->written; }
      inline size_t get_bytes_pending() const noexcept { return this->pending; }
      inline size_t get_total_bytes() const noexcept { return this->written + this->pending; }

      // truncate = false (default): out of range values raise Error::OutOfRange
      // truncate = true: the value is cast and truncated, no error is raised
      inline void write_i8(const int64_t value, const bool truncate = false) {
        this->write_int<int8_t>(value, truncate);
      }
      inline void write_u8(const int64_t value, const bool truncate = false) {
        this->write_int<uint8_t>(value, truncate);
      }
      inline void write_i16(const int64_t value, const bool truncate = false) {
        this->write_int<int16_t>(value, truncate);
      }
      inline void write_u16(const int64_t value, const bool truncate = false) {
        this->write_int<uint16_t>(value, truncate);
      }
      inline void write_i32(const int64_t value, const bool truncate = false) {
        this->write_int<int32_t>(value, truncate);
      }
      inline void write_u32(const int64_t value, const bool truncate = false) {
        this->write_int<uint32_t>(value, truncate);
      }
      inline void write_i64(const int64_t value, const bool truncate = false) {
        this->write_int<int64_t>(value, truncate);
      }
      inline void write_u64(const uint64_t value, const bool truncate = false) {
        // every uint64_t value is representable so no range check
        (void)truncate;
        this->raw(value);
      }

      // normal variant fails on infity and nan values
      // inf variant explicitly allows infite values
      // inf_nan variant explicitly allows infinite and nan values
      void write_f32_inf_nan(const double value);
      void write_f32_inf(const double value);
      void write_f32(const double value);
      void write_f64_inf_nan(const double value);
      void write_f64_inf(const double value);
      void write_f64(const double value);

      void write_string_utf8(const godot::String& value, const LengthKind length_kind);
      // do not use if the source string contains NUL as a character!
      void write_string_utf8_null(const godot::String& value);

      // writing any int based on IntFormat
      void write_int(
        const int64_t value,
        const bool truncate = false,
        const IntFormat int_format = DEFAULT_INT_FORMAT
      );

      // writing any floating point number based on FloatFormat
      void write_float(
        const double value,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT
      );

      void write_vector2(
        const godot::Vector2& value,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT
      );

      void write_vector2i(
        const godot::Vector2i& value,
        const bool truncate = false,
        const IntFormat int_format = DEFAULT_INT_FORMAT
      );

      void write_vector3(
        const godot::Vector3& value,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT
      );

      void write_vector3i(
        const godot::Vector3i& value,
        const bool truncate = false,
        const IntFormat int_format = DEFAULT_INT_FORMAT
      );

      void write_vector4(
        const godot::Vector4& value,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT
      );

      void write_vector4i(
        const godot::Vector4i& value,
        const bool truncate = false,
        const IntFormat int_format = DEFAULT_INT_FORMAT
      );

      void write_rect2(
        const godot::Rect2& value,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT
      );

      void write_rect2i(
        const godot::Rect2i& value,
        const bool truncate = false,
        const IntFormat int_format = DEFAULT_INT_FORMAT
      );

      void write_basis(
        const godot::Basis& value,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT
      );

      void write_transform2d(
        const godot::Transform2D& value,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT
      );

      void write_transform3d(
        const godot::Transform3D& value,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT
      );

      void write_plane(
        const godot::Plane& value,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT
      );

      void write_quaternion(
        const godot::Quaternion& value,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT
      );

      void write_aabb(
        const godot::AABB& value,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT
      );

      void write_projection(
        const godot::Projection& value,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT
      );

      void write_color(const godot::Color& value);

      void write_packed_byte_array(
        const godot::PackedByteArray& arr,
        const LengthKind length_kind = LengthKind::U64
      );

      void write_packed_int32_array(
        const godot::PackedInt32Array& arr,
        const LengthKind length_kind = LengthKind::U64
      );

      void write_packed_int64_array(
        const godot::PackedInt64Array& arr,
        const LengthKind length_kind = LengthKind::U64
      );

      void write_packed_float32_array(
        const godot::PackedFloat32Array& arr,
        const LengthKind length_kind = LengthKind::U64
      );

      void write_packed_float64_array(
        const godot::PackedFloat64Array& arr,
        const LengthKind length_kind = LengthKind::U64
      );

      void write_packed_string_utf8_array(
        const godot::PackedStringArray& arr,
        const LengthKind length_kind = LengthKind::U64
      );

      void write_packed_vector2_array(
        const godot::PackedVector2Array& arr,
        const LengthKind length_kind = LengthKind::U64,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT
      );

      void write_packed_vector3_array(
        const godot::PackedVector3Array& arr,
        const LengthKind length_kind = LengthKind::U64,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT
      );

      void write_packed_vector4_array(
        const godot::PackedVector4Array& arr,
        const LengthKind length_kind = LengthKind::U64,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT
      );

      void write_packed_color_array(
        const godot::PackedColorArray& arr,
        const LengthKind length_kind = LengthKind::U64
      );

      // write generic variant without tag, mainly used internally
      void write_variant_untagged(
        const godot::Variant& value,
        const LengthKind length_kind = LengthKind::U64,
        const bool truncate = false,
        const IntFormat int_format = DEFAULT_INT_FORMAT,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT,
        const bool allow_homogeneous = true
      );

      // write generic variant with tag for identification when reading
      void write_variant(
        const godot::Variant& value,
        const LengthKind length_kind = LengthKind::U64,
        const bool truncate = false,
        const IntFormat int_format = DEFAULT_INT_FORMAT,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT,
        const bool allow_homogeneous = true
      );

      // write generic array either typed or untyped
      // untyped array write each element with its respective type tag
      // has specilization for typed arrays omitting per element tag
      void write_array(
        const godot::Array& arr,
        const LengthKind length_kind,
        const bool truncate = false,
        const IntFormat int_format = DEFAULT_INT_FORMAT,
        const FloatFormat float_format = DEFAULT_FLOAT_FORMAT,
        const bool allow_homogeneous = true
      );



      // bridges
      void write_string_utf8_bound(
        const godot::String& value,
        const int64_t length_kind
      );

      void write_int_bound(
        const int64_t value,
        const bool truncate,
        const int64_t int_format
      );

      void write_float_bound(
        const double value,
        const int64_t float_format
      );

      // geometry bridges: enum args arrive as ints from GDScript
      void write_vector2_bound(
        const godot::Vector2& value,
        const int64_t float_format
      );

      void write_vector2i_bound(
        const godot::Vector2i& value,
        const bool truncate,
        const int64_t int_format
      );

      void write_vector3_bound(
        const godot::Vector3& value,
        const int64_t float_format
      );

      void write_vector3i_bound(
        const godot::Vector3i& value,
        const bool truncate,
        const int64_t int_format
      );

      void write_vector4_bound(
        const godot::Vector4& value,
        const int64_t float_format
      );

      void write_vector4i_bound(
        const godot::Vector4i& value,
        const bool truncate,
        const int64_t int_format
      );

      void write_rect2_bound(
        const godot::Rect2& value,
        const int64_t float_format
      );

      void write_rect2i_bound(
        const godot::Rect2i& value,
        const bool truncate,
        const int64_t int_format
      );

      void write_basis_bound(
        const godot::Basis& value,
        const int64_t float_format
      );

      void write_transform2d_bound(
        const godot::Transform2D& value,
        const int64_t float_format
      );

      void write_transform3d_bound(
        const godot::Transform3D& value,
        const int64_t float_format
      );

      void write_plane_bound(
        const godot::Plane& value,
        const int64_t float_format
      );

      void write_quaternion_bound(
        const godot::Quaternion& value,
        const int64_t float_format
      );

      void write_aabb_bound(
        const godot::AABB& value,
        const int64_t float_format
      );

      void write_projection_bound(
        const godot::Projection& value,
        const int64_t float_format
      );

      void write_variant_bound(
        const godot::Variant& value,
        const int64_t length_kind,
        const bool truncate,
        const int64_t int_format,
        const int64_t float_format,
        const bool allow_homogeneous
      );

      void write_packed_byte_array_bound(
        const godot::PackedByteArray& value,
        const int64_t length_kind
      );

      void write_packed_int32_array_bound(
        const godot::PackedInt32Array& value,
        const int64_t length_kind
      );

      void write_packed_int64_array_bound(
        const godot::PackedInt64Array& value,
        const int64_t length_kind
      );

      void write_packed_float32_array_bound(
        const godot::PackedFloat32Array& value,
        const int64_t length_kind
      );

      void write_packed_float64_array_bound(
        const godot::PackedFloat64Array& value,
        const int64_t length_kind
      );

      void write_packed_string_utf8_array_bound(
        const godot::PackedStringArray& value,
        const int64_t length_kind
      );

      void write_packed_vector2_array_bound(
        const godot::PackedVector2Array& value,
        const int64_t length_kind,
        const int64_t float_format
      );

      void write_packed_vector3_array_bound(
        const godot::PackedVector3Array& value,
        const int64_t length_kind,
        const int64_t float_format
      );

      void write_packed_vector4_array_bound(
        const godot::PackedVector4Array& value,
        const int64_t length_kind,
        const int64_t float_format
      );

      void write_packed_color_array_bound(
        const godot::PackedColorArray& value,
        const int64_t length_kind
      );

      void write_color_bound(
        const godot::Color& value
      );

      void write_variant_untagged_bound(
        const godot::Variant& value,
        const int64_t length_kind,
        const bool truncate,
        const int64_t int_format,
        const int64_t float_format,
        const bool allow_homogeneous
      );

      void write_array_bound(
        const godot::Array& arr,
        const int64_t length_kind,
        const bool truncate,
        const int64_t int_format,
        const int64_t float_format,
        const bool allow_homogeneous
      );
  };
}

VARIANT_ENUM_CAST(binot::Endian);
VARIANT_ENUM_CAST(binot::LengthKind);
VARIANT_ENUM_CAST(binot::IntFormat);
VARIANT_ENUM_CAST(binot::FloatFormat);
VARIANT_ENUM_CAST(binot::BinaryWriter::Error);

#endif // BINOT_BINARY_WRITER_HPP
