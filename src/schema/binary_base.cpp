#include "schema/binary_base.hpp"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/memory.hpp>

#include "binary_writer.hpp"
#include "binary_reader.hpp"

using namespace binot;

std::unordered_map<uint64_t, godot::Ref<ObjectSchema>> BinaryBase::shared_schema_cache;

void BinaryBase::ensure_schema() const {
  if (this->schema.is_valid())
    return;

  const godot::Ref<godot::Script> script = this->get_script();
  if (script.is_null())
    return;

  const uint64_t script_id = static_cast<uint64_t>(script->get_instance_id());
  auto found = shared_schema_cache.find(script_id);
  if (found != shared_schema_cache.end()) {
    this->set_schema_internal(found->second, false);
    return;
  }

  if (script->has_method("_binot_schema") == false)
    return;

  const godot::Variant result = script->call("_binot_schema");
  if (result.get_type() != godot::Variant::Type::OBJECT)
    return;

  godot::Ref<ObjectSchema> new_schema(result);
  if (new_schema.is_null())
    return;

  if (new_schema->get_object_script().is_null())
    new_schema->set_object_script(script);

  shared_schema_cache[script_id] = new_schema;
  this->set_schema_internal(new_schema, false);
}

static godot::Variant::Type field_variant_type(
  const ObjectSchema::FieldKind kind
) {
  switch (kind) {
    case ObjectSchema::FieldKind::BOOL:
      return godot::Variant::BOOL;
    case ObjectSchema::FieldKind::I8:
    case ObjectSchema::FieldKind::U8:
    case ObjectSchema::FieldKind::I16:
    case ObjectSchema::FieldKind::U16:
    case ObjectSchema::FieldKind::I32:
    case ObjectSchema::FieldKind::U32:
    case ObjectSchema::FieldKind::I64:
    case ObjectSchema::FieldKind::U64:
      return godot::Variant::INT;
    case ObjectSchema::FieldKind::F32:
    case ObjectSchema::FieldKind::F64:
      return godot::Variant::FLOAT;
    case ObjectSchema::FieldKind::STRING:
      return godot::Variant::STRING;
    case ObjectSchema::FieldKind::ARRAY:
      return godot::Variant::ARRAY;
    case ObjectSchema::FieldKind::VECTOR2:
      return godot::Variant::VECTOR2;
    case ObjectSchema::FieldKind::VECTOR2I:
      return godot::Variant::VECTOR2I;
    case ObjectSchema::FieldKind::VECTOR3:
      return godot::Variant::VECTOR3;
    case ObjectSchema::FieldKind::VECTOR3I:
      return godot::Variant::VECTOR3I;
    case ObjectSchema::FieldKind::VECTOR4:
      return godot::Variant::VECTOR4;
    case ObjectSchema::FieldKind::VECTOR4I:
      return godot::Variant::VECTOR4I;
    case ObjectSchema::FieldKind::RECT2:
      return godot::Variant::RECT2;
    case ObjectSchema::FieldKind::RECT2I:
      return godot::Variant::RECT2I;
    case ObjectSchema::FieldKind::BASIS:
      return godot::Variant::BASIS;
    case ObjectSchema::FieldKind::TRANSFORM2D:
      return godot::Variant::TRANSFORM2D;
    case ObjectSchema::FieldKind::TRANSFORM3D:
      return godot::Variant::TRANSFORM3D;
    case ObjectSchema::FieldKind::PLANE:
      return godot::Variant::PLANE;
    case ObjectSchema::FieldKind::QUATERNION:
      return godot::Variant::QUATERNION;
    case ObjectSchema::FieldKind::AABB:
      return godot::Variant::AABB;
    case ObjectSchema::FieldKind::PROJECTION:
      return godot::Variant::PROJECTION;
    case ObjectSchema::FieldKind::COLOR:
      return godot::Variant::COLOR;
    case ObjectSchema::FieldKind::PACKED_BYTE_ARRAY:
      return godot::Variant::PACKED_BYTE_ARRAY;
    case ObjectSchema::FieldKind::PACKED_INT32_ARRAY:
      return godot::Variant::PACKED_INT32_ARRAY;
    case ObjectSchema::FieldKind::PACKED_INT64_ARRAY:
      return godot::Variant::PACKED_INT64_ARRAY;
    case ObjectSchema::FieldKind::PACKED_FLOAT32_ARRAY:
      return godot::Variant::PACKED_FLOAT32_ARRAY;
    case ObjectSchema::FieldKind::PACKED_FLOAT64_ARRAY:
      return godot::Variant::PACKED_FLOAT64_ARRAY;
    case ObjectSchema::FieldKind::PACKED_STRING_ARRAY:
      return godot::Variant::PACKED_STRING_ARRAY;
    case ObjectSchema::FieldKind::PACKED_VECTOR2_ARRAY:
      return godot::Variant::PACKED_VECTOR2_ARRAY;
    case ObjectSchema::FieldKind::PACKED_VECTOR3_ARRAY:
      return godot::Variant::PACKED_VECTOR3_ARRAY;
    case ObjectSchema::FieldKind::PACKED_VECTOR4_ARRAY:
      return godot::Variant::PACKED_VECTOR4_ARRAY;
    case ObjectSchema::FieldKind::PACKED_COLOR_ARRAY:
      return godot::Variant::PACKED_COLOR_ARRAY;
    default:
      return godot::Variant::NIL;
  }
}

