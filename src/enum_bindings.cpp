#include "enum_bindings.hpp"

#include <godot_cpp/core/class_db.hpp>

#include "endian.hpp"
#include "length_kind.hpp"
#include "int_format.hpp"
#include "float_format.hpp"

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
      _class, "LengthKind", "U8", static_cast<int64_t>(LengthKind::U8)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "LengthKind", "U16", static_cast<int64_t>(LengthKind::U16)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "LengthKind", "U32", static_cast<int64_t>(LengthKind::U32)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "LengthKind", "U64", static_cast<int64_t>(LengthKind::U64)
    );
  }

  void bind_int_format_enum(const godot::StringName& _class) {
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "INT_I8", static_cast<int64_t>(IntFormat::INT_I8)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "INT_U8", static_cast<int64_t>(IntFormat::INT_U8)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "INT_I16", static_cast<int64_t>(IntFormat::INT_I16)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "INT_U16", static_cast<int64_t>(IntFormat::INT_U16)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "INT_I32", static_cast<int64_t>(IntFormat::INT_I32)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "INT_U32", static_cast<int64_t>(IntFormat::INT_U32)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "INT_I64", static_cast<int64_t>(IntFormat::INT_I64)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "INT_U64", static_cast<int64_t>(IntFormat::INT_U64)
    );

    godot::ClassDB::bind_integer_constant(
      _class, "IntFormat", "DEFAULT_INT_FORMAT",
      static_cast<int64_t>(DEFAULT_INT_FORMAT)
    );
  }

  void bind_float_format_enum(const godot::StringName& _class) {
    godot::ClassDB::bind_integer_constant(
      _class, "FloatFormat", "FLOAT_F32_INF_NAN", static_cast<int64_t>(FloatFormat::FLOAT_F32_INF_NAN)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "FloatFormat", "FLOAT_F32_INF", static_cast<int64_t>(FloatFormat::FLOAT_F32_INF)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "FloatFormat", "FLOAT_F32", static_cast<int64_t>(FloatFormat::FLOAT_F32)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "FloatFormat", "FLOAT_F64_INF_NAN", static_cast<int64_t>(FloatFormat::FLOAT_F64_INF_NAN)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "FloatFormat", "FLOAT_F64_INF", static_cast<int64_t>(FloatFormat::FLOAT_F64_INF)
    );
    godot::ClassDB::bind_integer_constant(
      _class, "FloatFormat", "FLOAT_F64", static_cast<int64_t>(FloatFormat::FLOAT_F64)
    );

    godot::ClassDB::bind_integer_constant(
      _class, "FloatFormat", "DEFAULT_FLOAT_FORMAT",
      static_cast<int64_t>(DEFAULT_FLOAT_FORMAT)
    );
  }
}
