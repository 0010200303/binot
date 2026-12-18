#ifndef BINOT_SOURCES_SOURCE_HPP
#define BINOT_SOURCES_SOURCE_HPP

#include <cstddef>
#include <cstdint>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>

namespace binot {
  // Pull-side counterpart of Sink. The reader calls read() to obtain bytes.
  // read() returns the number of bytes read, 0 on EOF, or -1 on failure.
  class Source : public godot::RefCounted {
    GDCLASS(Source, RefCounted)

    protected:
      static void _bind_methods();

    public:
      virtual ~Source() = default;

      virtual bool is_valid() const;

      virtual int64_t read(uint8_t* dst, const int64_t max_bytes) = 0;

      // returns false when seeking is unsupported or out of range
      virtual bool seek(const int64_t position);

      // -1 when unknown/unsupported
      virtual int64_t tell() const;

      // -1 when unknown/unsupported
      virtual int64_t get_length() const;

      virtual void close();

      // convenience for GDScript and tests; not used by BinaryReader
      godot::PackedByteArray read_bytes(const int64_t count);

      // -1 when the source does not know its length
      int64_t get_remaining() const;
  };
}

#endif // BINOT_SOURCES_SOURCE_HPP
