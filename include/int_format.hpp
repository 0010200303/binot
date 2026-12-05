#ifndef BINOT_INT_FORMAT_HPP
#define BINOT_INT_FORMAT_HPP

namespace binot {
  constexpr unsigned char I8  = 0;
  constexpr unsigned char U8  = 1;
  constexpr unsigned char I16 = 2;
  constexpr unsigned char U16 = 3;
  constexpr unsigned char I32 = 4;
  constexpr unsigned char U32 = 5;
  constexpr unsigned char I64 = 6;
  constexpr unsigned char U64 = 7;

  constexpr unsigned char INT_NO_TRUNCATE = 1 << 3;

  constexpr unsigned char DEFAULT_INT_FORMAT = I64;
}

#endif // BINOT_INT_FORMAT_HPP
