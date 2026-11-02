#ifndef BINOT_LENGTH_KIND_HPP
#define BINOT_LENGTH_KIND_HPP

namespace binot {
  // how many bytes are used for length prefixing of strings and arrays
  enum class LengthKind : unsigned char {
    LENGTH_U8  = 1,
    LENGTH_U16 = 3,
    LENGTH_U32 = 5,
    LENGTH_U64 = 7,
  };

  constexpr LengthKind DEFAULT_LENGTH_KIND = LengthKind::LENGTH_U64;
}

#endif // BINOT_LENGTH_KIND_HPP
