#include "enum_bindings.hpp"

#include <godot_cpp/core/class_db.hpp>

#include "endian.hpp"
#include "length_kind.hpp"
#include "int_format.hpp"
#include "float_format.hpp"
#include "error.hpp"

namespace binot {
  void bind_endian_enum(const godot::StringName& _class) {
    godot::ClassDB::bind_integer_constant(
      _class, "Endian", "LITTLE", static_cast<int64_t>(Endian::Little)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Endian", "BIG", static_cast<int64_t>(Endian::Big)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Endian", "NATIVE", static_cast<int64_t>(Endian::Native)
    );
  }

  void bind_length_kind_enum(const godot::StringName& _class) {
    godot::ClassDB::bind_integer_constant(
      _class, "LengthKind", "LENGTH_U8", static_cast<int64_t>(LengthKind::LENGTH_U8)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "LengthKind", "LENGTH_U16", static_cast<int64_t>(LengthKind::LENGTH_U16)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "LengthKind", "LENGTH_U32", static_cast<int64_t>(LengthKind::LENGTH_U32)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "LengthKind", "LENGTH_U64", static_cast<int64_t>(LengthKind::LENGTH_U64)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "LengthKind", "DEFAULT_LENGTH_KIND",
      static_cast<int64_t>(DEFAULT_LENGTH_KIND)
    );
  }

  void bind_int_format_enum(const godot::StringName& _class) {
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "I8", static_cast<int64_t>(I8)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "U8", static_cast<int64_t>(U8)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "I16", static_cast<int64_t>(I16)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "U16", static_cast<int64_t>(U16)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "I32", static_cast<int64_t>(I32)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "U32", static_cast<int64_t>(U32)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "I64", static_cast<int64_t>(I64)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "U64", static_cast<int64_t>(U64)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "INT_NO_TRUNCATE",
      static_cast<int64_t>(INT_NO_TRUNCATE)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "DEFAULT_INT_FORMAT",
      static_cast<int64_t>(DEFAULT_INT_FORMAT)
    );
  }

  void bind_float_format_enum(const godot::StringName& _class) {
    godot::ClassDB::bind_integer_constant(
      _class, "FloatFormat", "F32", static_cast<int64_t>(F32)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "FloatFormat", "F64", static_cast<int64_t>(F64)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "FloatFormat", "FLOAT_ERR_NAN",
      static_cast<int64_t>(FLOAT_ERR_NAN)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "FloatFormat", "FLOAT_ERR_INF",
      static_cast<int64_t>(FLOAT_ERR_INF)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "FloatFormat", "DEFAULT_FLOAT_FORMAT",
      static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
    );
  }


  void bind_error_enum(const godot::StringName& _class) {
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "NONE", static_cast<int64_t>(Error::None)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "OUT_OF_RANGE_I8", static_cast<int64_t>(Error::OutOfRangeI8)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "OUT_OF_RANGE_U8", static_cast<int64_t>(Error::OutOfRangeU8)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "OUT_OF_RANGE_I16", static_cast<int64_t>(Error::OutOfRangeI16)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "OUT_OF_RANGE_U16", static_cast<int64_t>(Error::OutOfRangeU16)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "OUT_OF_RANGE_I32", static_cast<int64_t>(Error::OutOfRangeI32)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "OUT_OF_RANGE_U32", static_cast<int64_t>(Error::OutOfRangeU32)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "OUT_OF_RANGE", static_cast<int64_t>(Error::OutOfRange)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "F32_NAN", static_cast<int64_t>(Error::F32IsNaN)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "F32_INF", static_cast<int64_t>(Error::F32IsInf)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "F64_NAN", static_cast<int64_t>(Error::F64IsNaN)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "F64_INF", static_cast<int64_t>(Error::F64IsInf)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "UNKNOWN_LENGTH_KIND",
      static_cast<int64_t>(Error::UnknownLengthKind)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "UNKNOWN_INT_FORMAT",
      static_cast<int64_t>(Error::UnknownIntFormat)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "UNKNOWN_FLOAT_FORMAT",
      static_cast<int64_t>(Error::UnknownFloatFormat)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "SINK_INVALID", static_cast<int64_t>(Error::SinkInvalid)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "SINK_WRITE_FAILED",
      static_cast<int64_t>(Error::SinkWriteFailed)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "INVALID_ENDIAN", static_cast<int64_t>(Error::InvalidEndian)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "INVALID_BUFFER_SIZE",
      static_cast<int64_t>(Error::InvalidBufferSize)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "UNSUPPORTED_VARIANT_TYPE",
      static_cast<int64_t>(Error::UnsupportedVariantType)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "SCHEMA_IS_NULL", static_cast<int64_t>(Error::SchemaIsNull)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "SCHEMA_UNKNOWN_FIELD_KIND",
      static_cast<int64_t>(Error::SchemaUnknownFieldKind)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "OBJECT_IS_NULL", static_cast<int64_t>(Error::ObjectIsNull)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "INVALID_OBJECT", static_cast<int64_t>(Error::InvalidObject)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "UNEXPECTED_END", static_cast<int64_t>(Error::UnexpectedEnd)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "SOURCE_INVALID", static_cast<int64_t>(Error::SourceInvalid)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "SOURCE_READ_FAILED",
      static_cast<int64_t>(Error::SourceReadFailed)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "OUT_OF_MEMORY", static_cast<int64_t>(Error::OutOfMemory)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "SCRIPT_IS_NULL", static_cast<int64_t>(Error::ScriptIsNull)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "SCRIPT_INSTANTIATION_FAILED",
      static_cast<int64_t>(Error::ScriptInstantiationFailed)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "Error", "UNKNOWN", static_cast<int64_t>(Error::Unknown)
    );
  }
}
