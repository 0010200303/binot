#ifndef BINOT_INT_FORMAT_HPP
#define BINOT_INT_FORMAT_HPP

namespace binot {
  enum class IntFormat : unsigned char {
    FORMAT_I8  = 0,
    FORMAT_U8  = 1,
    FORMAT_I16 = 2,
    FORMAT_U16 = 3,
    FORMAT_I32 = 4,
    FORMAT_U32 = 5,
    FORMAT_I64 = 6,
    FORMAT_U64 = 7,
  };

  constexpr IntFormat DEFAULT_INT_FORMAT = IntFormat::FORMAT_I64;
}

#endif // BINOT_INT_FORMAT_HPP
