#ifndef BINOT_ERROR_HPP
#define BINOT_ERROR_HPP

#include <limits>

#include <godot_cpp/core/binder_common.hpp>

namespace binot {
  // Shared error codes for BinaryReader and BinaryWriter.
  enum Error : unsigned char {
    None                   =   0,
    OutOfRangeI8           =   1,
    OutOfRangeU8           =   2,
    OutOfRangeI16          =   3,
    OutOfRangeU16          =   4,
    OutOfRangeI32          =   5,
    OutOfRangeU32          =   6,
    OutOfRange             =   7,
    F32IsNaN               =   8,
    F32IsInf               =   9,
    F64IsNaN               =  10,
    F64IsInf               =  11,
    UnknownLengthKind      =  12,
    UnknownIntFormat       =  13,
    UnknownFloatFormat     =  14,
    SinkInvalid            =  15,
    SinkWriteFailed        =  16,
    InvalidEndian          =  17,
    InvalidBufferSize      =  18,
    UnsupportedVariantType =  19,
    SchemaIsNull           =  20,
    SchemaUnknownFieldKind =  21,
    ObjectIsNull           =  22,
    InvalidObject          =  23,
    UnexpectedEnd          =  24,
    SourceInvalid          =  25,
    SourceReadFailed       =  26,
    OutOfMemory            =  27,
    ScriptIsNull           =  28,
    ScriptInstantiationFailed = 29,
    Unknown                = std::numeric_limits<unsigned char>::max(),
  };
} // namespace binot

VARIANT_ENUM_CAST(binot::Error);

#endif // BINOT_ERROR_HPP
