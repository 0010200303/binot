#ifndef BINOT_LENGTH_KIND_HPP
#define BINOT_LENGTH_KIND_HPP

namespace binot {
  // how many bytes are used for length prefixing of strings and arrays
  enum class LengthKind : unsigned char {
    U8  = 1,
    U16 = 3,
    U32 = 5,
    U64 = 7,
  };

  constexpr LengthKind DEFAULT_LENGTH_KIND = LengthKind::U64;
}

#endif // BINOT_LENGTH_KIND_HPP
