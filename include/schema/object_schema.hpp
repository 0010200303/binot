#ifndef BINOT_OBJECT_SCHEMA_HPP
#define BINOT_OBJECT_SCHEMA_HPP

#include <godot_cpp/classes/object.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/script.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/string_name.hpp>
#include <godot_cpp/variant/dictionary.hpp>

#include <vector>

#include "types.hpp"
#include "length_kind.hpp"
#include "int_format.hpp"
#include "float_format.hpp"

namespace binot {
  class BinaryWriter;
  class BinaryReader;

  class ObjectSchema : public godot::RefCounted {
    GDCLASS(ObjectSchema, RefCounted)

    public:
      enum class FieldKind : int8_t {
        I8, U8, I16, U16, I32, U32, I64, U64,
        BOOL,
        F32, F64, STRING,
        VARIANT, ARRAY,
        VECTOR2, VECTOR2I, VECTOR3, VECTOR3I, VECTOR4, VECTOR4I,
        RECT2, RECT2I, BASIS, TRANSFORM2D, TRANSFORM3D, PLANE,
        QUATERNION, AABB, PROJECTION, COLOR,
        PACKED_BYTE_ARRAY, PACKED_INT32_ARRAY, PACKED_INT64_ARRAY,
        PACKED_FLOAT32_ARRAY, PACKED_FLOAT64_ARRAY,
        PACKED_STRING_ARRAY,
        PACKED_VECTOR2_ARRAY, PACKED_VECTOR3_ARRAY, PACKED_VECTOR4_ARRAY,
        PACKED_COLOR_ARRAY,
        UNKNOWN,
      };

      struct Field {
        godot::StringName name;
        FieldKind kind = FieldKind::UNKNOWN;
        LengthKind length_kind = DEFAULT_LENGTH_KIND;
        unsigned char int_format = DEFAULT_INT_FORMAT;
        unsigned char float_format = DEFAULT_FLOAT_FORMAT;
        bool allow_homogeneous = true;
      };

    private:
      std::vector<Field> fields;
      godot::Ref<godot::Script> object_script;

    protected:
      static void _bind_methods();
    
    public:
      ObjectSchema() = default;

      void add_field(
        const godot::String& name,
        const FieldKind kind,
        const godot::Dictionary& options = godot::Dictionary()
      );

      inline void add_field_bound(
        const godot::String& name,
        const int64_t kind,
        const godot::Dictionary& options = godot::Dictionary()
      );

      inline int64_t get_field_count() const {
        return static_cast<int64_t>(this->fields.size());
      }

      void set_object_script(const godot::Ref<godot::Script>& script) {
        this->object_script = script;
      }
      inline godot::Ref<godot::Script> get_object_script() const {
        return this->object_script;
      }

      inline FieldKind get_field_kind(const int64_t index) const {
        return this->fields[static_cast<size_t>(index)].kind;
      }

      inline godot::StringName get_field_name(const int64_t index) const {
        return this->fields[static_cast<size_t>(index)].name;
      }

      inline const Field& get_field(const int64_t index) const {
        return this->fields[static_cast<size_t>(index)];
      }

      inline void write_value(
        BinaryWriter& writer,
        const godot::Variant& value,
        const Field& field
      ) const;

      void write_values(
        BinaryWriter& writer,
        const godot::Array& arr
      ) const;

      void write(
        BinaryWriter& writer,
        const godot::Object* object
      ) const;

      godot::Variant read_value(
        BinaryReader& reader,
        const Field& field
      ) const;

      void read_values(
        BinaryReader& reader,
        godot::Array& values
      ) const;

      void read(
        BinaryReader& reader,
        godot::Object* object
      ) const;
  };
}

#endif // BINOT_OBJECT_SCHEMA_HPP
