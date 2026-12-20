#include "schema/object_schema.hpp"

#include <godot_cpp/core/class_db.hpp>

#include "binary_writer.hpp"
#include "binary_reader.hpp"

using namespace binot;

void ObjectSchema::add_field(
  const godot::String& name,
  const FieldKind kind,
  const godot::Dictionary& options
) {
  Field field;
  field.name = godot::StringName(name);
  field.kind = kind;

  switch (field.kind) {
    case FieldKind::I8:
      field.int_format = I8;
      break;
    case FieldKind::U8:
      field.int_format = U8;
      break;
    case FieldKind::I16: 
      field.int_format = I16;
      break;
    case FieldKind::U16: 
      field.int_format = U16;
      break;
    case FieldKind::I32: 
      field.int_format = I32;
      break;
    case FieldKind::U32: 
      field.int_format = U32;
      break;
    case FieldKind::I64: 
      field.int_format = I64;
      break;
    case FieldKind::U64: 
      field.int_format = U64;
      break;

    case FieldKind::F32:
      field.float_format = F32;
      break;
    case FieldKind::F64:
      field.float_format = F64;
      break;

    default:
      break;
  }

  // holy double casts
  if (options.has("length_kind"))
    field.length_kind = static_cast<LengthKind>(static_cast<int64_t>(options["length_kind"]));
  if (options.has("int_format"))
    field.int_format = static_cast<unsigned char>(static_cast<int64_t>(options["int_format"]));
  if (options.has("float_format"))
    field.float_format = static_cast<unsigned char>(static_cast<int64_t>(options["float_format"]));
  if (options.has("allow_homogeneous"))
    field.allow_homogeneous = static_cast<bool>(options["allow_homogeneous"]);
  this->fields.push_back(std::move(field));
}

void ObjectSchema::write_value(
  BinaryWriter& writer,
  const godot::Variant& value,
  const Field& field
) const {
  switch (field.kind) {
    case FieldKind::I8:
    case FieldKind::U8:
    case FieldKind::I16:
    case FieldKind::U16:
    case FieldKind::I32:
    case FieldKind::U32:
    case FieldKind::I64:
    case FieldKind::U64:
      writer.write_int(value, field.int_format);
      break;

    case FieldKind::F32:
    case FieldKind::F64:
      writer.write_float(value, field.float_format);
      break;
    
    case FieldKind::STRING:
      writer.write_string_utf8(value, field.length_kind);
      break;

    case FieldKind::BOOL:
      writer.write_int(value.booleanize() ? 1 : 0, U8);
      break;

    case FieldKind::VARIANT:
      writer.write_variant(
        value, field.length_kind,
        field.int_format, field.float_format,
        field.allow_homogeneous
      );
      break;
    case FieldKind::ARRAY:
      writer.write_array(
        value, field.length_kind,
        field.int_format, field.float_format,
        field.allow_homogeneous
      );
      break;

    case FieldKind::VECTOR2:
      writer.write_vector2(value, field.float_format);
      break;
    case FieldKind::VECTOR2I:
      writer.write_vector2i(value, field.int_format);
      break;
    case FieldKind::VECTOR3:
      writer.write_vector3(value, field.float_format);
      break;
    case FieldKind::VECTOR3I:
      writer.write_vector3i(value, field.int_format);
      break;
    case FieldKind::VECTOR4:
      writer.write_vector4(value, field.float_format);
      break;
    case FieldKind::VECTOR4I:
      writer.write_vector4i(value, field.int_format);
      break;

    case FieldKind::RECT2:
      writer.write_rect2(value, field.float_format);
      break;
    case FieldKind::RECT2I:
      writer.write_rect2i(value, field.int_format);
      break;
    case FieldKind::BASIS:
      writer.write_basis(value, field.float_format);
      break;
    case FieldKind::TRANSFORM2D:
      writer.write_transform2d(value, field.float_format);
      break;
    case FieldKind::TRANSFORM3D:
      writer.write_transform3d(value, field.float_format);
      break;
    case FieldKind::PLANE:
      writer.write_plane(value, field.float_format);
      break;
    case FieldKind::QUATERNION:
      writer.write_quaternion(value, field.float_format);
      break;
    case FieldKind::AABB:
      writer.write_aabb(value, field.float_format);
      break;
    case FieldKind::PROJECTION:
      writer.write_projection(value, field.float_format);
      break;
    case FieldKind::COLOR:
      writer.write_color(value);
      break;

    case FieldKind::PACKED_BYTE_ARRAY:
      writer.write_packed_byte_array(value, field.length_kind);
      break;
    case FieldKind::PACKED_INT32_ARRAY:
      writer.write_packed_int32_array(value, field.length_kind);
      break;
    case FieldKind::PACKED_INT64_ARRAY:
      writer.write_packed_int64_array(value, field.length_kind);
      break;
    case FieldKind::PACKED_FLOAT32_ARRAY:
      writer.write_packed_float32_array(value, field.length_kind);
      break;
    case FieldKind::PACKED_FLOAT64_ARRAY:
      writer.write_packed_float64_array(value, field.length_kind);
      break;
    case FieldKind::PACKED_STRING_ARRAY:
      writer.write_packed_string_utf8_array(value, field.length_kind);
      break;
    case FieldKind::PACKED_VECTOR2_ARRAY:
      writer.write_packed_vector2_array(value, field.length_kind, field.float_format);
      break;
    case FieldKind::PACKED_VECTOR3_ARRAY:
      writer.write_packed_vector3_array(value, field.length_kind, field.float_format);
      break;
    case FieldKind::PACKED_VECTOR4_ARRAY:
      writer.write_packed_vector4_array(value, field.length_kind, field.float_format);
      break;
    case FieldKind::PACKED_COLOR_ARRAY:
      writer.write_packed_color_array(value, field.length_kind);
      break;

    default:
      writer.set_error(BinaryWriter::Error::SchemaUnknownFieldKind);
      break;
  }
}

