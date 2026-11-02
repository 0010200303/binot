#include "schema/binary_base.hpp"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/memory.hpp>

#include "binary_writer.hpp"

using namespace binot;

void BinaryBase::add_field(
  const godot::String& name,
  const ObjectSchema::FieldKind kind,
  const godot::Dictionary& options
) {
  if (this->schema.is_null())
    this->schema = godot::Ref<ObjectSchema>(memnew(ObjectSchema()));
  
  this->schema->add_field(name, kind, options);
  this->field_names.push_back(godot::StringName(name));
  this->values.push_back(godot::Variant());
}

void BinaryBase::set_field(
  const godot::StringName& name,
  const godot::Variant& value
) {
  for (int64_t i = 0; i < static_cast<int64_t>(this->field_names.size()); ++i) {
    if (this->field_names[i] == name) {
      this->values[i] = value;
      return;
    }
  }
}

godot::Variant BinaryBase::get_field(const godot::StringName& name) const {
  for (int64_t i = 0; i < static_cast<int64_t>(this->field_names.size()); ++i) {
    if (this->field_names[i] == name)
      return this->values[i];
  }
  return godot::Variant();
}

void BinaryBase::write(BinaryWriter& writer) const {
  if (this->schema.is_null())
    return;
  this->schema->write_values(writer, this->values);
}

void BinaryBase::add_field_bound(
  const godot::String& name,
  const int64_t kind,
  const godot::Dictionary& options
) {
  this->add_field(name, static_cast<ObjectSchema::FieldKind>(kind), options);
}

void BinaryBase::_bind_methods() {
  using godot::ClassDB;
  using godot::D_METHOD;

  ClassDB::bind_method(
    D_METHOD("add_field", "name", "kind", "options"),
    &BinaryBase::add_field_bound, DEFVAL(godot::Dictionary())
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
