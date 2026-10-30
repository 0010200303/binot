#ifndef BINOT_INT_FORMAT_HPP
#define BINOT_INT_FORMAT_HPP

namespace binot {
  enum class IntFormat : unsigned char {
    INT_I8,  INT_U8,
    INT_I16, INT_U16,
    INT_I32, INT_U32,
    INT_I64, INT_U64,
  };

  constexpr IntFormat DEFAULT_INT_FORMAT = IntFormat::INT_I64;
}

#endif // BINOT_INT_FORMAT_HPP
