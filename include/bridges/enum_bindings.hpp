#ifndef BINOT_ENUM_BINDINGS_HPP
#define BINOT_ENUM_BINDINGS_HPP

#include <godot_cpp/variant/string_name.hpp>

namespace binot {
  // utility to bind enums to both BinaryWriter and BinaryReader

  void bind_endian_enum(const godot::StringName& _class);

  void bind_length_kind_enum(const godot::StringName& _class);

  void bind_int_format_enum(const godot::StringName& _class);

  void bind_float_format_enum(const godot::StringName& _class);

  void bind_error_enum(const godot::StringName& _class);
}

#endif // BINOT_ENUM_BINDINGS_HPP