godot::Variant ObjectSchema::read_value(
  BinaryReader& reader,
  const Field& field
) const {
  switch (field.kind) {
    case FieldKind::I8:
    case FieldKind::U8:
    case FieldKind::I16:
    case FieldKind::U16:
    case FieldKind::I32:
    case FieldKind::U32:
    case FieldKind::I64:
    case FieldKind::U64:
      return reader.read_int(field.int_format);

    case FieldKind::F32:
    case FieldKind::F64:
      return reader.read_float(field.float_format);

    case FieldKind::BOOL:
      return reader.read_bool();

    case FieldKind::STRING:
      return reader.read_string_utf8(field.length_kind);

    case FieldKind::VARIANT:
      return reader.read_variant_tagged(
        field.length_kind, field.int_format, field.float_format
      );

    case FieldKind::ARRAY:
      return reader.read_array(
        field.length_kind, field.int_format, field.float_format
      );

    case FieldKind::VECTOR2:
      return reader.read_vector2(field.float_format);
    case FieldKind::VECTOR2I:
      return reader.read_vector2i(field.int_format);
    case FieldKind::VECTOR3:
      return reader.read_vector3(field.float_format);
    case FieldKind::VECTOR3I:
      return reader.read_vector3i(field.int_format);
    case FieldKind::VECTOR4:
      return reader.read_vector4(field.float_format);
    case FieldKind::VECTOR4I:
      return reader.read_vector4i(field.int_format);

    case FieldKind::RECT2:
      return reader.read_rect2(field.float_format);
    case FieldKind::RECT2I:
      return reader.read_rect2i(field.int_format);
    case FieldKind::BASIS:
      return reader.read_basis(field.float_format);
    case FieldKind::TRANSFORM2D:
      return reader.read_transform2d(field.float_format);
    case FieldKind::TRANSFORM3D:
      return reader.read_transform3d(field.float_format);
    case FieldKind::PLANE:
      return reader.read_plane(field.float_format);
    case FieldKind::QUATERNION:
      return reader.read_quaternion(field.float_format);
    case FieldKind::AABB:
      return reader.read_aabb(field.float_format);
    case FieldKind::PROJECTION:
      return reader.read_projection(field.float_format);
    case FieldKind::COLOR:
      return reader.read_color();

    case FieldKind::PACKED_BYTE_ARRAY:
      return reader.read_packed_byte_array(field.length_kind);
    case FieldKind::PACKED_INT32_ARRAY:
      return reader.read_packed_int32_array(field.length_kind);
    case FieldKind::PACKED_INT64_ARRAY:
      return reader.read_packed_int64_array(field.length_kind);
    case FieldKind::PACKED_FLOAT32_ARRAY:
      return reader.read_packed_float32_array(field.length_kind);
    case FieldKind::PACKED_FLOAT64_ARRAY:
      return reader.read_packed_float64_array(field.length_kind);
    case FieldKind::PACKED_STRING_ARRAY:
      return reader.read_packed_string_utf8_array(field.length_kind);
    case FieldKind::PACKED_VECTOR2_ARRAY:
      return reader.read_packed_vector2_array(
        field.length_kind, field.float_format
      );
    case FieldKind::PACKED_VECTOR3_ARRAY:
      return reader.read_packed_vector3_array(
        field.length_kind, field.float_format
      );
    case FieldKind::PACKED_VECTOR4_ARRAY:
      return reader.read_packed_vector4_array(
        field.length_kind, field.float_format
      );
    case FieldKind::PACKED_COLOR_ARRAY:
      return reader.read_packed_color_array(field.length_kind);

    default:
      reader.set_error(BinaryReader::Error::SchemaUnknownFieldKind);
      return godot::Variant();
  }
}

