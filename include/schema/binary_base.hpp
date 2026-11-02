#ifndef BINOT_BINARY_BASE_HPP
#define BINOT_BINARY_BASE_HPP

#include <cstdint>
#include <vector>

#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/string_name.hpp>
#include <godot_cpp/variant/variant.hpp>

#include "schema/object_schema.hpp"

namespace binot {
  class BinaryWriter;

  class BinaryBase : public godot::RefCounted {
    GDCLASS(BinaryBase, RefCounted)

    private:
      godot::Ref<ObjectSchema> schema;
      godot::Array values;
      std::vector<godot::StringName> field_names;

    protected:
      static void _bind_methods();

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

      void set_field(
        const godot::StringName& name,
        const godot::Variant& value
      );

      godot::Variant get_field(const godot::StringName& name) const;

      int64_t get_field_count() const {
        return static_cast<int64_t>(this->field_names.size());
      }

      void write(BinaryWriter& writer) const;

  };
}

#endif // BINOT_BINARY_BASE_HPP
