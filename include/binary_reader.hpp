#ifndef BINOT_BINARY_READER_HPP
#define BINOT_BINARY_READER_HPP

#include <vector>

#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/binder_common.hpp>

#include <godot_cpp/variant/packed_byte_array.hpp>

#include "endian.hpp"
#include "length_kind.hpp"
#include "sources/sources.hpp"

namespace binot {
  class BinaryReader : public godot::RefCounted {
    GDCLASS(BinaryReader, RefCounted)

    public:
      static constexpr uint8_t TYPED_MASK       = 128; // 0b1000_0000
      static constexpr uint8_t HOMOGENEOUS_MASK =  64; // 0b0100_0000

      enum Error : unsigned char {
        None                = 0,
        UnexpectedEnd       = 1,
        SourceInvalid       = 2,
        SourceReadFailed    = 3,
        InvalidBufferSize   = 4,
        InvalidEndian       = 5,
        UnknownLengthKind   = 6,
        Unknown             = std::numeric_limits<unsigned char>::max(),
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

      inline void set_error(const Error _error) noexcept {
        if (this->error == Error::None)
          this->error = _error;
      }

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

    protected:
      static void _bind_methods();

    public:
      BinaryReader(
        const size_t _buffer_size = 8 * 1024 * 1024,
        const Endian _endian = Endian::Little,
        const godot::Ref<Source>& _source = godot::Ref<Source>()
      );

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

      inline godot::Ref<Source> get_source() const noexcept { return this->source; }
      void set_source(const godot::Ref<Source> source);

      void close();

      inline Endian get_endian() const noexcept { return this->endian; }
      inline size_t get_buffer_size() const noexcept { return this->buffer_size; }
      inline bool has_error() const noexcept { return this->error != Error::None; }
      inline Error get_error() const noexcept { return this->error; }
      int64_t get_error_bound() const noexcept;
      inline int64_t get_position() const noexcept { return this->position; }

      inline int64_t get_remaining() const;
      inline bool is_eof() const;

      bool seek(const int64_t new_position);
      bool skip(const int64_t byte_count);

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

      inline float read_f32();
      inline double read_f64();

      inline int64_t read_length_prefix(const LengthKind length_kind);

      godot::String read_string_utf8(const LengthKind length_kind = DEFAULT_LENGTH_KIND);
      godot::String read_string_utf8_bound(const int64_t length_kind);
  };
}

#endif // BINOT_BINARY_READER_HPP