void ObjectSchema::read_values(
  BinaryReader& reader,
  godot::Array& values
) const {
  const int64_t field_count = static_cast<int64_t>(this->fields.size());
  const int64_t count = field_count < values.size() ? field_count : values.size();

  for (int64_t i = 0; i < count && reader.has_error() == false; ++i) {
    const Field& field = this->fields[i];
    values[i] = this->read_value(reader, field);
  }
}

void ObjectSchema::read(
  BinaryReader& reader,
  godot::Object* object
) const {
  if (object == nullptr)
    return;

  for (const Field& field : this->fields) {
    if (reader.has_error() == true)
      return;

    const godot::Variant value = this->read_value(reader, field);
    if (reader.has_error() == true)
      return;

    object->set(field.name, value);
  }
}

void ObjectSchema::write_values(BinaryWriter& writer, const godot::Array& arr) const {
  const int64_t field_count = static_cast<int64_t>(this->fields.size());
  const int64_t count = field_count < arr.size() ? field_count : arr.size();

  for (int64_t i = 0; i < count && writer.has_error() == false; ++i) {
    const godot::Variant& value = arr[i];
    const Field& field = this->fields[i];

    this->write_value(writer, value, field);
  }
}

void ObjectSchema::write(BinaryWriter& writer, const godot::Object* object) const {
  for (const Field& field : this->fields) {
    const godot::Variant value = object->get(field.name);

    this->write_value(writer, value, field);

    if (writer.has_error() == true)
      return;
  }
}

void ObjectSchema::add_field_bound(
  const godot::String& name,
  const int64_t kind,
  const godot::Dictionary& options
) {
  this->add_field(name, static_cast<FieldKind>(kind), options);
}

