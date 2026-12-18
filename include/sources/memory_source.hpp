#ifndef BINOT_SOURCES_MEMORY_SOURCE_HPP
#define BINOT_SOURCES_MEMORY_SOURCE_HPP

#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>

#include "sources/source.hpp"

namespace binot {
  // reads directly from a PackedByteArray without an intermediate copy
  class MemorySource : public Source {
    GDCLASS(MemorySource, Source)

    private:
      godot::PackedByteArray data;
      int64_t position = 0;

    protected:
      static void _bind_methods();

    public:
      MemorySource() = default;
      explicit MemorySource(const godot::PackedByteArray& _data);

      bool is_valid() const override;

      int64_t read(uint8_t* dst, const int64_t max_bytes) override;
      bool seek(const int64_t new_position) override;
      int64_t tell() const override;
      int64_t get_length() const override;
      void close() override;

      int64_t get_size() const;
      int64_t get_position() const;
      godot::PackedByteArray get_data() const;
      void set_data(const godot::PackedByteArray& _data);
      void clear();

      static godot::Ref<MemorySource> create(
        const godot::PackedByteArray& _data = godot::PackedByteArray()
      );
  };
}

#endif // BINOT_SOURCES_MEMORY_SOURCE_HPP
