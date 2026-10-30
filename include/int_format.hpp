#ifndef BINOT_INT_FORMAT_HPP
#define BINOT_INT_FORMAT_HPP

namespace binot {
  // The INT_ prefix keeps these enumerators from colliding with LengthKind's
  // U8/U16/U32/U64 in Godot's flat per-class constant namespace.
  enum class IntFormat : unsigned char {
    INT_I8,  INT_U8,
    INT_I16, INT_U16,
    INT_I32, INT_U32,
    INT_I64, INT_U64,
  };
}

#endif // BINOT_INT_FORMAT_HPP