void ObjectSchema::_bind_methods() {
  using godot::ClassDB;
  using godot::D_METHOD;

  const godot::StringName _class = get_class_static();

  ClassDB::bind_integer_constant(
    _class, "FieldKind", "I8",
    static_cast<int64_t>(ObjectSchema::FieldKind::I8)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "U8",
    static_cast<int64_t>(ObjectSchema::FieldKind::U8)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "I16",
    static_cast<int64_t>(ObjectSchema::FieldKind::I16)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "U16",
    static_cast<int64_t>(ObjectSchema::FieldKind::U16)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "I32",
    static_cast<int64_t>(ObjectSchema::FieldKind::I32)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "U32",
    static_cast<int64_t>(ObjectSchema::FieldKind::U32)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "I64",
    static_cast<int64_t>(ObjectSchema::FieldKind::I64)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "U64",
    static_cast<int64_t>(ObjectSchema::FieldKind::U64)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "F32",
    static_cast<int64_t>(ObjectSchema::FieldKind::F32)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "F64",
    static_cast<int64_t>(ObjectSchema::FieldKind::F64)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "STRING",
    static_cast<int64_t>(ObjectSchema::FieldKind::STRING)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "VARIANT",
    static_cast<int64_t>(ObjectSchema::FieldKind::VARIANT)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "ARRAY",
    static_cast<int64_t>(ObjectSchema::FieldKind::ARRAY)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "VECTOR2",
    static_cast<int64_t>(ObjectSchema::FieldKind::VECTOR2)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "VECTOR2I",
    static_cast<int64_t>(ObjectSchema::FieldKind::VECTOR2I)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "VECTOR3",
    static_cast<int64_t>(ObjectSchema::FieldKind::VECTOR3)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "VECTOR3I",
    static_cast<int64_t>(ObjectSchema::FieldKind::VECTOR3I)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "VECTOR4",
    static_cast<int64_t>(ObjectSchema::FieldKind::VECTOR4)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "VECTOR4I",
    static_cast<int64_t>(ObjectSchema::FieldKind::VECTOR4I)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "RECT2",
    static_cast<int64_t>(ObjectSchema::FieldKind::RECT2)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "RECT2I",
    static_cast<int64_t>(ObjectSchema::FieldKind::RECT2I)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "BASIS",
    static_cast<int64_t>(ObjectSchema::FieldKind::BASIS)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "TRANSFORM2D",
    static_cast<int64_t>(ObjectSchema::FieldKind::TRANSFORM2D)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "TRANSFORM3D",
    static_cast<int64_t>(ObjectSchema::FieldKind::TRANSFORM3D)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "PLANE",
    static_cast<int64_t>(ObjectSchema::FieldKind::PLANE)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "QUATERNION",
    static_cast<int64_t>(ObjectSchema::FieldKind::QUATERNION)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "AABB",
    static_cast<int64_t>(ObjectSchema::FieldKind::AABB)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "PROJECTION",
    static_cast<int64_t>(ObjectSchema::FieldKind::PROJECTION)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "COLOR",
    static_cast<int64_t>(ObjectSchema::FieldKind::COLOR)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "PACKED_BYTE_ARRAY",
    static_cast<int64_t>(ObjectSchema::FieldKind::PACKED_BYTE_ARRAY)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "PACKED_INT32_ARRAY",
    static_cast<int64_t>(ObjectSchema::FieldKind::PACKED_INT32_ARRAY)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "PACKED_INT64_ARRAY",
    static_cast<int64_t>(ObjectSchema::FieldKind::PACKED_INT64_ARRAY)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "PACKED_FLOAT32_ARRAY",
    static_cast<int64_t>(ObjectSchema::FieldKind::PACKED_FLOAT32_ARRAY)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "PACKED_FLOAT64_ARRAY",
    static_cast<int64_t>(ObjectSchema::FieldKind::PACKED_FLOAT64_ARRAY)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "PACKED_STRING_ARRAY",
    static_cast<int64_t>(ObjectSchema::FieldKind::PACKED_STRING_ARRAY)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "PACKED_VECTOR2_ARRAY",
    static_cast<int64_t>(ObjectSchema::FieldKind::PACKED_VECTOR2_ARRAY)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "PACKED_VECTOR3_ARRAY",
    static_cast<int64_t>(ObjectSchema::FieldKind::PACKED_VECTOR3_ARRAY)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "PACKED_VECTOR4_ARRAY",
    static_cast<int64_t>(ObjectSchema::FieldKind::PACKED_VECTOR4_ARRAY)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "PACKED_COLOR_ARRAY",
    static_cast<int64_t>(ObjectSchema::FieldKind::PACKED_COLOR_ARRAY)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "UNKNOWN",
    static_cast<int64_t>(ObjectSchema::FieldKind::UNKNOWN)
  );
  ClassDB::bind_integer_constant(
    _class, "FieldKind", "BOOL",
    static_cast<int64_t>(ObjectSchema::FieldKind::BOOL)
  );
  ClassDB::bind_method(
    D_METHOD("add_field", "name", "kind", "options"),
    &ObjectSchema::add_field_bound, DEFVAL(godot::Dictionary())
  );
  ClassDB::bind_method(
    D_METHOD("get_field_count"),
    &ObjectSchema::get_field_count
  );
  ClassDB::bind_method(
    D_METHOD("set_object_script", "script"),
    &ObjectSchema::set_object_script
  );
  ClassDB::bind_method(
    D_METHOD("get_object_script"),
    &ObjectSchema::get_object_script
  );
}
