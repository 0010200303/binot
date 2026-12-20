#ifndef BINOT_BINARY_READER_HPP
#define BINOT_BINARY_READER_HPP

#include <vector>

#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/script.hpp>
#include <godot_cpp/core/binder_common.hpp>

#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/string.hpp>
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
#include <godot_cpp/variant/variant.hpp>

#include "endian.hpp"
#include "length_kind.hpp"
#include "int_format.hpp"
#include "float_format.hpp"
#include "types.hpp"
#include "schema/object_schema.hpp"
#include "sources/sources.hpp"

namespace binot {
  class BinaryReader : public godot::RefCounted {
    GDCLASS(BinaryReader, RefCounted)

    public:
      static constexpr uint8_t TYPED_MASK       = 128; // 0b1000_0000
      static constexpr uint8_t HOMOGENEOUS_MASK =  64; // 0b0100_0000

      enum Error : unsigned char {
        None                   =  0,
        OutOfRangeI8           =  1,
        OutOfRangeU8           =  2,
        OutOfRangeI16          =  3,
        OutOfRangeU16          =  4,
        OutOfRangeI32          =  5,
        OutOfRangeU32          =  6,
        OutOfRange             =  7,
        F32IsNaN               =  8,
        F32IsInf               =  9,
        F64IsNaN               = 10,
        F64IsInf               = 11,
        UnknownLengthKind      = 12,
        UnknownIntFormat       = 13,
        UnknownFloatFormat     = 14,
        UnexpectedEnd          = 15,
        SourceInvalid          = 16,
        SourceReadFailed       = 17,
        InvalidBufferSize      = 18,
        InvalidEndian          = 19,
        OutOfMemory            = 20,
        UnsupportedVariantType = 21,
        SchemaIsNull           = 22,
        SchemaUnknownFieldKind = 23,
        ScriptIsNull           = 24,
        ScriptInstantiationFailed = 25,
        ObjectIsNull           = 26,
        Unknown                = std::numeric_limits<unsigned char>::max(),
      };

    private:
      std::vector<uint8_t> buffer;
      Error error = Error::None;

      size_t buffer_position = 0;
      size_t buffer_length = 0;

      int64_t position = 0;

      // settings
      const size_t buffer_size;
      const Endian endian;
      const bool swap_bytes;

      godot::Ref<Source> source;

      bool refill();
      bool read_raw(void* dst, const size_t size);

      void read_float_components(
        double* values,
        const size_t count,
        const unsigned char float_format
      );
      void read_int_components(
        int64_t* values,
        const size_t count,
        const unsigned char int_format
      );

      int64_t read_packed_count(
        const LengthKind length_kind,
        const size_t element_size
      );

      template <typename T>
      inline T read_scalar() {
        using U = typename binot::wire_uint<T>::type;
        U bits;
        if (this->read_raw(&bits, sizeof(U)) == false)
          return static_cast<T>(0);

        if (this->swap_bytes == true)
          bits = binot::bswap(bits);

        T value;
        std::memcpy(&value, &bits, sizeof(T));
        return value;
      }

