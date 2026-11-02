#ifndef BINOT_FLOAT_FORMAT_HPP
#define BINOT_FLOAT_FORMAT_HPP

#include <type_traits>

#include <godot_cpp/core/math_defs.hpp>

namespace binot {
  enum class FloatFormat : unsigned char {
    FLOAT_F32_INF_NAN =  8,
    FLOAT_F32_INF     =  9,
    FLOAT_F32         = 10,
    FLOAT_F64_INF_NAN = 11,
    FLOAT_F64_INF     = 12,
    FLOAT_F64         = 13,
  };

  constexpr FloatFormat DEFAULT_FLOAT_FORMAT =
    std::is_same_v<godot::real_t, float>
      ? FloatFormat::FLOAT_F32
      : FloatFormat::FLOAT_F64;
}

#endif // BINOT_FLOAT_FORMAT_HPP
