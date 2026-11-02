#ifndef BINOT_LENGTH_KIND_HPP
#define BINOT_LENGTH_KIND_HPP

namespace binot {
  // how many bytes are used for length prefixing of strings and arrays
  enum class LengthKind : unsigned char {
    U8, U16, U32, U64,
  };

  constexpr LengthKind DEFAULT_LENGTH_KIND = LengthKind::U64;
}

#endif // BINOT_LENGTH_KIND_HPP