      static godot::Ref<BinaryReader> make_failed(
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

      static bool is_valid_length_kind(const LengthKind length_kind) noexcept {
        switch (length_kind) {
          case LengthKind::LENGTH_U8:
          case LengthKind::LENGTH_U16:
          case LengthKind::LENGTH_U32:
          case LengthKind::LENGTH_U64:
            return true;
          default:
            return false;
        }
      }

    protected:
      static void _bind_methods();

    public:
      BinaryReader(
        const size_t _buffer_size = 8 * 1024 * 1024,
        const Endian _endian = Endian::Little,
        const godot::Ref<Source>& _source = godot::Ref<Source>()
      );

      // factories
      static godot::Ref<BinaryReader> create(
        const size_t _buffer_size,
        const Endian _endian,
        const godot::Ref<Source>& _source
      );
      static godot::Ref<BinaryReader> create_to_memory(
        const godot::PackedByteArray& data,
        const size_t _buffer_size = 0,
        const Endian _endian = Endian::Little
      );
      static godot::Ref<BinaryReader> create_to_file(
        const godot::String& path,
        const size_t _buffer_size = 8 * 1024 * 1024,
        const Endian _endian = Endian::Little
      );
      static godot::Ref<BinaryReader> create(
        const godot::Ref<godot::FileAccess>& file,
        const size_t _buffer_size = 8 * 1024 * 1024,
        const Endian _endian = Endian::Little
      );
      static godot::Ref<BinaryReader> create_to_access(
        const godot::Ref<godot::FileAccess>& file,
        const size_t _buffer_size = 8 * 1024 * 1024,
        const Endian _endian = Endian::Little
      );

      // bridges for GDScript enum/int arguments
      static godot::Ref<BinaryReader> create_with_source_bound(
        const int64_t _buffer_size,
        const int64_t _endian,
        const godot::Ref<Source> _source
      );
      static godot::Ref<BinaryReader> create_to_memory_bound(
        const godot::PackedByteArray& data,
        const int64_t _buffer_size,
        const int64_t _endian
      );
      static godot::Ref<BinaryReader> create_to_file_bound(
        const godot::String& path,
        const int64_t _buffer_size,
        const int64_t _endian
      );
      static godot::Ref<BinaryReader> create_from_access_bound(
        const godot::Ref<godot::FileAccess> file,
        const int64_t _buffer_size,
        const int64_t _endian
      );

      inline void set_error(const Error _error) noexcept {
        if (this->error == Error::None)
          this->error = _error;
      }

      inline godot::Ref<Source> get_source() const noexcept { return this->source; }
      void set_source(const godot::Ref<Source> source);

      void close();

      inline Endian get_endian() const noexcept { return this->endian; }
      inline size_t get_buffer_size() const noexcept { return this->buffer_size; }
      inline bool has_error() const noexcept { return this->error != Error::None; }
      inline Error get_error() const noexcept { return this->error; }
      int64_t get_error_bound() const noexcept;
      int64_t get_endian_bound() const noexcept;
      inline int64_t get_position() const noexcept { return this->position; }

      inline int64_t get_remaining() const;
      inline bool is_eof() const;

      bool seek(const int64_t new_position);
      bool skip(const int64_t byte_count);

      inline bool is_int_valid(const int64_t value, const unsigned char format);
      inline bool is_float_valid(const double vallue, const unsigned char format);

      godot::PackedByteArray read_bytes(const int64_t byte_count);

      inline int64_t read_i8() { return static_cast<int64_t>(this->read_scalar<int8_t>()); }
      inline int64_t read_u8() { return static_cast<int64_t>(this->read_scalar<uint8_t>()); }
      inline int64_t read_i16() { return static_cast<int64_t>(this->read_scalar<int16_t>()); }
      inline int64_t read_u16() { return static_cast<int64_t>(this->read_scalar<uint16_t>()); }
      inline int64_t read_i32() { return static_cast<int64_t>(this->read_scalar<int32_t>()); }
      inline int64_t read_u32() { return static_cast<int64_t>(this->read_scalar<uint32_t>()); }
      inline int64_t read_i64() { return static_cast<int64_t>(this->read_scalar<int64_t>()); }
      inline uint64_t read_u64() { return static_cast<uint64_t>(this->read_scalar<uint64_t>()); }
      inline bool read_bool() { return this->read_u8() != 0; }

      float read_f32();
      double read_f64();

      int64_t read_int(const unsigned char int_format = DEFAULT_INT_FORMAT);
      double read_float(const unsigned char float_format = DEFAULT_FLOAT_FORMAT);

      int64_t read_length_prefix(const LengthKind length_kind);

      godot::String read_string_utf8(const LengthKind length_kind = DEFAULT_LENGTH_KIND);
      godot::String read_string_utf8_null();

      godot::Vector2 read_vector2(const unsigned char float_format = DEFAULT_FLOAT_FORMAT);
      godot::Vector2i read_vector2i(const unsigned char int_format = DEFAULT_INT_FORMAT);
      godot::Vector3 read_vector3(const unsigned char float_format = DEFAULT_FLOAT_FORMAT);
      godot::Vector3i read_vector3i(const unsigned char int_format = DEFAULT_INT_FORMAT);
      godot::Vector4 read_vector4(const unsigned char float_format = DEFAULT_FLOAT_FORMAT);
      godot::Vector4i read_vector4i(const unsigned char int_format = DEFAULT_INT_FORMAT);
      godot::Rect2 read_rect2(const unsigned char float_format = DEFAULT_FLOAT_FORMAT);
      godot::Rect2i read_rect2i(const unsigned char int_format = DEFAULT_INT_FORMAT);
      godot::Basis read_basis(const unsigned char float_format = DEFAULT_FLOAT_FORMAT);
      godot::Transform2D read_transform2d(const unsigned char float_format = DEFAULT_FLOAT_FORMAT);
      godot::Transform3D read_transform3d(const unsigned char float_format = DEFAULT_FLOAT_FORMAT);
      godot::Plane read_plane(const unsigned char float_format = DEFAULT_FLOAT_FORMAT);
      godot::Quaternion read_quaternion(const unsigned char float_format = DEFAULT_FLOAT_FORMAT);
      godot::AABB read_aabb(const unsigned char float_format = DEFAULT_FLOAT_FORMAT);
      godot::Projection read_projection(const unsigned char float_format = DEFAULT_FLOAT_FORMAT);
      godot::Color read_color();

      godot::PackedByteArray read_packed_byte_array(
        const LengthKind length_kind = DEFAULT_LENGTH_KIND);
      godot::PackedInt32Array read_packed_int32_array(
        const LengthKind length_kind = DEFAULT_LENGTH_KIND
      );
      godot::PackedInt64Array read_packed_int64_array(
        const LengthKind length_kind = DEFAULT_LENGTH_KIND
      );
      godot::PackedFloat32Array read_packed_float32_array(
        const LengthKind length_kind = DEFAULT_LENGTH_KIND
      );
      godot::PackedFloat64Array read_packed_float64_array(
        const LengthKind length_kind = DEFAULT_LENGTH_KIND
      );
      godot::PackedStringArray read_packed_string_utf8_array(
        const LengthKind length_kind = DEFAULT_LENGTH_KIND
      );
      godot::PackedVector2Array read_packed_vector2_array(
        const LengthKind length_kind = DEFAULT_LENGTH_KIND,
        const unsigned char float_format = DEFAULT_FLOAT_FORMAT
      );
      godot::PackedVector3Array read_packed_vector3_array(
        const LengthKind length_kind = DEFAULT_LENGTH_KIND,
        const unsigned char float_format = DEFAULT_FLOAT_FORMAT
      );
      godot::PackedVector4Array read_packed_vector4_array(
        const LengthKind length_kind = DEFAULT_LENGTH_KIND,
        const unsigned char float_format = DEFAULT_FLOAT_FORMAT
      );
      godot::PackedColorArray read_packed_color_array(
        const LengthKind length_kind = DEFAULT_LENGTH_KIND
      );

      godot::Variant read_variant_untagged(
        const Type type,
        const LengthKind length_kind = DEFAULT_LENGTH_KIND,
        const unsigned char int_format = DEFAULT_INT_FORMAT,
        const unsigned char float_format = DEFAULT_FLOAT_FORMAT
      );
      godot::Variant read_variant(
        const LengthKind length_kind = DEFAULT_LENGTH_KIND,
        const unsigned char int_format = DEFAULT_INT_FORMAT,
        const unsigned char float_format = DEFAULT_FLOAT_FORMAT
      );

      godot::Array read_array(
        const LengthKind length_kind = DEFAULT_LENGTH_KIND,
        const unsigned char int_format = DEFAULT_INT_FORMAT,
        const unsigned char float_format = DEFAULT_FLOAT_FORMAT
      );

      godot::Variant read_object(
        const godot::Ref<ObjectSchema>& schema,
        const godot::Ref<godot::Script>& script = godot::Ref<godot::Script>()
      );

      godot::Array read_objects(
        const godot::Ref<ObjectSchema>& schema,
        const int64_t count,
        const godot::Ref<godot::Script>& script = godot::Ref<godot::Script>()
      );

      void read_object_into(
        godot::Object* object,
        const godot::Ref<ObjectSchema>& schema
      );

      void read_objects_into(
        const godot::Array& objects,
        const godot::Ref<ObjectSchema>& schema
      );



      // bridges
      godot::String read_string_utf8_bound(const int64_t length_kind);

      godot::PackedByteArray read_packed_byte_array_bound(const int64_t length_kind);
      godot::PackedInt32Array read_packed_int32_array_bound(const int64_t length_kind);
      godot::PackedInt64Array read_packed_int64_array_bound(const int64_t length_kind);
      godot::PackedFloat32Array read_packed_float32_array_bound(const int64_t length_kind);
      godot::PackedFloat64Array read_packed_float64_array_bound(const int64_t length_kind);
      godot::PackedStringArray read_packed_string_utf8_array_bound(const int64_t length_kind);
      godot::PackedVector2Array read_packed_vector2_array_bound(
        const int64_t length_kind,
        const int64_t float_format
      );
      godot::PackedVector3Array read_packed_vector3_array_bound(
        const int64_t length_kind,
        const int64_t float_format
      );
      godot::PackedVector4Array read_packed_vector4_array_bound(
        const int64_t length_kind,
        const int64_t float_format
      );
      godot::PackedColorArray read_packed_color_array_bound(
        const int64_t length_kind
      );

      godot::Variant read_variant_untagged_bound(
        const int64_t type,
        const int64_t length_kind,
        const int64_t int_format,
        const int64_t float_format
      );

      godot::Variant read_variant_bound(
        const int64_t length_kind,
        const int64_t int_format,
        const int64_t float_format
      );

      godot::Array read_array_bound(
        const int64_t length_kind,
        const int64_t int_format,
        const int64_t float_format
      );
  };
}

#endif // BINOT_BINARY_READER_HPP
