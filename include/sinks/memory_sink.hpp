#ifndef BINOT_SINKS_MEMORY_SINK_HPP
#define BINOT_SINKS_MEMORY_SINK_HPP

#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>

#include "sinks/sink.hpp"

namespace binot {
  // keeps everything in a default godot::PackedByteArray so it
  // behaves like an in-memory buffer
  class MemorySink : public Sink {
    GDCLASS(MemorySink, Sink)

    private:
      godot::PackedByteArray data;
      size_t capacity = 0;
      size_t written = 0;

    protected:
      static void _bind_methods();

    public:
      MemorySink() = default;

      bool write(const uint8_t* _data, const size_t _size) override;
      bool flush() override;
      void close() override;

      int64_t get_size() const;
      void clear();

      godot::PackedByteArray get_data() const;

      // only valid until next write or clear
      const uint8_t* get_pointer() const;

      static godot::Ref<MemorySink> create();
  };
}

#endif // BINOT_SINKS_MEMORY_SINK_HPP
