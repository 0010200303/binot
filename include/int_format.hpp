#ifndef BINOT_INT_FORMAT_HPP
#define BINOT_INT_FORMAT_HPP

namespace binot {
  enum class IntFormat : unsigned char {
    INT_I8  = 0,
    INT_U8  = 1,
    INT_I16 = 2,
    INT_U16 = 3,
    INT_I32 = 4,
    INT_U32 = 5,
    INT_I64 = 6,
    INT_U64 = 7,
  };

  constexpr IntFormat DEFAULT_INT_FORMAT = IntFormat::INT_I64;
}

#endif // BINOT_INT_FORMAT_HPP
