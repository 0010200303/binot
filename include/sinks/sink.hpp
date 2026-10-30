#ifndef BINOT_SINKS_SINK_HPP
#define BINOT_SINKS_SINK_HPP

#include <cstddef>
#include <cstdint>

#include <godot_cpp/classes/ref_counted.hpp>

namespace binot {
  // Destination for buffered bytes produced by BinaryWriter
  // write() is called from BinaryWriter::flush() and must consume _size_
  // bytes before returning or return false to signal permanent failure
  class Sink : public godot::RefCounted {
    GDCLASS(Sink, RefCounted)

    protected:
      static void _bind_methods();

    public:
      virtual ~Sink() = default;

      virtual bool is_valid() const;

      virtual bool write(const uint8_t* _data, const size_t _size);

      // optional: called by BinaryWriter::close()
      virtual bool flush();

      // optional: can be used to release resources
      virtual void close();
  };
}

#endif // BINOT_SINKS_SINK_HPP