bool BinaryBase::_set(
  const godot::StringName& name,
  const godot::Variant& value
) {
  this->ensure_schema();
  if (this->schema.is_null())
    return false;

  const int64_t count = this->schema->get_field_count();
  for (int64_t i = 0; i < count; ++i) {
    if (this->schema->get_field_name(i) == name) {
      this->values[i] = value;
      return true;
    }
  }
  return false;
}

bool BinaryBase::_get(
  const godot::StringName& name,
  godot::Variant& value
) const {
  this->ensure_schema();
  if (this->schema.is_null())
    return false;

  const int64_t count = this->schema->get_field_count();
  for (int64_t i = 0; i < count; ++i) {
    if (this->schema->get_field_name(i) == name) {
      value = this->values[i];
      return true;
    }
  }
  return false;
}

void BinaryBase::_get_property_list(
  godot::List<godot::PropertyInfo>* properties
) const {
  this->ensure_schema();
  if (this->schema.is_null())
    return;
  const int64_t count = this->schema->get_field_count();
  for (int64_t i = 0; i < count; ++i) {
    properties->push_back(godot::PropertyInfo(
      field_variant_type(this->schema->get_field_kind(i)),
      this->schema->get_field_name(i),
      godot::PROPERTY_HINT_NONE,
      "",
      godot::PROPERTY_USAGE_DEFAULT
    ));
  }
}

void BinaryBase::set_field(
  const godot::StringName& name,
  const godot::Variant& value
) {
  this->ensure_schema();
  if (this->schema.is_null())
    return;

  const int64_t count = this->schema->get_field_count();
  for (int64_t i = 0; i < count; ++i) {
    if (this->schema->get_field_name(i) == name) {
      this->values[i] = value;
      return;
    }
  }
}

godot::Variant BinaryBase::get_field(const godot::StringName& name) const {
  this->ensure_schema();
  if (this->schema.is_null())
    return godot::Variant();

  const int64_t count = this->schema->get_field_count();
  for (int64_t i = 0; i < count; ++i) {
    if (this->schema->get_field_name(i) == name)
      return this->values[i];
  }
  return godot::Variant();
}

int64_t BinaryBase::get_field_count() const {
  this->ensure_schema();
  if (this->schema.is_null())
    return 0;
  return this->schema->get_field_count();
}

godot::Ref<ObjectSchema> BinaryBase::get_schema() const {
  this->ensure_schema();
  return this->schema;
}

void BinaryBase::write(BinaryWriter& writer) const {
  this->ensure_schema();
  if (this->schema.is_null())
    return;
  this->schema->write_values(writer, this->values);
}

void BinaryBase::read(BinaryReader& reader) {
  this->ensure_schema();
  if (this->schema.is_null())
    return;
  this->schema->read_values(reader, this->values);
}

void BinaryBase::set_schema_internal(
  const godot::Ref<ObjectSchema>& new_schema,
  const bool notify
) const {
  if (this->schema == new_schema)
    return;

  if (new_schema.is_valid() == false)
    return;

  this->schema = new_schema;
  if (this->schema->get_object_script().is_null())
    this->schema->set_object_script(this->get_script());
  this->values.assign(
    static_cast<size_t>(this->schema->get_field_count()),
    godot::Variant()
  );

  if (notify == true)
    const_cast<BinaryBase*>(this)->notify_property_list_changed();
}

void BinaryBase::set_schema(const godot::Ref<ObjectSchema>& new_schema) {
  this->set_schema_internal(new_schema, true);
}

void BinaryBase::_bind_methods() {
  using godot::ClassDB;
  using godot::D_METHOD;

  ClassDB::bind_method(
    D_METHOD("set_schema", "schema"), &BinaryBase::set_schema
  );
  ClassDB::bind_method(
    D_METHOD("get_schema"), &BinaryBase::get_schema
  );
  ClassDB::bind_method(
    D_METHOD("set_field", "name", "value"), &BinaryBase::set_field
  );
  ClassDB::bind_method(
    D_METHOD("get_field", "name"), &BinaryBase::get_field
  );
  ClassDB::bind_method(
    D_METHOD("get_field_count"), &BinaryBase::get_field_count
  );
}
