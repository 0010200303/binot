#ifndef BINOT_BINARY_READER_HPP
#define BINOT_BINARY_READER_HPP

#include <godot_cpp/classes/ref_counted.hpp>

namespace binot {
  class BinaryReader : public godot::RefCounted {
    GDCLASS(BinaryReader, RefCounted)

    protected:
      static void _bind_methods();
  };
}

#endif // BINOT_BINARY_READER_HPP
