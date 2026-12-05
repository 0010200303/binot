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

}
