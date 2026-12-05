#ifndef BINOT_FLOAT_FORMAT_HPP
#define BINOT_FLOAT_FORMAT_HPP

#include <type_traits>

#include <godot_cpp/core/math_defs.hpp>

namespace binot {
  constexpr unsigned char F32 = 0;
  constexpr unsigned char F64 = 1;

  constexpr unsigned char FLOAT_ERR_NAN = 1 << 1;
  constexpr unsigned char FLOAT_ERR_INF = 1 << 2;

  constexpr unsigned char DEFAULT_FLOAT_FORMAT = (std::is_same_v<godot::real_t, double> ? F64 : F32);
}

#endif // BINOT_FLOAT_FORMAT_HPP
