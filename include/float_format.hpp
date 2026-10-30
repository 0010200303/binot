#ifndef BINOT_FLOAT_FORMAT_HPP
#define BINOT_FLOAT_FORMAT_HPP

namespace binot {
  // The FLOAT_ prefix avoids colliding with the Error constants F32_INF and
  // F64_INF in Godot's flat per-class constant namespace.
  enum class FloatFormat : unsigned char {
    FLOAT_F32_INF_NAN, FLOAT_F32_INF, FLOAT_F32,
    FLOAT_F64_INF_NAN, FLOAT_F64_INF, FLOAT_F64,
  };
}

#endif // BINOT_FLOAT_FORMAT_HPP
