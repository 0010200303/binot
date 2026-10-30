#include "enum_bindings.hpp"

#include <godot_cpp/core/class_db.hpp>

#include "endian.hpp"
#include "length_kind.hpp"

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
}
