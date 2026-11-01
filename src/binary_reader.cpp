#include "binary_reader.hpp"

#include <godot_cpp/core/class_db.hpp>

#include "bridges/enum_bindings.hpp"

using namespace binot;

void BinaryReader::_bind_methods() {
  // enums
  binot::bind_endian_enum(get_class_static());
  binot::bind_length_kind_enum(get_class_static());
}


