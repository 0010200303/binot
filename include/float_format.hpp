#ifndef BINOT_FLOAT_FORMAT_HPP
#define BINOT_FLOAT_FORMAT_HPP

#include <type_traits>

#include <godot_cpp/core/math_defs.hpp>

namespace binot {
  enum class FloatFormat : unsigned char {
    FORMAT_F32_INF_NAN =  8,
    FORMAT_F32_INF     =  9,
    FORMAT_F32         = 10,
    FORMAT_F64_INF_NAN = 11,
    FORMAT_F64_INF     = 12,
    FORMAT_F64         = 13,
  };

  constexpr FloatFormat DEFAULT_FLOAT_FORMAT =
    std::is_same_v<godot::real_t, float>
      ? FloatFormat::FORMAT_F32
      : FloatFormat::FORMAT_F64;
}

#endif // BINOT_FLOAT_FORMAT_HPP
