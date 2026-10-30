#ifndef BINOT_ENDIAN_HPP
#define BINOT_ENDIAN_HPP

#include <cstdint>
#include <type_traits>

namespace binot {
  // TODO: try to add class again
  enum Endian {
    Little,
    Big,
    Native,
  };

  inline constexpr bool host_is_little() noexcept {
    #if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__)
      return __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__;
    #else
      return true;
    #endif
  }

  // convert to uint to make other types works
  template <typename T>
  struct wire_uint {
    static_assert(std::is_arithmetic<T>::value, "wire_uint requires an arithmetic type");
    static_assert(
      sizeof(T) == 1 || sizeof(T) == 2 || sizeof(T) == 4 || sizeof(T) == 8,
      "unsupported integer/float width"
    );

    using type = typename std::conditional<sizeof(T) == 1, std::uint8_t,
                typename std::conditional<sizeof(T) == 2, std::uint16_t,
                typename std::conditional<sizeof(T) == 4, std::uint32_t, std::uint64_t
                >::type>::type>::type;
  };

  template <typename U>
  inline U bswap(U value) noexcept {
    static_assert(std::is_unsigned<U>::value, "unsigned only");
    if constexpr (sizeof(U) == 1)
      return value;
    else if constexpr (sizeof(U) == 2)
      return BSWAP16(value);
    else if constexpr (sizeof(U) == 4)
      return BSWAP32(value);
    else if constexpr (sizeof(U) == 8)
      return BSWAP64(value);
    else
      static_assert(false, "unknown width");
  }
} // namespace binot

#endif // BINOT_ENDIAN_HPP
