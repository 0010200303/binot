#include "schema/object_schema.hpp"

#include <godot_cpp/core/class_db.hpp>

#include "binary_writer.hpp"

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
      field.int_format = IntFormat::INT_I8;
      break;
    case FieldKind::U8:
      field.int_format = IntFormat::INT_U8;
      break;
    case FieldKind::I16: 
      field.int_format = IntFormat::INT_I16;
      break;
    case FieldKind::U16: 
      field.int_format = IntFormat::INT_U16;
      break;
    case FieldKind::I32: 
      field.int_format = IntFormat::INT_I32;
      break;
    case FieldKind::U32: 
      field.int_format = IntFormat::INT_U32;
      break;
    case FieldKind::I64: 
      field.int_format = IntFormat::INT_I64;
      break;
    case FieldKind::U64: 
      field.int_format = IntFormat::INT_U64;
      break;

    case FieldKind::F32:
      field.float_format = FloatFormat::FLOAT_F32;
      break;
    case FieldKind::F64:
      field.float_format = FloatFormat::FLOAT_F64;
      break;

    default:
      break;
  }

  // holy double casts
  if (options.has("length_kind"))
    field.length_kind = static_cast<LengthKind>(static_cast<int64_t>(options["length_kind"]));
  if (options.has("truncate"))
    field.truncate = static_cast<bool>(options["truncate"]);
  if (options.has("int_format"))
    field.int_format = static_cast<IntFormat>(static_cast<int64_t>(options["int_format"]));
  if (options.has("float_format"))
    field.float_format = static_cast<FloatFormat>(static_cast<int64_t>(options["float_format"]));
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
      writer.write_int(value, field.truncate, field.int_format);
      break;

    case FieldKind::F32:
    case FieldKind::F64:
      writer.write_float(value, field.float_format);
      break;
    
    case FieldKind::STRING:
      writer.write_string_utf8(value, field.length_kind);
      break;

    case FieldKind::VARIANT:
      writer.write_variant(
        value, field.length_kind, field.truncate,
        field.int_format, field.float_format,
        field.allow_homogeneous
      );
      break;
    case FieldKind::ARRAY:
      writer.write_array(
        value, field.length_kind, field.truncate,
        field.int_format, field.float_format,
        field.allow_homogeneous
      );
      break;

    case FieldKind::VECTOR2:
      writer.write_vector2(value, field.float_format);
      break;
    case FieldKind::VECTOR2I:
      writer.write_vector2i(value, field.truncate, field.int_format);
      break;
    case FieldKind::VECTOR3:
      writer.write_vector3(value, field.float_format);
      break;
    case FieldKind::VECTOR3I:
      writer.write_vector3i(value, field.truncate, field.int_format);
      break;
    case FieldKind::VECTOR4:
      writer.write_vector4(value, field.float_format);
      break;
    case FieldKind::VECTOR4I:
      writer.write_vector4i(value, field.truncate, field.int_format);
      break;

    case FieldKind::RECT2:
      writer.write_rect2(value, field.float_format);
      break;
    case FieldKind::RECT2I:
      writer.write_rect2i(value, field.truncate, field.int_format);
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

  ClassDB::bind_method(
    D_METHOD("add_field", "name", "kind", "options"),
    &ObjectSchema::add_field_bound, DEFVAL(godot::Dictionary())
  );
  ClassDB::bind_method(
    D_METHOD("get_field_count"),
    &ObjectSchema::get_field_count
  );
}
