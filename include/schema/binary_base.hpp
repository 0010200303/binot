#ifndef BINOT_BINARY_BASE_HPP
#define BINOT_BINARY_BASE_HPP

#include <cstdint>
#include <unordered_map>
#include <vector>

#include <godot_cpp/classes/global_constants.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/script.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/string_name.hpp>
#include <godot_cpp/core/property_info.hpp>
#include <godot_cpp/templates/list.hpp>
#include <godot_cpp/variant/variant.hpp>

#include "schema/object_schema.hpp"

namespace binot {
  class BinaryWriter;
  class BinaryReader;

  class BinaryBase : public godot::RefCounted {
    GDCLASS(BinaryBase, RefCounted)

    private:
      static std::unordered_map<uint64_t, godot::Ref<ObjectSchema>> shared_schema_cache;

      godot::Ref<ObjectSchema> schema;
      godot::Array values;
      std::vector<godot::StringName> field_names;
      bool schema_from_cache = false;

    protected:
      static void _bind_methods();

      bool _set(
        const godot::StringName& name,
        const godot::Variant& value
      );
      bool _get(
        const godot::StringName& name,
        godot::Variant& value
      ) const;
      void _get_property_list(
        godot::List<godot::PropertyInfo>* properties
      ) const;

    public:
      BinaryBase() = default;

      void add_field(
        const godot::String& name,
        const ObjectSchema::FieldKind kind,
        const godot::Dictionary& options = godot::Dictionary()
      );

      void add_field_bound(
        const godot::String& name,
        const int64_t kind,
        const godot::Dictionary& options = godot::Dictionary()
      );

      void set_schema(const godot::Ref<ObjectSchema>& new_schema);
      godot::Ref<ObjectSchema> get_schema() const { return this->schema; }

      void set_field(
        const godot::StringName& name,
        const godot::Variant& value
      );

      godot::Variant get_field(const godot::StringName& name) const;

      int64_t get_field_count() const {
        return static_cast<int64_t>(this->field_names.size());
      }

      void write(BinaryWriter& writer) const;
      void read(BinaryReader& reader);

  };
}

#endif // BINOT_BINARY_BASE_HPP
